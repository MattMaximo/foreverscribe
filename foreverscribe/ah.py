"""WoW: Forever auction-house prices for your agent: Goonberg (in-game) first, else wow.gg.

  foreverscribe ah <item name or id> [...]      price line per item
  foreverscribe ah --source goonberg|wowgg|auto <item>   (default auto)
  foreverscribe ah --market forever.normal.alliance.us <item>
  foreverscribe ah --json <item>
  foreverscribe ah --market-scan [--force]       refresh the cached wow.gg whole-market snapshot (`craft --profit`)

Sources (0.12):
  Goonberg (in-game)  the prices Goonberg Terminal shows you in game (its Goonberg Data pack, Blizzard's daily AH
                      data for your market, merged with your own AH scans), exported by ForeverScribe when you turn it
                      on in game (/scribe goonberg on) and delivered with your next /reload or logout. No key needed.
                      `auto` uses it while it is fresh ([ah] goonberg_max_age_days, default 3).
  wow.gg              AHledger's scan via wow.gg (below), when Goonberg's is missing or stale, or with --source wowgg.

Why it is off by default: wow.gg has no public API. Its website calls a backend with an API key
that ships in its own front-end bundle. Using it is your choice and your responsibility: set
[ah] enabled = true, wowgg_key = "<key from the wow.gg page>" and market = "<your realm market>"
in config.toml. Keep it personal and low-volume; answers are cached for 30 minutes.

Prices are copper. Line: min buyout, current median, 7d/30d median, qty listed, other-faction median.
Attribution: "Prices: AHledger via wow.gg".

This is for your agent only (0.11): AH prices no longer go into the game. In game, the Goonberg Terminal addon shows
them, and ForeverScribe's profession-window profit uses Goonberg's prices.
"""
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

from . import config as C

BASE = "https://wowbackend-production.up.railway.app/api/forever/ah"
TTL = 1800
PER_PAGE = 200
MAX_PAGES = 80
PAGE_PAUSE = 0.3
SNAPSHOT_MAX_AGE = 30 * 60


class Disabled(RuntimeError):
    pass


def settings(cfg=None):
    cfg = cfg or C.load()
    a = cfg.section("ah")
    key = os.environ.get("WOWGG_KEY") or a.get("wowgg_key") or ""
    enabled = bool(a.get("enabled")) or bool(os.environ.get("WOWGG_KEY"))
    return {"enabled": enabled and bool(key), "key": key, "market": a.get("market") or "",
            "cache": os.path.join(cfg.data_dir, "ah-cache")}


def headers(key):
    return {"Accept": "application/json", "X-API-Key": key, "Origin": "https://wow.gg",
            "Referer": "https://wow.gg/auction-house/forever", "User-Agent": "Mozilla/5.0 (ForeverScribe personal)"}


def _get(s, params):
    os.makedirs(s["cache"], exist_ok=True)
    qs = urllib.parse.urlencode(params)
    p = os.path.join(s["cache"], re.sub(r"[^A-Za-z0-9_.=-]", "_", qs)[:180] + ".json")
    if os.path.exists(p) and time.time() - os.path.getmtime(p) < TTL:
        with open(p) as f:
            return json.load(f)
    req = urllib.request.Request(BASE + "?" + qs, headers=headers(s["key"]))
    with urllib.request.urlopen(req, timeout=20) as r:
        d = json.load(r)
    with open(p, "w") as f:
        json.dump(d, f)
    return d


# ---------- whole-market snapshot (craft --profit) ----------
FETCH = {}  # tests replace "page"


def _page(s, market, page):
    """One page of the market listing (not cached: the snapshot below is the cache)."""
    if FETCH.get("page"):
        return FETCH["page"](market, page)
    qs = urllib.parse.urlencode({"market": market, "sort": "name", "dir": "asc", "page": page, "per": PER_PAGE, "locale": "en"})
    req = urllib.request.Request(BASE + "?" + qs, headers=headers(s["key"]))
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def _num(v):
    try:
        n = int(round(float(v)))
    except (TypeError, ValueError):
        return None
    return n if n >= 0 else None


