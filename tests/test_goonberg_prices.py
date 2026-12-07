"""0.12: Goonberg Terminal's in-game prices exported by the addon (opt-in) and answered by `foreverscribe ah`.
Fixture tests/fixtures/sv_v12.lua comes from the Lua simulator (stub Goonberg market: 2589 = 12c market / 10c usual,
50001-50005, 70001 on the watch list)."""

import io
import json
import os
import shutil
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fsenv  # noqa: E402

ROOT = fsenv.ROOT
sys.path.insert(0, ROOT)
from foreverscribe import ah, goonberg as GB, store  # noqa: E402

FIX = fsenv.FIX
MARKET = "US PvP - Alliance"
FIXTIME = 1763250200  # the simulator's clock: the export in the fixture is "now" then (real now would prune it: >30 days)


class GoonbergPrices(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="fs-gb-", dir=os.environ.get("TMPDIR"))
        self.db = os.path.join(self.d, "forever.db")
        inbox = os.path.join(self.d, "inbox", "sv", "ACCT1")
        os.makedirs(inbox)
        self.sv = os.path.join(inbox, "ForeverScribe.lua")
        shutil.copy(os.path.join(FIX, "sv_v12.lua"), self.sv)
        self.cfgp = os.path.join(self.d, "config.toml")
        self.write_cfg()
        self.env = {"FOREVERSCRIBE_CONFIG": self.cfgp, "FOREVERSCRIBE_DB": self.db, "FOREVERSCRIBE_DATA": self.d,
                    "FOREVERSCRIBE_SOURCES": os.path.join(self.d, "inbox")}
        self.old = {k: os.environ.get(k) for k in self.env}
        os.environ.update(self.env)
        self.calls = []
        ah.FETCH.clear()
        GB.SEARCH.clear()
        GB.SEARCH["search"] = lambda q: [{"type": 3, "id": 50003, "name": "Thorium Widget"}] if "widget" in q.lower() else []
        GB.SEARCH["tooltip"] = lambda iid: None
        self.wowgg_rows = []
        self._lookup = ah.lookup
        ah.lookup = self.fake_lookup

    def tearDown(self):
        ah.lookup = self._lookup
        GB.SEARCH.clear()
        for k, v in self.old.items():
            os.environ.pop(k, None) if v is None else os.environ.__setitem__(k, v)
        shutil.rmtree(self.d, ignore_errors=True)

    def write_cfg(self, wowgg=False, max_age=3):
        with open(self.cfgp, "w") as fh:
            fh.write('data_dir = "%s"\n[ah]\nenabled = %s\nwowgg_key = "%s"\nmarket = "forever.pvp.alliance.us"\n'
                     'goonberg_max_age_days = %s\n' % (self.d, "true" if wowgg else "false", "k" if wowgg else "", max_age))

    def fake_lookup(self, term, market=None, s=None):
        self.calls.append(term)
        if not (s or ah.settings())["enabled"]:
            raise ah.Disabled("AH prices are off.")
        return [r for r in self.wowgg_rows if r["name"].lower() == str(term).lower() or str(r["itemId"]) == str(term)], "2026-12-07T10:00:00Z"

    def run_ah(self, *argv):
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = ah.main(list(argv))
        return rc, buf.getvalue()

    def con(self):
        return store.connect(self.db)

    def age(self, days):
        """Make the stored export look `days` old."""
        con = self.con()
        t = int(time.time() - days * 86400)
        con.execute("UPDATE goonberg_markets SET pack_at=?, scan_at=?, exported_at=?", (t, t, t))
        con.commit()
        con.close()

    # -- ingest -----------------------------------------------------------------
    def test_ingest_export(self):
        con = self.con()
        r = store.ingest_sv_file(con, self.sv, now=FIXTIME)
        self.assertEqual(r["goonberg_markets"], 1)
        m = GB.markets(con)[0]
        self.assertEqual((m["market"], m["items"], m["full"], m["cut"]), (MARKET, 7, 1, 0.05))
        self.assertTrue(m["pack_at"] and m["scan_at"] and m["exported_at"])
        p = GB.prices(con, MARKET, [2589, 70001, 50005, 1])
        self.assertEqual(p[2589], {"price": 12, "usual": 10, "qty": 300})
        self.assertEqual(p[70001], {"price": 5000, "usual": 4000, "qty": None})
        self.assertEqual(p[50005]["price"], 1005)
        self.assertNotIn(1, p)
        # an older export arriving later never replaces a newer one; a newer one replaces all rows
        self.assertEqual(GB.ingest(con, {"markets": {MARKET: {"key": MARKET, "exportedAt": 1, "chunks": ["2589,99,,"]}}}, FIXTIME), 0)
        self.assertEqual(GB.prices(con, MARKET, [2589])[2589]["price"], 12)
        now = int(time.time())
        self.assertEqual(GB.ingest(con, {"markets": {MARKET: {"key": MARKET, "exportedAt": now, "packAt": now,
                                                              "chunks": ["2589,15,14,3;bad;7,x,1,1", "50001,1,,"]}}}, now), 1)
        self.assertEqual(GB.prices(con, MARKET, [2589, 50001, 50002, 7]), {2589: {"price": 15, "usual": 14, "qty": 3},
                                                                         50001: {"price": 1, "usual": None, "qty": None}})
        con.close()

    def test_old_exports_pruned_after_30_days(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(31)
        con = self.con()
        self.assertEqual(GB.prune(con), 1)
        self.assertEqual(GB.markets(con), [])
        self.assertEqual(con.execute("SELECT COUNT(*) FROM goonberg_prices").fetchone()[0], 0)
        con.close()

    def test_parse_chunks(self):
        self.assertEqual(GB.parse_chunks(["1,2,3,4;5,6,,", {1: "9,10,0,0"}]), {1: (2, 3, 4), 5: (6, None, None)})
        self.assertEqual(GB.parse_chunks({1: "9,10,0,0"}), {9: (10, None, 0)})

    # -- ah ---------------------------------------------------------------------
    def test_ah_prefers_fresh_goonberg(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(0.5)
        rc, out = self.run_ah("2589", "Thorium Widget")
        self.assertEqual(rc, 0, out)
        self.assertIn("Goonberg (in-game), %s, prices from" % MARKET, out)
        self.assertIn("Linen Cloth [2589]: market 12c | usual 10c | qty 300", out)
        self.assertIn("Thorium Widget [50003]: market 10s 3c | usual 9s 3c | qty 3", out, "name from Wowhead search")
        self.assertIn("Prices: Goonberg (in-game)", out)
        self.assertNotIn("STALE", out)
        self.assertEqual(self.calls, [], "wow.gg not asked")
        rc, out = self.run_ah("--json", "linen cloth")
        blk = json.loads(out)[0]
        self.assertEqual((blk["source"], blk["stale"]), ("goonberg", False))
        r = blk["rows"][0]
        self.assertEqual((r["itemId"], r["name"], r["price"], r["usual"], r["median"], r["minBuyout"]),
                         (2589, "Linen Cloth", 12, 10, 10, 12), "wow.gg-shaped fields too (craft reads them)")

    def test_stale_goonberg_falls_back_to_wowgg_when_enabled(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(5)
        self.write_cfg(wowgg=True)
        self.wowgg_rows = [{"itemId": 2589, "name": "Linen Cloth", "median": 40, "minBuyout": 35, "quantity": 9}]
        rc, out = self.run_ah("Linen Cloth")
        self.assertEqual(rc, 0, out)
        self.assertIn("wow.gg forever.pvp.alliance.us", out)
        self.assertIn("Goonberg's export is 5 days old", out)
        self.assertIn("Prices: AHledger via wow.gg", out)
        self.assertEqual(self.calls, ["Linen Cloth"])
        # --source goonberg still answers from it, marked stale
        rc, out = self.run_ah("--source", "goonberg", "Linen Cloth")
        self.assertIn("STALE: 5 days old", out)
        self.assertIn("market 12c", out)
        # a raised max age makes it fresh again
        self.write_cfg(wowgg=True, max_age=7)
        rc, out = self.run_ah("Linen Cloth")
        self.assertIn("Goonberg (in-game)", out)

    def test_stale_goonberg_without_wowgg_still_answers_marked_stale(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(10)
        rc, out = self.run_ah("2589")
        self.assertEqual(rc, 0)
        self.assertIn("STALE: 10 days old", out)

    def test_item_goonberg_lacks_goes_to_wowgg(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(0)
        self.write_cfg(wowgg=True)
        self.wowgg_rows = [{"itemId": 6948, "name": "Hearthstone", "median": 1, "minBuyout": 1, "quantity": 1}]
        rc, out = self.run_ah("Hearthstone")
        self.assertIn("no Goonberg price; wow.gg", out)
        self.assertIn("Hearthstone [6948]", out)

    def test_source_wowgg_and_no_goonberg(self):
        # no export yet: --source goonberg explains how to turn it on
        os.remove(self.sv)
        rc, out = self.run_ah("--source", "goonberg", "2589")
        self.assertEqual(rc, 6)
        self.assertIn("/scribe goonberg on", out)
        # auto without either source: wow.gg's "off" message plus the Goonberg hint
        rc, out = self.run_ah("2589")
        self.assertEqual(rc, 6)
        self.assertIn("AH prices are off", out)
        self.assertIn("/scribe goonberg on", out)
        rc, out = self.run_ah("--json", "--source", "wowgg", "2589")
        self.assertTrue(json.loads(out)["disabled"])
        rc, out = self.run_ah("--source", "nope", "x")
        self.assertEqual(rc, 2)

    def test_status_and_market_pick(self):
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        self.assertEqual(GB.pick_market(con, "forever.pvp.alliance.us")["market"], MARKET)
        self.assertIsNone(GB.pick_market(con, "forever.normal.horde.us"))
        self.assertEqual(GB.pick_market(con, "us pvp alliance")["market"], MARKET)
        st = GB.status(con, now=int(time.time()) + 10 * 86400)
        self.assertFalse(st["fresh"])
        con.close()

    def test_wowhead_craft_reads_goonberg_rows(self):
        """wowhead `craft` shells out to `ah --json` and reads name/median/minBuyout."""
        from foreverscribe import wowhead
        con = self.con()
        store.ingest_sv_file(con, self.sv, now=FIXTIME)
        con.close()
        self.age(0)
        out = wowhead.ah_prices(["Linen Cloth"])
        self.assertEqual(out, {"linen cloth": (10, 12)})


if __name__ == "__main__":
    unittest.main()
