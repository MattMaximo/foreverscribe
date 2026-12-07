"""0.12: one record per real character. Forever lets characters share a first name (a surname tells them apart) and
its realm name can read empty, so pre-0.12 addon versions kept every same-named character under one `:<name>` record.
Fixtures from the Lua simulator (synthetic, realm "", name Pixelpop):
  sv_v12_merged_1.lua  pre-0.12 save after a mage session          (one ":Pixelpop" record)
  sv_v12_merged_2.lua  pre-0.12 save after a rogue session, same record (mage + rogue merged)
  sv_v12.lua           0.12: the mage and the rogue under their GUIDs (+ the old record, untouched, + a Goonberg export)
"""

import io
import json
import os
import shutil
import sqlite3
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fsenv  # noqa: E402

ROOT = fsenv.ROOT
sys.path.insert(0, ROOT)
from foreverscribe import chars, cli, mcp_server, queries as Q, store  # noqa: E402

FIX = fsenv.FIX
MAGE, ROGUE = "Player-9999-0000A1B2", "Player-9999-0000C3D4"


def counts(con):
    return {c["char_key"]: c for c in chars.counts(con)}


def quests(con, ck):
    return sorted(r[0] for r in con.execute("SELECT quest_id FROM quests_completed WHERE char_key=?", (ck,)))


class Base(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="fs-v12-", dir=os.environ.get("TMPDIR"))
        self.db = os.path.join(self.d, "forever.db")
        self.inbox = os.path.join(self.d, "inbox", "sv", "ACCT1")
        os.makedirs(self.inbox)

    def tearDown(self):
        shutil.rmtree(self.d, ignore_errors=True)

    def ingest(self, con, name):
        p = os.path.join(self.inbox, "ForeverScribe.lua")
        shutil.copy(os.path.join(FIX, name), p)
        os.utime(p, None)
        return store.ingest_sv_file(con, p)

    def merged_db(self):
        """A database as 0.11 left it: one ':Pixelpop' character holding a mage and a rogue."""
        orig = chars.split
        chars.split = lambda *a, **k: None  # 0.11 had no split
        try:
            con = store.connect(self.db)
            con.execute("DELETE FROM meta WHERE key=?", (chars.MIGRATION_FLAG,))
            con.commit()
            for f in ("sv_v12_merged_1.lua", "sv_v12_merged_2.lua"):
                self.assertEqual(self.ingest(con, f)["status"], "ok")
        finally:
            chars.split = orig
        return con


