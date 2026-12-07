"""One record per real character, even when names repeat (0.12).

WoW: Forever lets one account have several characters with the same first name (a surname tells them apart) and
the client's realm name can be empty, so addon versions before 0.12 kept every "Pixelpop" under one `:Pixelpop` record:
mage and rogue snapshots, both quest histories, one event log. From 0.12 the addon keys each character by its
`UnitGUID("player")` ("Player-<server>-<id>"), and this module

  * splits a merged older record into one character per class/race (`split`): every snapshot carries its class, and
    sessions, events, quest completions, loot, deaths and dungeon runs follow the snapshot/session they came from;
    data with only a timestamp (bank, recipes, sections, NPC sightings) follows whoever was playing at that time;
  * hands an older record to the GUID-keyed character it belongs to once that character plays 0.12 (`adopt`);
  * remembers both moves in `char_aliases`, so the old record (it stays in the SavedVariables file) never comes
    back as its own character on a later ingest;
  * runs once over an existing database on upgrade (`migrate`), after a backup copy of the file.

Everything here is idempotent: running it again changes nothing.
"""

import bisect
import json
import os
import re
import sqlite3
import time

GUID_RE = re.compile(r"^Player-(\d+)-([0-9A-Fa-f]+)$")
MIGRATION_FLAG = "chars_v012"

SCHEMA = """
CREATE TABLE IF NOT EXISTS char_aliases (
    source_key TEXT NOT NULL, class TEXT NOT NULL, race TEXT NOT NULL, char_key TEXT NOT NULL, at INTEGER,
    PRIMARY KEY (source_key, class, race)
);
"""


def is_guid(key):
    return bool(key) and bool(GUID_RE.match(str(key)))


def key_parts(key):
    """(realm, first name) of an older 'Realm:Name' key (a split key adds '#CLASS')."""
    realm, _, name = str(key).rpartition(":")
    return realm, name.split("#", 1)[0]


def _norm(v):
    return re.sub(r"[^a-z0-9]", "", str(v or "").lower())


def ident(snap):
    """Identity fields of one snapshot dict."""
    i = snap.get("identity") if isinstance(snap, dict) and isinstance(snap.get("identity"), dict) else {}
    out = {k: i.get(k) for k in ("name", "surname", "realm", "class", "race", "faction", "guid")}
    for k, v in list(out.items()):
        if not isinstance(v, str) or v == "":
            out[k] = None
    return out


def _realm_ok(a, b):
    return not a or not b or _norm(a) == _norm(b)


def _table_exists(con, name):
    return con.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", (name,)).fetchone() is not None


def ensure_schema(con):
    con.executescript(SCHEMA)


# ---------------------------------------------------------------------------
# where things go
# ---------------------------------------------------------------------------

def alias_target(con, source_key, cls, race):
    """The character an older record's (class, race) was moved to, following later adoptions."""
    row = con.execute("SELECT char_key FROM char_aliases WHERE source_key=? AND ((class=? AND race=?) OR (class='' AND race=''))"
                      " ORDER BY class DESC LIMIT 1", (source_key, cls or "", race or "")).fetchone()
    seen = set()
    target = row[0] if row else None
    while target and target not in seen:  # an alias target can itself have been handed to a GUID later
        seen.add(target)
        nxt = con.execute("SELECT char_key FROM char_aliases WHERE source_key=? AND class='' AND race=''",
                          (target,)).fetchone()
        if not nxt:
            break
        target = nxt[0]
    return target


def _has_alias(con, source_key):
    return con.execute("SELECT 1 FROM char_aliases WHERE source_key=?", (source_key,)).fetchone() is not None


def _set_alias(con, source_key, cls, race, target, now):
    con.execute("INSERT INTO char_aliases (source_key, class, race, char_key, at) VALUES (?,?,?,?,?)"
                " ON CONFLICT(source_key, class, race) DO UPDATE SET char_key=excluded.char_key, at=excluded.at",
                (source_key, cls or "", race or "", target, now))


