"""Goonberg Terminal's in-game prices, exported by the addon for the agent (0.12, opt-in: /scribe goonberg on).

The addon writes `ForeverScribeDB.goonberg.markets[<market>]` = {key, label, packAt, scanAt, exportedAt, n, total,
full, cut, chunks = {"itemID,price,usual,qty;...", ...}} (copper; `usual` and `qty` may be empty). These are the
numbers Goonberg Terminal shows in game: its Goonberg Data pack (Blizzard's daily AH data for your market) merged
with your own AH scans, whichever is newer. Only the newest export per market is kept, and nothing older than
30 days (Blizzard's data is for your own use and isn't kept longer than that).

`foreverscribe ah <item>` prefers these when the export is fresh (`[ah] goonberg_max_age_days`, default 3) and falls
back to wow.gg (`[ah]` key) otherwise; `--source goonberg|wowgg` picks one.
"""

import glob
import json
import os
import re
import time

KEEP = 30 * 86400
FRESH_DAYS = 3

SCHEMA = """
CREATE TABLE IF NOT EXISTS goonberg_markets (
    market TEXT PRIMARY KEY, label TEXT, pack_at INTEGER, scan_at INTEGER, exported_at INTEGER, items INTEGER,
    total INTEGER, full INTEGER, cut REAL, char_key TEXT, ingested_at INTEGER
);
CREATE TABLE IF NOT EXISTS goonberg_prices (
    market TEXT NOT NULL, item_id INTEGER NOT NULL, price INTEGER, usual INTEGER, qty INTEGER,
    PRIMARY KEY (market, item_id)
);
"""


def _int(v):
    if isinstance(v, bool):
        return None
    if isinstance(v, (int, float)):
        return int(v)
    try:
        return int(str(v).strip()) if str(v).strip() else None
    except ValueError:
        return None


def parse_chunks(chunks):
    """{itemID: (price, usual, qty)} from the addon's "id,price,usual,qty;..." strings. Bad entries are skipped."""
    out = {}
    if isinstance(chunks, dict):
        chunks = [chunks[k] for k in sorted(chunks, key=lambda k: (not isinstance(k, int), str(k)))]
    for ch in chunks or []:
        if not isinstance(ch, str):
            continue
        for ent in ch.split(";"):
            parts = ent.split(",")
            iid = _int(parts[0]) if parts and parts[0] else None
            price = _int(parts[1]) if len(parts) > 1 else None
            if not iid or iid <= 0 or price is None or price < 0:
                continue
            usual = _int(parts[2]) if len(parts) > 2 else None
            qty = _int(parts[3]) if len(parts) > 3 else None
            out[iid] = (price, usual if usual and usual > 0 else None, qty if qty is not None and qty >= 0 else None)
    return out


def ingest(con, root, now=None):
    """ForeverScribeDB.goonberg from one SavedVariables file. Returns the number of markets replaced."""
    now = int(now or time.time())
    con.executescript(SCHEMA)
    markets = root.get("markets") if isinstance(root, dict) else None
    n = 0
    for key, m in (markets.items() if isinstance(markets, dict) else []):
        if not isinstance(m, dict):
            continue
        market = m.get("key") if isinstance(m.get("key"), str) and m.get("key") else str(key)
        exported = _int(m.get("exportedAt"))
        if not exported:
            continue
        row = con.execute("SELECT exported_at FROM goonberg_markets WHERE market=?", (market,)).fetchone()
        if row and (row[0] or 0) >= exported:
            continue  # this export (or a newer one) is already in
        prices = parse_chunks(m.get("chunks"))
        if not prices:
            continue
        con.execute("DELETE FROM goonberg_prices WHERE market=?", (market,))
        con.executemany("INSERT INTO goonberg_prices (market, item_id, price, usual, qty) VALUES (?,?,?,?,?)",
                        [(market, iid, p, u, q) for iid, (p, u, q) in prices.items()])
        cut = m.get("cut")
        con.execute("INSERT OR REPLACE INTO goonberg_markets (market, label, pack_at, scan_at, exported_at, items, total,"
                    " full, cut, char_key, ingested_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                    (market, m.get("label") if isinstance(m.get("label"), str) else market, _int(m.get("packAt")),
                     _int(m.get("scanAt")), exported, len(prices), _int(m.get("total")), 1 if m.get("full") else 0,
                     float(cut) if isinstance(cut, (int, float)) and not isinstance(cut, bool) else None,
                     m.get("by") if isinstance(m.get("by"), str) else None, now))
        n += 1
    prune(con, now)
    return n