class Migration(Base):
    def test_merged_record_splits_by_class_with_backup(self):
        con = self.merged_db()
        before = counts(con)
        self.assertEqual(list(before), [":Pixelpop"])
        self.assertEqual(before[":Pixelpop"]["snapshots"], 2)
        rep = chars.migrate(con, self.db)
        self.assertTrue(os.path.exists(self.db + ".pre-0.12.bak"), "backed up first")
        bak = sqlite3.connect(self.db + ".pre-0.12.bak")
        self.assertEqual(bak.execute("SELECT char_key FROM characters").fetchall(), [(":Pixelpop",)], "backup = before")
        bak.close()
        self.assertEqual(rep["split"][":Pixelpop"], {":Pixelpop#MAGE": 1, ":Pixelpop#ROGUE": 1})
        c = counts(con)
        self.assertEqual(sorted(c), [":Pixelpop#MAGE", ":Pixelpop#ROGUE"])
        self.assertEqual((c[":Pixelpop#MAGE"]["class"], c[":Pixelpop#MAGE"]["level"]), ("MAGE", 24))
        self.assertEqual((c[":Pixelpop#ROGUE"]["class"], c[":Pixelpop#ROGUE"]["level"]), ("ROGUE", 9))
        # every session, event and quest is in exactly one character, the one it came from
        self.assertEqual(c[":Pixelpop#MAGE"]["sessions"] + c[":Pixelpop#ROGUE"]["sessions"], before[":Pixelpop"]["sessions"])
        self.assertEqual(c[":Pixelpop#MAGE"]["events"] + c[":Pixelpop#ROGUE"]["events"], before[":Pixelpop"]["events"])
        self.assertEqual(quests(con, ":Pixelpop#MAGE"), [7, 33, 783])
        self.assertEqual(quests(con, ":Pixelpop#ROGUE"), [33, 9001])
        lvl = con.execute("SELECT type FROM events WHERE char_key=? AND type='LEVEL_UP'", (":Pixelpop#MAGE",)).fetchall()
        self.assertEqual(len(lvl), 1, "the mage's level-up stays with the mage")
        self.assertEqual(con.execute("SELECT COUNT(*) FROM events WHERE char_key=':Pixelpop'").fetchone()[0], 0)
        # current state per character: each one's own bags/gear
        self.assertTrue(con.execute("SELECT 1 FROM items WHERE char_key=':Pixelpop#ROGUE' AND location='bags'").fetchone())
        self.assertTrue(con.execute("SELECT 1 FROM items WHERE char_key=':Pixelpop#MAGE' AND location='bags'").fetchone())
        con.close()

    def test_migration_runs_once_and_is_idempotent(self):
        con = self.merged_db()
        self.assertIsNotNone(chars.migrate(con, self.db))
        snap = json.dumps(chars.counts(con))
        self.assertIsNone(chars.migrate(con, self.db), "flag set: does nothing")
        again = chars.migrate(con, self.db, force=True)
        self.assertEqual(again["split"], {}, "nothing left to split")
        self.assertEqual(json.dumps(chars.counts(con)), snap)
        con.close()
        con = store.connect(self.db)  # connect() runs the migration on upgrade; a second connect changes nothing
        self.assertEqual(json.dumps(chars.counts(con)), snap)
        con.close()

    def test_connect_migrates_an_old_database(self):
        con = self.merged_db()
        con.close()
        con = store.connect(self.db)
        self.assertEqual(sorted(counts(con)), [":Pixelpop#MAGE", ":Pixelpop#ROGUE"])
        con.close()

    def test_old_record_reingested_never_comes_back(self):
        con = self.merged_db()
        chars.migrate(con, self.db)
        snap = json.dumps(chars.counts(con))
        con.execute("DELETE FROM ingest_runs")
        self.ingest(con, "sv_v12_merged_2.lua")
        self.assertEqual(json.dumps(chars.counts(con)), snap)
        con.close()


class Adoption(Base):
    def test_guid_characters_take_over_their_old_parts(self):
        con = self.merged_db()
        chars.migrate(con, self.db)
        r = self.ingest(con, "sv_v12.lua")
        self.assertEqual(r["status"], "ok")
        c = counts(con)
        self.assertEqual(sorted(c), [MAGE, ROGUE], "old keys handed to the GUID characters")
        self.assertEqual((c[MAGE]["class"], c[MAGE]["level"]), ("MAGE", 25))
        self.assertEqual((c[ROGUE]["class"], c[ROGUE]["level"]), ("ROGUE", 10))
        self.assertEqual(quests(con, MAGE), [7, 33, 783])
        self.assertEqual(quests(con, ROGUE), [33, 9001])
        row = dict(con.execute("SELECT * FROM characters WHERE char_key=?", (ROGUE,)).fetchone())
        self.assertEqual((row["name"], row["surname"], row["guid"], row["realm"]), ("Pixelpop", "Quickstep", ROGUE, None))
        # again: nothing changes
        snap = json.dumps(chars.counts(con))
        con.execute("DELETE FROM ingest_runs")
        self.ingest(con, "sv_v12.lua")
        self.assertEqual(json.dumps(chars.counts(con)), snap)
        con.close()

    def test_fresh_install_reads_012_file_directly(self):
        con = store.connect(self.db)
        self.ingest(con, "sv_v12.lua")  # the old record in it is split and handed over on the fly
        c = counts(con)
        self.assertEqual(sorted(c), [MAGE, ROGUE])
        self.assertEqual(quests(con, ROGUE), [33, 9001])
        self.assertEqual(quests(con, MAGE), [7, 33, 783])
        con.close()