def _group_target(con, K, cls, race, name, realm, taken):
    """Where one (class, race) of a merged record goes: an alias, the GUID character it already is, the single older
    record of that character with a realm name, or a new key 'Realm:Name#CLASS'."""
    t = alias_target(con, K, cls, race)
    if t:
        return t
    cands = [dict(r) for r in con.execute(
        "SELECT char_key, realm, name, class, race FROM characters WHERE char_key != ? AND class=? AND race=?",
        (K, cls, race))]
    cands = [c for c in cands if _norm(c["name"] or key_parts(c["char_key"])[1]) == _norm(name)
             and _realm_ok(c["realm"], realm)]
    guids = [c for c in cands if is_guid(c["char_key"])]
    if len(guids) == 1:
        return guids[0]["char_key"]
    named = [c for c in cands if not is_guid(c["char_key"]) and c["realm"] and "#" not in c["char_key"]]
    if not realm and len(named) == 1:
        return named[0]["char_key"]
    base = "%s#%s" % (K.split("#", 1)[0], cls or "UNKNOWN")
    key = base if base not in taken else "%s-%s" % (base, race or "unknown")
    return key


# ---------------------------------------------------------------------------
# moving rows
# ---------------------------------------------------------------------------

class _Clock(object):
    """Who was playing at time t, from the moved sessions (or, without any, the nearest snapshot)."""

    def __init__(self, con, targets, snaps, fallback):
        self.fallback = fallback
        self.windows = []
        if targets:
            q = "SELECT char_key, start, COALESCE(MAX(COALESCE(ended,0), COALESCE(last,0)), start) AS stop FROM sessions" \
                " WHERE char_key IN (%s) AND start IS NOT NULL ORDER BY start" % ",".join("?" * len(targets))
            self.windows = [(r["start"], r["stop"] or r["start"], r["char_key"]) for r in con.execute(q, list(targets))]
        self.starts = [w[0] for w in self.windows]
        self.snaps = sorted((s["captured_at"], s["target"]) for s in snaps if s["captured_at"] is not None)
        self.snap_t = [s[0] for s in self.snaps]

    def at(self, t):
        if t is None:
            return self.fallback
        if self.windows:
            i = bisect.bisect_right(self.starts, t) - 1
            best, dist = None, None
            for j in (i, i + 1, i - 1):
                if 0 <= j < len(self.windows):
                    s, e, ck = self.windows[j]
                    d = 0 if s <= t <= e + 600 else min(abs(t - s), abs(t - e))
                    if dist is None or d < dist:
                        best, dist = ck, d
            if best:
                return best
        if self.snaps:
            i = bisect.bisect_left(self.snap_t, t)
            near = [self.snaps[j] for j in (i - 1, i) if 0 <= j < len(self.snaps)]
            return min(near, key=lambda s: abs(s[0] - t))[1]
        return self.fallback


def _ensure_char(con, key, now):
    con.execute("INSERT OR IGNORE INTO characters (char_key, last_ingest_at) VALUES (?, ?)", (key, now))


def _refresh_char(con, key, now, src=None):
    """Display fields and current-state tables of one character from its own newest snapshot."""
    from . import store
    rows = con.execute("SELECT json, captured_at FROM snapshots WHERE char_key=? ORDER BY captured_at DESC, id DESC LIMIT 30",
                       (key,)).fetchall()
    snap, at = None, None
    for r in rows:
        s = json.loads(r["json"])
        if not store._degraded(s):
            snap, at = s, r["captured_at"]
            break
    if snap is None and rows:
        snap, at = json.loads(rows[0]["json"]), rows[0]["captured_at"]
    if snap is not None:
        store._apply_current(con, key, {}, snap, at, now)
    ev = con.execute("SELECT MAX(t) FROM events WHERE char_key=?", (key,)).fetchone()[0]
    con.execute("UPDATE characters SET last_event_at=?, last_ingest_at=? WHERE char_key=?", (ev, now, key))
    if src:
        con.execute("UPDATE characters SET source_path=COALESCE(source_path, ?), source_mtime=COALESCE(source_mtime, ?),"
                    " account=COALESCE(account, ?), last_live_at=MAX(COALESCE(last_live_at,0), COALESCE(?,0))"
                    " WHERE char_key=?", (src.get("source_path"), src.get("source_mtime"), src.get("account"),
                                          src.get("last_live_at"), key))


