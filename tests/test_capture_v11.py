"""0.11 WoWState parity on the companion side: the full character sheet, buffs/debuffs with time left, the pet, the
equipped bags and durability, as the agent reads them (`stats`, `buffs`, `pet`, `equipment`, `summary`, MCP).
Fixture tests/fixtures/sv_v11.lua comes from the Lua simulator (synthetic Forever-Test character)."""

import io
import json
import os
import shutil
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fsenv  # noqa: E402

ROOT = fsenv.ROOT
sys.path.insert(0, ROOT)
from foreverscribe import cli, mcp_server, queries as Q, store  # noqa: E402

FIX = fsenv.FIX
CK = "Forever-Test:Pixelpop"


class V11Capture(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="fs-v11-", dir=os.environ.get("TMPDIR"))
        self.db = os.path.join(self.d, "forever.db")
        self.con = store.connect(self.db)
        dest = os.path.join(self.d, "inbox", "sv", "ACCT1")
        os.makedirs(dest)
        self.svp = os.path.join(dest, "ForeverScribe.lua")
        shutil.copy(os.path.join(FIX, "sv_v11.lua"), self.svp)
        store.ingest_sv_file(self.con, self.svp)
        snap, _ = Q.latest_snapshot(self.con, CK)
        self.at = snap["aurasAt"]

    def tearDown(self):
        self.con.close()
        shutil.rmtree(self.d, ignore_errors=True)

    def test_stats_full_breakdown(self):
        r = Q.stats(self.con, CK)
        self.assertEqual(r["primary"]["int"], 78, "0.2 shape kept")
        self.assertEqual(r["primary_parts"]["int"], {"effective": 78, "base": 70, "buff": 8, "pos": 8, "neg": 0})
        self.assertEqual(r["melee"]["attack_power_parts"], {"base": 30, "pos": 6, "neg": -2})
        self.assertEqual(r["melee"]["detail"]["ohMax"], 14)
        self.assertEqual(r["ranged"]["weapon"]["speed"], 2.6)
        self.assertEqual(r["armor_parts"]["base"], 210)
        self.assertEqual(r["ratings"]["hitMelee"], {"rating": 12, "bonus": 0.8})
        self.assertEqual(r["speed"]["run"], 7)
        self.assertEqual(r["health_now"], 512)
        self.assertEqual(r["debuffs"], ["Rend"])
        self.assertEqual(len(r["buffs"]), 3)
        self.assertIn("Fluffy", r["pet"])
        text = Q.render_stats(r)
        for want in ("Melee: AP 34 (30 +6 -2), damage 20-31 @2.9s, off hand 9-14 @1.8s", "Ranged: AP 10",
                     "Armor 230 (base 210, bonus 20)", "Ratings: critSpell 14 (+0.64%), hitMelee 12 (+0.8%)", "dodge 3.2%",
                     "run speed 7 yd/s (100%)", "Primary: str 22", "int 78 (base 70, +8/0)", "Pet: Fluffy, level 22 Cat"):
            self.assertIn(want, text)
        self.assertLess(len(text.splitlines()), 20, "token-efficient")

    def test_buffs_with_time_left(self):
        r = Q.buffs(self.con, CK, now=self.at + 60)
        names = [a["name"] for a in r["buffs"]]
        self.assertEqual(names, ["Arcane Intellect", "Power Word: Fortitude", "Ghost Wolf"])
        self.assertIsNone(r["buffs"][2]["left"], "no timer: no time left shown")
        ai = r["buffs"][0]
        self.assertTrue(ai["left"].endswith("m left"), ai)
        self.assertTrue(ai["yours"])
        rend = r["debuffs"][0]
        self.assertEqual((rend["name"], rend["stacks"]), ("Rend", 3))
        self.assertEqual(rend["left"], "expired; 30s left at capture", "30 s left at capture, a minute ago")
        self.assertEqual(Q.aura_text(rend), "Rend x3 (expired; 30s left at capture)")
        soon = Q.buffs(self.con, CK, now=self.at + 10)
        self.assertEqual(soon["debuffs"][0]["left"], "20s left")
        later = Q.buffs(self.con, CK, now=self.at + 4 * 3600)
        self.assertTrue(all(a["left"].startswith("expired") for a in later["buffs"] if a["left"]))

    def test_pet(self):
        p = Q.pet(self.con, CK)
        self.assertEqual((p["name"], p["family"], p["level"]), ("Fluffy", "Cat", 22))
        self.assertEqual(p["happiness"], "happy")
        self.assertEqual(p["xp"], "1200/5000")
        self.assertEqual(p["training_points"], {"total": 120, "used": 45})
        self.assertEqual(p["diet"], ["Meat", "Fish"])
        self.assertTrue(p["active"])

    def test_equipment_has_durability_and_bags(self):
        e = Q.equipment(self.con, CK)
        self.assertEqual(e["durability"]["lowest_pct"], 86)
        self.assertEqual([b["name"] for b in e["bags"]], ["Small Silk Pack", "Small Silk Pack", "Small Blue Pouch"])
        self.assertEqual(e["bags"][0]["bag"], 1)

    def run_cli(self, *argv):
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = cli.main(["--db", self.db, "--no-ingest"] + list(argv))
        return rc, buf.getvalue()

    def test_cli_commands(self):
        rc, out = self.run_cli("buffs")
        self.assertEqual(rc, 0, out)
        self.assertIn("Buffs (3): Arcane Intellect", out)
        self.assertIn("Debuffs (1): Rend x3", out)
        rc, out = self.run_cli("pet")
        self.assertEqual(rc, 0, out)
        self.assertIn("Fluffy: level 22 Cat", out)
        self.assertIn("eats: Meat, Fish", out)
        rc, out = self.run_cli("stats")
        self.assertIn("Defense 115", out)
        rc, out = self.run_cli("equipment")
        self.assertIn("durability: lowest 86%", out)
        self.assertIn("bags: Small Silk Pack (6 slots)", out)
        rc, out = self.run_cli("--json", "buffs")
        self.assertEqual(json.loads(out)["debuffs"][0]["stacks"], 3)

    def test_summary_has_a_short_buff_line_only_when_there_are_auras(self):
        s = Q.summary(self.con, CK, now=self.at + 10, mark=False)
        line = next(l for l in s.splitlines() if l.startswith("Buffs:"))
        self.assertIn("Arcane Intellect (24m left)", line); self.assertIn("Ghost Wolf", line)
        self.assertIn("Debuffs: Rend x3 (20s left)", line)
        self.assertLess(len(line), 200)
        # hours later the timed auras are over: only the untimed one is left
        late = Q.summary(self.con, CK, now=self.at + 4 * 3600, mark=False)
        self.assertIn("Buffs: Ghost Wolf", late); self.assertNotIn("Debuffs:", late)
        # a character without auras: no line at all
        snap, _ = Q.latest_snapshot(self.con, CK)
        snap["buffs"], snap["debuffs"] = [], []
        with self.con:
            self.con.execute("UPDATE snapshots SET json=? WHERE char_key=?", (json.dumps(snap), CK))
        self.assertNotIn("Buffs:", Q.summary(self.con, CK, mark=False))
        self.assertNotIn("Debuffs:", Q.summary(self.con, CK, mark=False))

    def test_older_snapshot_without_the_new_sections(self):
        con = store.connect(os.path.join(self.d, "old.db"))
        store.ingest_sv_file(con, os.path.join(FIX, "sv_v2.lua"))
        self.assertEqual(Q.pet(con, CK)["available"], False)
        self.assertNotIn("Pet:", Q.render_stats(Q.stats(con, CK)))
        con.close()

    def test_mcp_tools(self):
        self.assertEqual(mcp_server.TOOLS["buffs"][2]({}), ["buffs"])
        self.assertEqual(mcp_server.TOOLS["pet"][2]({}), ["pet"])
        self.assertIn("block value", mcp_server.TOOLS["stats"][0])


if __name__ == "__main__":
    unittest.main()