def prune(con, now=None):
    """Drop exports older than 30 days (Blizzard's data isn't kept longer)."""
    now = int(now or time.time())
    con.executescript(SCHEMA)
    old = [r[0] for r in con.execute("SELECT market FROM goonberg_markets WHERE COALESCE(exported_at,0) < ?", (now - KEEP,))]
    for m in old:
        con.execute("DELETE FROM goonberg_prices WHERE market=?", (m,))
        con.execute("DELETE FROM goonberg_markets WHERE market=?", (m,))
    return len(old)


def data_at(m):
    """When the prices are from: the newer of the Goonberg Data pack and your own last AH scan."""
    return max(m.get("pack_at") or 0, m.get("scan_at") or 0) or m.get("exported_at")


def markets(con):
    con.executescript(SCHEMA)
    return [dict(r) for r in con.execute("SELECT * FROM goonberg_markets ORDER BY exported_at DESC")]


def _fold(s):
    return re.sub(r"[^a-z0-9]", "", (s or "").lower())


def pick_market(con, wanted=None, wowgg_market=None):
    """The export to answer from: the one named (`US PvP - Alliance` or a wow.gg key like forever.pvp.alliance.us),
    else the one matching [ah] market, else the newest."""
    ms = markets(con)
    if not ms:
        return None

    def match(w):
        w = str(w)
        if w.startswith("forever."):  # wow.gg market key: forever.<normal|pvp>.<alliance|horde>.<us|eu>
            parts = w.split(".")
            if len(parts) >= 4:
                rs = {"normal": "normal", "pvp": "pvp", "pve": "normal"}.get(parts[1], parts[1])
                for m in ms:
                    f = _fold(m["market"])
                    if f.startswith(_fold(parts[3])) and rs in f and _fold(parts[2]) in f and "neutral" not in f:
                        return m
            return None
        for m in ms:
            if _fold(m["market"]) == _fold(w) or _fold(m.get("label")) == _fold(w):
                return m
        return None

    if wanted:
        return match(wanted)
    return (match(wowgg_market) if wowgg_market else None) or ms[0]


def status(con, now=None, max_age_days=FRESH_DAYS, market=None, wowgg_market=None):
    """{market row..., data_at, age_days, fresh} or None without an export."""
    m = pick_market(con, market, wowgg_market)
    if not m:
        return None
    now = int(now or time.time())
    at = data_at(m)
    age = (now - at) / 86400.0 if at else None
    return dict(m, data_at=at, age_days=age, fresh=age is not None and age <= max_age_days)


def prices(con, market, ids):
    out = {}
    ids = [int(i) for i in ids]
    for i in range(0, len(ids), 500):
        part = ids[i:i + 500]
        for r in con.execute("SELECT item_id, price, usual, qty FROM goonberg_prices WHERE market=? AND item_id IN (%s)"
                             % ",".join("?" * len(part)), [market] + part):
            out[r[0]] = {"price": r[1], "usual": r[2], "qty": r[3]}
    return out


# ---------------------------------------------------------------------------
# item names: Goonberg's data has IDs only
# ---------------------------------------------------------------------------