class Resolve(Base):
    def setUp(self):
        super().setUp()
        self.con = store.connect(self.db)
        self.ingest(self.con, "sv_v12.lua")
        os.environ["FOREVERSCRIBE_DB"] = self.db
        os.environ["FOREVERSCRIBE_SOURCES"] = os.path.join(self.d, "inbox")

    def tearDown(self):
        self.con.close()
        for k in ("FOREVERSCRIBE_DB", "FOREVERSCRIBE_SOURCES", "FOREVERSCRIBE_CHAR"):
            os.environ.pop(k, None)
        super().tearDown()

    def cli(self, *argv):
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = cli.main(list(argv))
        return rc, buf.getvalue()

    def test_char_values(self):
        R = lambda w, **k: Q.resolve_char(self.con, w, **k)
        self.assertEqual(R(None), ROGUE, "default: last played")
        for w, want in (("Pixelpop-rogue", ROGUE), ("pixelpop mage", MAGE), ("Pixelpop (Mage)", MAGE),
                        ("Pixelpop-Sparkwick", MAGE), ("Pixelpop Quickstep", ROGUE), (MAGE, MAGE), ("2", MAGE),
                        ("1", ROGUE), ("rogue", ROGUE), ("pixelpop gnome mage", MAGE), ("Pixelpop 10", ROGUE)):
            self.assertEqual(R(w), want, w)
        with self.assertRaises(Q.Ambiguous) as cm:
            R("Pixelpop")
        msg = cm.exception.args[0]
        self.assertIn("2 characters match", msg)
        self.assertIn("--char Pixelpop-rogue", msg)
        self.assertIn("--char Pixelpop-mage", msg)
        with self.assertRaises(KeyError):
            R("Nobody")
        self.assertEqual(R(None, default="Pixelpop"), ROGUE, "config default_character: last played of the matches")

    def test_cli_characters_and_char(self):
        rc, out = self.cli("characters")
        self.assertEqual(rc, 0)
        self.assertIn("1) Pixelpop Quickstep (Gnome Rogue 10)", out)
        self.assertIn("2) Pixelpop Sparkwick (Gnome Mage 25)", out)
        self.assertIn("--char Pixelpop-mage", out)
        self.assertIn("Names repeat", out)
        rc, out = self.cli("--json", "characters")
        data = json.loads(out)
        self.assertEqual([d["char_key"] for d in data], [ROGUE, MAGE])
        rc, out = self.cli("-c", "Pixelpop", "summary")
        self.assertEqual(rc, 4)
        self.assertIn("names can repeat", out)
        self.assertIn("\n  1) ", out, "a readable list, not a repr")
        rc, out = self.cli("-c", "Pixelpop-mage", "--json", "state")
        self.assertEqual(json.loads(out)["char_key"], MAGE)
        self.assertEqual(json.loads(out)["level"], 25)
        rc, out = self.cli("summary")
        self.assertTrue(out.startswith("Pixelpop Quickstep — level 10 Gnome Rogue"), out[:80])
        self.assertIn("1 other character(s) share this name", out)
        os.environ["FOREVERSCRIBE_CHAR"] = "Pixelpop"  # a configured default that is now ambiguous: last played
        rc, out = self.cli("--json", "state")
        self.assertEqual((rc, json.loads(out)["char_key"]), (0, ROGUE))

    def test_every_reader_uses_the_resolved_character(self):
        for argv in (["quest", "9001"], ["equipment"], ["inventory"], ["buffs"], ["stats"], ["professions"],
                     ["history", "all"], ["guide"]):
            rc, mage = self.cli("--json", "-c", "Pixelpop-mage", *argv)
            self.assertEqual(rc, 0, argv)
        rc, out = self.cli("--json", "-c", "Pixelpop-mage", "quest", "9001")
        self.assertEqual(json.loads(out)["matches"][0]["status"], "not completed and not in quest log",
                         "the rogue's quest isn't the mage's")
        rc, out = self.cli("--json", "-c", "Pixelpop-rogue", "quest", "9001")
        self.assertEqual(json.loads(out)["matches"][0]["status"], "completed")
        rc, out = self.cli("--json", "-c", "Pixelpop-mage", "equipment")
        rc2, out2 = self.cli("--json", "-c", "Pixelpop-rogue", "equipment")
        self.assertEqual((rc, rc2), (0, 0))

    def test_mcp_character_argument(self):
        r = mcp_server.call_tool("summary", {"character": "Pixelpop-mage"})
        self.assertFalse(r["isError"], r)
        self.assertIn("Sparkwick", r["content"][0]["text"])
        r = mcp_server.call_tool("summary", {"character": "Pixelpop"})
        self.assertTrue(r["isError"])
        self.assertIn("Pick one with --char", r["content"][0]["text"])
        self.assertIn("Names can repeat", mcp_server.CHAR["description"])


if __name__ == "__main__":
    unittest.main()