def compact_row(r):
    """[median, min, listed, 7d, 30d, other faction median, is-recipe] in copper."""
    o = r.get("other") or {}
    return [_num(r.get("median")), _num(r.get("minBuyout")), _num(r.get("quantity")), _num(r.get("median7d")),
            _num(r.get("median30d")), _num(o.get("median")), 1 if (r.get("itemClass") or "") == "Recipe" else 0]


def epoch(iso):
    if not iso:
        return 0
    try:
        import calendar
        return calendar.timegm(time.strptime(str(iso)[:19], "%Y-%m-%dT%H:%M:%S"))
    except ValueError:
        return 0


def snapshot_path(cfg, market):
    d = os.environ.get("FOREVERSCRIBE_PRICE_DIR") or cfg.path("prices")
    return os.path.join(d, "market-%s.json" % re.sub(r"[^a-z0-9.]", "_", market.lower()))


def _read_json(p):
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def market_snapshot(cfg=None, market=None, max_age=SNAPSHOT_MAX_AGE, force=False, log=None):
    """{market, label, capturedAt, fetchedAt, items: {id: compact_row}}, cached on disk. Asked again at most every
    max_age seconds: one page says whether wow.gg's AH scan changed; the whole market (~33 pages) is fetched only
    then. Raises Disabled when [ah] is off."""
    cfg = cfg or C.load()
    s = settings(cfg)
    if not s["enabled"]:
        raise Disabled("AH prices are off. Turn them on in config.toml: [ah] enabled = true, wowgg_key, market "
                       "(see `foreverscribe ah --help`).")
    market = market or s["market"]
    if not market:
        raise Disabled("Set [ah] market in config.toml (for example forever.pvp.alliance.us).")
    path = snapshot_path(cfg, market)
    old = _read_json(path) or {}
    if not force and old.get("items") and time.time() - (old.get("fetchedAt") or 0) < max_age:
        return old
    first = _page(s, market, 1)
    cap = first.get("capturedAt") or first.get("lastScanAt") or ""
    if not force and old.get("capturedAt") == cap and old.get("items"):
        snap = old
    else:
        if not first.get("pricesAvailable", True):
            raise Disabled("wow.gg has no prices for market %s right now" % market)
        pages = min(int(first.get("pages") or 1), MAX_PAGES)
        items = {}
        for n in range(1, pages + 1):
            d = first if n == 1 else _page(s, market, n)
            if n > 1:
                time.sleep(PAGE_PAUSE)
            for r in d.get("rows") or []:
                iid = _num(r.get("itemId"))
                if iid:
                    items[str(iid)] = compact_row(r)
        snap = {"market": market, "label": first.get("label") or "", "capturedAt": cap, "items": items}
        if log:
            log("ah: fetched %s (%d items, %d pages, scan %s)" % (market, len(items), pages, cap))
    snap["fetchedAt"] = int(time.time())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp.%d" % os.getpid()
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(snap, f, separators=(",", ":"))
    os.replace(tmp, path)
    return snap


def money(c):
    if c is None:
        return "-"
    c = int(c)
    g, s, cu = c // 10000, (c // 100) % 100, c % 100
    return ("%dg " % g if g else "") + ("%ds " % s if g or s else "") + "%dc" % cu


def lookup(term, market=None, s=None):
    s = s or settings()
    if not s["enabled"]:
        raise Disabled("AH prices are off. Turn them on in config.toml: [ah] enabled = true, wowgg_key, market "
                       "(see `foreverscribe ah --help`).")
    market = market or s["market"]
    if not market:
        raise Disabled("Set [ah] market in config.toml (for example forever.pvp.alliance.us).")
    d = _get(s, {"market": market, "q": str(term), "sort": "name", "dir": "asc", "page": 1, "per": 10, "locale": "en"})
    rows = d.get("rows") or []
    t = str(term).strip().lower()
    exact = [r for r in rows if str(r.get("itemId")) == t or (r.get("name") or "").lower() == t]
    return (exact or rows), d.get("capturedAt")