def _names_local(con, data_dir=None):
    """{itemID: name} from what this install already knows: the characters' items, loot/mail events, vendor lists,
    the shipped vendor price list, cached Wowhead tooltips and cached wow.gg rows."""
    names = {}

    def add(i, n):
        i = _int(i)
        if i and isinstance(n, str) and n and i not in names:
            names[i] = n

    for r in con.execute("SELECT DISTINCT item_id, name FROM items WHERE name IS NOT NULL"):
        add(r[0], r[1])
    for (pj,) in con.execute("SELECT payload_json FROM events WHERE type IN ('ITEM_ACQUIRED','ITEM_REMOVED','LOOT','AUCTION_SOLD',"
                             "'AUCTION_WON','AUCTION_EXPIRED') ORDER BY t DESC LIMIT 20000"):
        try:
            p = json.loads(pj or "{}")
        except ValueError:
            continue
        add(p.get("itemID"), p.get("name") or p.get("item"))
    for (js,) in con.execute("SELECT json FROM sections WHERE section='vendors'"):
        try:
            v = json.loads(js)
        except ValueError:
            continue
        npcs = v.get("npcs") or {}
        for n in (npcs.values() if isinstance(npcs, dict) else npcs):
            its = (n or {}).get("items") or []
            for it in (its.values() if isinstance(its, dict) else its):
                if isinstance(it, dict):
                    add(it.get("itemID"), it.get("name"))
    here = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data", "vendor-prices.json")
    try:
        with open(here, encoding="utf-8") as f:
            for i, v in (json.load(f).get("items") or {}).items():
                if isinstance(v, list) and len(v) > 1:
                    add(i, v[1])
    except (OSError, ValueError):
        pass
    if data_dir:
        for p in glob.glob(os.path.join(data_dir, "wowhead-cache", "item-*.json")):
            m = re.search(r"item-(\d+)\.json$", p)
            if not m or int(m.group(1)) in names:
                continue
            try:
                with open(p, encoding="utf-8") as f:
                    add(m.group(1), json.load(f).get("name"))
            except (OSError, ValueError):
                pass
        for p in glob.glob(os.path.join(data_dir, "ah-cache", "*.json")):
            try:
                with open(p, encoding="utf-8") as f:
                    for r in json.load(f).get("rows") or []:
                        add(r.get("itemId"), r.get("name"))
            except (OSError, ValueError, AttributeError):
                pass
    return names


SEARCH = {}  # tests replace "search" (Wowhead suggestions) and "tooltip"


def _wowhead_search(q):
    if SEARCH.get("search"):
        return SEARCH["search"](q)
    from . import waypoints
    return waypoints.FETCH["search"](q)


def _wowhead_name(iid):
    if SEARCH.get("tooltip"):
        return SEARCH["tooltip"](iid)
    try:
        from . import wowhead
        t = wowhead.tooltip("item", iid)
    except Exception:  # network trouble never breaks a price answer
        return None
    return t.get("name") if isinstance(t, dict) else None


def find_items(con, term, data_dir=None, market=None, online=True):
    """[(itemID, name)] for a term: an item ID, or a name (exact first, then contains). Names come from local data;
    Wowhead Forever's name search fills in names nothing local has seen."""
    names = _names_local(con, data_dir)
    t = str(term).strip()
    if t.isdigit():
        iid = int(t)
        n = names.get(iid) or (_wowhead_name(iid) if online else None)
        return [(iid, n)]
    f = t.lower()
    exact = [(i, n) for i, n in names.items() if n.lower() == f]
    if exact:
        return sorted(exact)
    if online:
        res = _wowhead_search(t) or []
        hits = [(int(r["id"]), r.get("name")) for r in res if isinstance(r, dict) and r.get("type") == 3
                and isinstance(r.get("id"), int) and r.get("name")]
        ex = [h for h in hits if h[1].lower() == f]
        if ex:
            return ex
        if hits:
            names.update({i: n for i, n in hits if i not in names})
    part = [(i, n) for i, n in names.items() if f in n.lower()]
    if market and part:  # only the ones Goonberg prices, best first
        have = prices(con, market, [i for i, _ in part])
        part = [p for p in part if p[0] in have] or part
    return sorted(part, key=lambda x: (len(x[1]), x[1]))[:10]


def item_name(con, iid, data_dir=None, online=True):
    return _names_local(con, data_dir).get(int(iid)) or (_wowhead_name(int(iid)) if online else None)