def _move(con, K, snap_target, latest, now):
    """Move every row of character K to the characters snap_target names ({snapshot id: key}); rows that can't be
    tied to a snapshot or session follow whoever played at their time. Merge rules: the newer row wins."""
    snaps = [dict(r) for r in con.execute("SELECT id, captured_at, session, sha256, json FROM snapshots WHERE char_key=?", (K,))]
    for s in snaps:
        s["target"] = snap_target.get(s["id"], latest)
    targets = sorted(set(s["target"] for s in snaps) | {latest})
    for t in targets:
        _ensure_char(con, t, now)
    src = con.execute("SELECT * FROM characters WHERE char_key=?", (K,)).fetchone()
    src = dict(src) if src else {}

    # sessions and events: by the session's snapshot, else the nearest snapshot in time
    by_session = {}
    for s in snaps:
        if s["session"]:
            by_session.setdefault(s["session"], s["target"])
    snap_clock = _Clock(con, [], snaps, latest)
    for r in con.execute("SELECT session_id, start FROM sessions WHERE char_key=?", (K,)).fetchall():
        t = by_session.get(r["session_id"]) or snap_clock.at(r["start"])
        by_session[r["session_id"]] = t
        con.execute("UPDATE sessions SET char_key=? WHERE session_id=?", (t, r["session_id"]))
    for r in con.execute("SELECT DISTINCT session FROM events WHERE char_key=?", (K,)).fetchall():
        sid = r["session"]
        t = by_session.get(sid)
        if not t and sid:
            known = con.execute("SELECT char_key FROM sessions WHERE session_id=?", (sid,)).fetchone()
            t = known[0] if known and known[0] != K else None
        if t:
            con.execute("UPDATE events SET char_key=? WHERE char_key=? AND session IS ?", (t, K, sid))
        else:  # no session: one at a time by time
            for e in con.execute("SELECT event_id, t FROM events WHERE char_key=? AND session IS ?", (K, sid)).fetchall():
                con.execute("UPDATE events SET char_key=? WHERE event_id=?", (snap_clock.at(e["t"]), e["event_id"]))

    clock = _Clock(con, targets, snaps, latest)

    # completed quests: the snapshots' own lists (per character in the client) + QUEST_COMPLETED events
    first_seen = {}
    for s in snaps:
        try:
            ids = json.loads(s["json"]).get("questsCompleted")
        except ValueError:
            ids = None
        ids = ids.values() if isinstance(ids, dict) else (ids or [])
        for q in ids:
            if isinstance(q, int):
                k = (s["target"], q)
                if k not in first_seen or (s["captured_at"] or 0) < first_seen[k]:
                    first_seen[k] = s["captured_at"]
    done_by = {}
    for (t, q) in first_seen:
        done_by.setdefault(q, set()).add(t)
    for r in con.execute("SELECT char_key, payload_json FROM events WHERE type='QUEST_COMPLETED' AND char_key IN (%s)"
                         % ",".join("?" * len(targets)), targets).fetchall():
        try:
            q = json.loads(r["payload_json"] or "{}").get("questID")
        except ValueError:
            q = None
        if isinstance(q, int):
            done_by.setdefault(q, set()).add(r["char_key"])
    for r in con.execute("SELECT * FROM quests_completed WHERE char_key=?", (K,)).fetchall():
        for t in sorted(done_by.get(r["quest_id"]) or {clock.at(r["completed_at"] or r["first_seen_at"])}):
            fs = first_seen.get((t, r["quest_id"]), r["first_seen_at"])
            con.execute(
                "INSERT INTO quests_completed (char_key, quest_id, title, completed_at, first_seen_at, source) VALUES (?,?,?,?,?,?)"
                " ON CONFLICT(char_key, quest_id) DO UPDATE SET title=COALESCE(quests_completed.title, excluded.title),"
                " completed_at=COALESCE(quests_completed.completed_at, excluded.completed_at),"
                " first_seen_at=MIN(COALESCE(quests_completed.first_seen_at, excluded.first_seen_at),"
                " COALESCE(excluded.first_seen_at, quests_completed.first_seen_at))",
                (t, r["quest_id"], r["title"], r["completed_at"], fs, r["source"]))
    con.execute("DELETE FROM quests_completed WHERE char_key=?", (K,))

    # snapshots last-but-one: the quest lists above read them under K
    for s in snaps:
        con.execute("UPDATE OR IGNORE snapshots SET char_key=? WHERE id=?", (s["target"], s["id"]))
    con.execute("DELETE FROM snapshots WHERE char_key=?", (K,))

    # bank: one scan, whoever was playing then, if newer than what that character has
    bank = con.execute("SELECT MAX(captured_at) FROM items WHERE char_key=? AND location='bank'", (K,)).fetchone()[0]
    if con.execute("SELECT 1 FROM items WHERE char_key=? AND location='bank'", (K,)).fetchone():
        t = clock.at(bank)
        have = con.execute("SELECT MAX(captured_at) FROM items WHERE char_key=? AND location='bank'", (t,)).fetchone()[0]
        if have is None or (bank or 0) > have:
            con.execute("DELETE FROM items WHERE char_key=? AND location='bank'", (t,))
            con.execute("UPDATE OR IGNORE items SET char_key=? WHERE char_key=? AND location='bank'", (t, K))
    con.execute("DELETE FROM items WHERE char_key=?", (K,))  # bags/equipped come back from each one's snapshot
    con.execute("DELETE FROM professions WHERE char_key=?", (K,))

    for prof, at in con.execute("SELECT profession, MAX(scanned_at) FROM recipes WHERE char_key=? GROUP BY profession",
                                (K,)).fetchall():
        t = clock.at(at)
        have = con.execute("SELECT MAX(scanned_at) FROM recipes WHERE char_key=? AND profession=?", (t, prof)).fetchone()[0]
        if have is None or (at or 0) > have:
            con.execute("DELETE FROM recipes WHERE char_key=? AND profession=?", (t, prof))
            con.execute("UPDATE OR IGNORE recipes SET char_key=? WHERE char_key=? AND profession=?", (t, K, prof))
    con.execute("DELETE FROM recipes WHERE char_key=?", (K,))

    for r in con.execute("SELECT * FROM flight_paths WHERE char_key=?", (K,)).fetchall():
        con.execute("INSERT OR IGNORE INTO flight_paths (char_key, name, node_id, continent, first_seen, baseline)"
                    " VALUES (?,?,?,?,?,?)", (clock.at(r["first_seen"]), r["name"], r["node_id"], r["continent"],
                                               r["first_seen"], r["baseline"]))
    con.execute("DELETE FROM flight_paths WHERE char_key=?", (K,))

    for r in con.execute("SELECT * FROM sections WHERE char_key=?", (K,)).fetchall():
        t = clock.at(r["captured_at"])
        have = con.execute("SELECT captured_at FROM sections WHERE char_key=? AND section=?", (t, r["section"])).fetchone()
        if not have or (have[0] or 0) < (r["captured_at"] or 0):
            con.execute("INSERT OR REPLACE INTO sections (char_key, section, captured_at, sha256, json, ingested_at)"
                        " VALUES (?,?,?,?,?,?)", (t, r["section"], r["captured_at"], r["sha256"], r["json"], r["ingested_at"]))
    con.execute("DELETE FROM sections WHERE char_key=?", (K,))
    for r in con.execute("SELECT * FROM section_history WHERE char_key=?", (K,)).fetchall():
        con.execute("INSERT OR IGNORE INTO section_history (char_key, section, captured_at, sha256, json, ingested_at)"
                    " VALUES (?,?,?,?,?,?)", (clock.at(r["captured_at"]), r["section"], r["captured_at"], r["sha256"],
                                               r["json"], r["ingested_at"]))
    con.execute("DELETE FROM section_history WHERE char_key=?", (K,))
    # the merged record kept only the last character's copy of each section; the others get their newest kept version
    for t in targets:
        for r in con.execute("SELECT h.section, h.captured_at, h.sha256, h.json, h.ingested_at FROM section_history h"
                             " WHERE h.char_key=? AND NOT EXISTS (SELECT 1 FROM sections s WHERE s.char_key=h.char_key"
                             " AND s.section=h.section) ORDER BY h.captured_at", (t,)).fetchall():
            con.execute("INSERT OR REPLACE INTO sections (char_key, section, captured_at, sha256, json, ingested_at)"
                        " VALUES (?,?,?,?,?,?)", (t, r["section"], r["captured_at"], r["sha256"], r["json"], r["ingested_at"]))

    cols = [r[1] for r in con.execute("PRAGMA table_info(npc_sightings)")]
    for r in con.execute("SELECT * FROM npc_sightings WHERE char_key=?", (K,)).fetchall():
        t = clock.at(r["last_seen"])
        have = con.execute("SELECT last_seen FROM npc_sightings WHERE char_key=? AND npc_id=? AND map_id=?",
                           (t, r["npc_id"], r["map_id"])).fetchone()
        if not have or (have[0] or 0) < (r["last_seen"] or 0):
            vals = [t if c == "char_key" else r[c] for c in cols]
            con.execute("INSERT OR REPLACE INTO npc_sightings (%s) VALUES (%s)" % (",".join(cols), ",".join("?" * len(cols))), vals)
    con.execute("DELETE FROM npc_sightings WHERE char_key=?", (K,))

    if _table_exists(con, "answer_marks"):
        for r in con.execute("SELECT consumer, last_t, at FROM answer_marks WHERE char_key=?", (K,)).fetchall():
            for t in targets:
                con.execute("INSERT OR IGNORE INTO answer_marks (char_key, consumer, last_t, at) VALUES (?,?,?,?)",
                            (t, r["consumer"], r["last_t"], r["at"]))
        con.execute("DELETE FROM answer_marks WHERE char_key=?", (K,))
    if _table_exists(con, "polestar_state"):
        con.execute("UPDATE polestar_state SET char_key=? WHERE char_key=?", (latest, K))

    con.execute("DELETE FROM characters WHERE char_key=?", (K,))
    for t in targets:
        _refresh_char(con, t, now, src)
    return targets