def line(r):
    o = r.get("other") or {}
    return "%s [%s]: min %s | median %s | 7d %s | 30d %s | qty %s | other faction median %s" % (
        r.get("name"), r.get("itemId"), money(r.get("minBuyout")), money(r.get("median")), money(r.get("median7d")),
        money(r.get("median30d")), r.get("quantity"), money(o.get("median")))


def _opt(a, name):
    if name in a:
        i = a.index(name)
        v = a[i + 1] if i + 1 < len(a) else None
        del a[i:i + 2]
        return v
    return None


def _fmt_time(t):
    from . import queries as Q
    return Q.fmt_time(t)


def goonberg_rows(con, gbs, term, data_dir, online=True):
    """Goonberg price rows for one term: [{itemId, name, price, usual, qty, minBuyout, median}] (copper).
    minBuyout/median repeat price/usual so callers written for wow.gg rows (wowhead `craft`) read them too."""
    from . import goonberg as GB
    found = GB.find_items(con, term, data_dir, market=gbs["market"], online=online)
    have = GB.prices(con, gbs["market"], [i for i, _ in found])
    rows = []
    for iid, name in found:
        p = have.get(iid)
        if not p:
            continue
        rows.append({"itemId": iid, "name": name or GB.item_name(con, iid, data_dir, online) or "item %d" % iid,
                     "price": p["price"], "usual": p["usual"], "qty": p["qty"],
                     "minBuyout": p["price"], "median": p["usual"] or p["price"]})
    return rows, found


def goonberg_line(r):
    return "%s [%s]: market %s | usual %s | qty %s" % (r["name"], r["itemId"], money(r["price"]),
                                                       money(r["usual"]) if r.get("usual") else "-",
                                                       r["qty"] if r.get("qty") is not None else "-")


def goonberg_header(gbs, term):
    age = gbs.get("age_days")
    stale = "" if gbs.get("fresh") else ", STALE: %s old" % ("%.0f days" % age if age is not None else "unknown age")
    return "# %s (Goonberg (in-game), %s, prices from %s%s)" % (term, gbs.get("label") or gbs["market"],
                                                               _fmt_time(gbs.get("data_at")), stale)


GOONBERG_NOTE = ("Prices: Goonberg (in-game): what Goonberg Terminal shows in game (Goonberg Data = Blizzard's AH data, "
                 "plus your own scans), exported %s. market = cheapest listings now; usual = its recent typical price.")


