"""WoW: Forever auction-house prices from wow.gg (data by AHledger). Off unless you turn it on.

  foreverscribe ah <item name or id> [...]      price line per item
  foreverscribe ah --market forever.normal.alliance.us <item>
  foreverscribe ah --json <item>
  foreverscribe ah --market-scan [--force]       refresh the cached whole-market snapshot (`craft --profit` uses it)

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


def main(a=None):
    a = list(sys.argv[1:] if a is None else a)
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
    s = settings()
    out = []
    try:
        for term in a:
            rows, cap = lookup(term, market, s)
            if as_json:
                out.append({"term": term, "capturedAt": cap,
                            "rows": [{k: v for k, v in r.items() if k != "historyPoints"} for r in rows[:5]]})
                continue
            print("# %s (%s, scan %s)" % (term, market or s["market"], cap))
            for r in rows[:5]:
                print(line(r))
            if not rows:
                print("no listings found")
    except Disabled as e:
        if as_json:
            print(json.dumps({"disabled": True, "error": str(e)}))
        else:
            print(str(e))
        return 6
    if as_json:
        print(json.dumps(out, indent=1))
    else:
        print("Prices: AHledger via wow.gg")
    return 0


if __name__ == "__main__":
    sys.exit(main())