# ---------------------------------------------------------------------------
# the three operations
# ---------------------------------------------------------------------------

def split(con, K, now=None):
    """Split an older merged record K into one character per (class, race); also hands K's rows to where an earlier
    split or adoption sent them. Returns {key: snapshots} or None when K is one character and was never moved."""
    if is_guid(K):
        return None
    now = int(now or time.time())
    ensure_schema(con)
    rows = [dict(r) for r in con.execute("SELECT id, captured_at, json FROM snapshots WHERE char_key=? ORDER BY captured_at", (K,))]
    if not rows and not con.execute("SELECT 1 FROM characters WHERE char_key=?", (K,)).fetchone():
        return None
    groups = {}
    for r in rows:
        i = ident(json.loads(r["json"]))
        r["g"] = (i["class"], i["race"]) if i["class"] else None
        r["i"] = i
        if r["g"]:
            groups.setdefault(r["g"], []).append(r)
    if len(groups) <= 1 and not _has_alias(con, K):
        return None
    realm, name = key_parts(K)
    named = [r["i"] for r in rows if r["i"]["name"]]
    name = named[-1]["name"] if named else name
    targets, taken = {}, set()
    for g in sorted(groups, key=lambda g: min(r["captured_at"] or 0 for r in groups[g])):
        t = _group_target(con, K, g[0], g[1], name, realm, taken)
        targets[g] = t
        taken.add(t)
    if not targets:  # no class in any snapshot: everything to where an earlier move sent this record
        t = alias_target(con, K, "", "")
        if not t:
            return None
        targets[None] = t
    classed = [r for r in rows if r["g"]]
    latest_g = classed[-1]["g"] if classed else None
    latest = targets.get(latest_g) or next(iter(targets.values()))
    snap_target = {}
    for r in rows:
        if r["g"]:
            snap_target[r["id"]] = targets[r["g"]]
        else:  # an unclassed snapshot follows the nearest classed one
            near = min(classed, key=lambda c: abs((c["captured_at"] or 0) - (r["captured_at"] or 0))) if classed else None
            snap_target[r["id"]] = targets[near["g"]] if near else latest
    _move(con, K, snap_target, latest, now)
    for g, t in targets.items():
        if g:
            _set_alias(con, K, g[0], g[1], t, now)
    return {t: sum(1 for r in rows if snap_target[r["id"]] == t) for t in set(snap_target.values()) | {latest}}