def main(a=None):
    a = list(sys.argv[1:] if a is None else a)
    source = (_opt(a, "--source") or "auto").lower()
    if source not in ("auto", "goonberg", "wowgg"):
        print("--source is auto, goonberg or wowgg")
        return 2
    no_ingest = "--no-ingest" in a
    if no_ingest:
        a.remove("--no-ingest")
    market, as_json = None, False
    if "--market" in a:
        i = a.index("--market")
        market = a[i + 1]
        del a[i:i + 2]
    if "--json" in a:
        a.remove("--json")
        as_json = True
    if a[:1] == ["--market-scan"]:
        try:
            snap = market_snapshot(market=market, force="--force" in a, max_age=0 if "--force" in a else SNAPSHOT_MAX_AGE)
        except Disabled as e:
            print(json.dumps({"disabled": True, "error": str(e)}) if as_json else str(e))
            return 6
        except (OSError, ValueError) as e:
            print(str(e))
            return 2
        info = {"market": snap.get("market"), "items": len(snap.get("items") or {}), "scan": snap.get("capturedAt")}
        print(json.dumps(info) if as_json else "%s: %d items, AH scan %s. Prices: AHledger via wow.gg" % (
            info["market"], info["items"], info["scan"]))
        return 0
    if not a or a[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    cfg = C.load()
    s = settings(cfg)
    out = []
    gbs, con = None, None
    if source in ("auto", "goonberg"):
        from . import goonberg as GB
        from . import store
        con = store.connect(cfg.db)
        if not no_ingest:
            try:
                store.ingest_all(con, cfg.sources, extra=C.extra_sv_patterns(cfg))
            except Exception:  # a bad file never blocks a price answer
                pass
        try:
            max_age = float(cfg.section("ah").get("goonberg_max_age_days") or GB.FRESH_DAYS)
        except (TypeError, ValueError):
            max_age = GB.FRESH_DAYS
        gbs = GB.status(con, max_age_days=max_age, market=market if source == "goonberg" else None, wowgg_market=s["market"])
    use_gb = gbs is not None and (source == "goonberg" or gbs["fresh"] or not s["enabled"])
    if source == "goonberg" and not gbs:
        msg = ("No Goonberg prices yet. In game: install Goonberg Terminal, type /scribe goonberg on (or Options > "
               "ForeverScribe > Agent AH prices), wait a minute, then /reload.")
        print(json.dumps({"disabled": True, "source": "goonberg", "error": msg}) if as_json else msg)
        return 6
    if use_gb:
        online = not os.environ.get("FOREVERSCRIBE_OFFLINE")
        for term in a:
            rows, found = goonberg_rows(con, gbs, term, cfg.data_dir, online)
            if not rows and source == "auto" and s["enabled"]:
                try:  # Goonberg has no price for it: wow.gg may
                    wrows, cap = lookup(term, market, s)
                except (Disabled, OSError, ValueError):
                    wrows, cap = [], None
                if as_json:
                    out.append({"term": term, "source": "wowgg", "capturedAt": cap,
                                "rows": [{k: v for k, v in r.items() if k != "historyPoints"} for r in wrows[:5]]})
                else:
                    print("# %s (no Goonberg price; wow.gg %s, scan %s)" % (term, market or s["market"], cap))
                    for r in wrows[:5]:
                        print(line(r))
                    if not wrows:
                        print("no listings found")
                continue
            if as_json:
                out.append({"term": term, "source": "goonberg", "market": gbs["market"], "label": gbs.get("label"),
                            "data_at": gbs.get("data_at"), "exported_at": gbs.get("exported_at"),
                            "stale": not gbs.get("fresh"), "rows": rows[:5]})
                continue
            print(goonberg_header(gbs, term))
            for r in rows[:5]:
                print(goonberg_line(r))
            if not rows:
                print("no Goonberg price for %s" % (", ".join("%s [%s]" % (n or "?", i) for i, n in found[:5]) if found
                                                    else "an item called %r (try its item ID)" % term))
        if as_json:
            print(json.dumps(out, indent=1))
        else:
            print(GOONBERG_NOTE % _fmt_time(gbs.get("exported_at")))
        con.close()
        return 0
    if con is not None:
        con.close()
    try:
        for term in a:
            rows, cap = lookup(term, market, s)
            if as_json:
                out.append({"term": term, "capturedAt": cap,
                            "rows": [{k: v for k, v in r.items() if k != "historyPoints"} for r in rows[:5]]})
                continue
            print("# %s (wow.gg %s, scan %s%s)" % (term, market or s["market"], cap,
                                               "; Goonberg's export is %.0f days old" % gbs["age_days"]
                                               if gbs and gbs.get("age_days") is not None else ""))
            for r in rows[:5]:
                print(line(r))
            if not rows:
                print("no listings found")
    except Disabled as e:
        hint = "" if gbs else (" Or, in game with Goonberg Terminal: /scribe goonberg on (ForeverScribe 0.12+) and your "
                               "agent gets the prices Goonberg shows you.")
        if as_json:
            print(json.dumps({"disabled": True, "error": str(e) + hint}))
        else:
            print(str(e) + hint)
        return 6
    if as_json:
        print(json.dumps(out, indent=1))
    else:
        print("Prices: AHledger via wow.gg")
    return 0


if __name__ == "__main__":
    sys.exit(main())