def adopt(con, G, snap, now=None):
    """A 0.12 snapshot names its character's GUID: older records of that same character (same first name, class and
    race, compatible realm) are merged into it. Returns the keys that were merged."""
    if not is_guid(G):
        return []
    now = int(now or time.time())
    ensure_schema(con)
    i = ident(snap)
    if not (i["name"] and i["class"] and i["race"]):
        return []
    cands = [dict(r) for r in con.execute(
        "SELECT char_key, realm, name FROM characters WHERE char_key != ? AND class=? AND race=?", (G, i["class"], i["race"]))]
    cands = [c for c in cands if not is_guid(c["char_key"]) and _norm(c["name"] or key_parts(c["char_key"])[1]) == _norm(i["name"])
             and _realm_ok(c["realm"] or key_parts(c["char_key"])[0], i["realm"])]
    merged = []
    for c in cands:
        L = c["char_key"]
        # a record that still holds two classes is split first; only this character's part comes here
        if split(con, L, now):
            continue
        ids = {r[0]: G for r in con.execute("SELECT id FROM snapshots WHERE char_key=?", (L,))}
        _move(con, L, ids, G, now)
        _set_alias(con, L, "", "", G, now)
        con.execute("UPDATE char_aliases SET char_key=? WHERE char_key=?", (G, L))
        merged.append(L)
    # the parts of split records that were this character
    for (src,) in con.execute("SELECT DISTINCT source_key FROM char_aliases WHERE class=? AND race=? AND char_key != ?",
                              (i["class"], i["race"], G)).fetchall():
        tgt = alias_target(con, src, i["class"], i["race"])
        if tgt and not is_guid(tgt) and _norm(key_parts(src)[1]) == _norm(i["name"]) and tgt not in merged:
            if con.execute("SELECT 1 FROM characters WHERE char_key=?", (tgt,)).fetchone():
                ids = {r[0]: G for r in con.execute("SELECT id FROM snapshots WHERE char_key=?", (tgt,))}
                _move(con, tgt, ids, G, now)
                merged.append(tgt)
            _set_alias(con, tgt, "", "", G, now)
            con.execute("UPDATE char_aliases SET char_key=? WHERE char_key=?", (G, tgt))
    _rematch_polestar(con)
    return merged


def _rematch_polestar(con):
    if _table_exists(con, "polestar_state"):
        from . import polestar
        polestar.rematch(con)


def counts(con):
    """Per character: snapshots, events, sessions, completed quests (for reports; no personal text)."""
    out = []
    for r in con.execute("SELECT char_key, class, race, level FROM characters ORDER BY char_key"):
        ck = r["char_key"]
        n = lambda q: con.execute(q, (ck,)).fetchone()[0]
        lv = con.execute("SELECT MIN(CAST(json_extract(json,'$.level') AS INTEGER)), MAX(CAST(json_extract(json,'$.level') AS INTEGER))"
                         " FROM snapshots WHERE char_key=?", (ck,)).fetchone() if _json1(con) else (None, None)
        out.append({"char_key": ck, "class": r["class"], "race": r["race"], "level": r["level"],
                    "snapshot_levels": "%s-%s" % (lv[0], lv[1]) if lv and lv[0] is not None else None,
                    "snapshots": n("SELECT COUNT(*) FROM snapshots WHERE char_key=?"),
                    "sessions": n("SELECT COUNT(*) FROM sessions WHERE char_key=?"),
                    "events": n("SELECT COUNT(*) FROM events WHERE char_key=?"),
                    "quests_completed": n("SELECT COUNT(*) FROM quests_completed WHERE char_key=?")})
    return out


def _json1(con):
    try:
        con.execute("SELECT json_extract('{}', '$.a')")
        return True
    except sqlite3.OperationalError:
        return False


def backup(con, db_path, suffix="pre-0.12"):
    """Copy the database next to itself (once per suffix) before rewriting character keys."""
    if not db_path or db_path == ":memory:":
        return None
    dest = "%s.%s.bak" % (db_path, suffix)
    if os.path.exists(dest):
        return dest
    out = sqlite3.connect(dest + ".tmp")
    try:
        con.backup(out)
    finally:
        out.close()
    os.replace(dest + ".tmp", dest)
    return dest


def migrate(con, db_path=None, now=None, force=False):
    """Once per database (meta 'chars_v012'): back up the file, then split every merged older record.
    Returns a report dict, or None when it already ran."""
    ensure_schema(con)
    done = con.execute("SELECT value FROM meta WHERE key=?", (MIGRATION_FLAG,)).fetchone()
    if done and not force:
        return None
    now = int(now or time.time())
    legacy = [r[0] for r in con.execute("SELECT char_key FROM characters ORDER BY char_key") if not is_guid(r[0])]
    report = {"backup": None, "split": {}, "before": len(legacy)}
    if legacy:
        report["backup"] = backup(con, db_path)
    with con:
        for K in legacy:
            if con.execute("SELECT 1 FROM characters WHERE char_key=?", (K,)).fetchone():
                r = split(con, K, now)
                if r:
                    report["split"][K] = r
        _rematch_polestar(con)
        con.execute("INSERT OR REPLACE INTO meta (key, value) VALUES (?, ?)", (MIGRATION_FLAG, str(now)))
    report["after"] = con.execute("SELECT COUNT(*) FROM characters").fetchone()[0]
    return report
