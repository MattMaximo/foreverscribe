"""Craft cost & profit for the agent (`craft --profit`, 0.8; 0.11: the whole-market snapshot lives in ah.py and the
price file into the game is gone): recipe -> materials -> cost, sells for, profit, the vendor-cheaper choice, the AH
cut, the shipped vendor list (and its copy in the addon), the store migration, `craft --profit` and its MCP tool.
Everything offline on synthetic data."""

import io
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fsenv  # noqa: E402

ROOT = fsenv.ROOT
sys.path.insert(0, ROOT)
from foreverscribe import ah, crafting as K, mcp_server, store  # noqa: E402

LUA = fsenv.find_lua()
CK = "Forever-Test:Pixelpop"

# AH rows like the market snapshot: [median, min, listed, d7, d30, other, recipe-flag]
ITEMS = {
    "2996": [62, 55, 900, 60, 61, None, 0],          # Bolt of Linen Cloth
    "2320": [15, 12, 400, 15, 15, None, 0],          # Coarse Thread (vendor 10c is cheaper)
    "2321": [90, 85, 800, 95, 99, None, 0],          # Fine Thread (vendor 100c is dearer: AH wins)
    "2605": [212, 200, 30, 210, 220, None, 0],       # Green Dye
    "2997": [522, 500, 600, 530, 540, None, 0],      # Bolt of Woolen Cloth
    "4340": [342, 300, 12, 340, 350, None, 0],       # Gray Dye
    "4344": [100, 95, 10, 100, 100, None, 0],        # Brown Linen Shirt
    "6385": [7490, 7000, 3, 7400, 7300, None, 0],    # Stylish Green Shirt
    "6888": [50, 45, 40, 50, 52, None, 0],           # Herb Baked Egg
    "6889": [159, 150, 20, 160, 160, None, 0],       # Small Egg
}
VENDOR = {2320: 10, 2321: 100, 2678: 2, 2605: 100, 4340: 350}


def recipe(rid, name, out, reagents, qty=1, prof="Tailoring", diff=0):
    return (CK, prof, str(rid), rid, name, diff, 1, out, json.dumps([{"itemID": i, "qty": n} for i, n in reagents]),
            1794805668, qty)


RECIPES = [
    recipe(3915, "Brown Linen Shirt", 4344, [(2996, 1), (2320, 1)], diff=3),
    recipe(7892, "Stylish Green Shirt", 6385, [(2997, 4), (2605, 2), (4340, 1), (2321, 1)], diff=1),
    recipe(253886, "Novice Arcanist's Sash", 253885, [(2996, 8), (2321, 2)], diff=3),            # bind on pickup
    recipe(253952, "Silky Circlet", 253951, [(2996, 2), (99999, 1)], diff=0),                     # unpriced material
    recipe(6413, "Herb Baked Egg", 6888, [(6889, 1), (2678, 1)], prof="Cooking", diff=2),
    recipe(9999, "Spiced Batch", 6888, [(6889, 1)], qty=5, prof="Cooking", diff=0),               # makes 5
]


class Sandbox(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.mkdtemp(prefix="fs-v8-", dir=os.environ.get("TMPDIR"))
        self.db = os.path.join(self.t, "forever.db")
        self.con = store.connect(self.db)
        with self.con:
            self.con.executemany("INSERT INTO recipes (char_key, profession, recipe_key, recipe_id, name, difficulty,"
                                 " skill_ups, output_item, reagents_json, scanned_at, output_qty)"
                                 " VALUES (?,?,?,?,?,?,?,?,?,?,?)", RECIPES)
        self.saved_vendor = K.shipped_vendor_prices
        K.shipped_vendor_prices = lambda: dict(VENDOR)

    def tearDown(self):
        K.shipped_vendor_prices = self.saved_vendor
        self.con.close()
        shutil.rmtree(self.t, ignore_errors=True)


class Precompute(Sandbox):
    def test_vendor_price_wins_only_when_cheaper(self):
        self.assertEqual(K.unit_price(2320, ITEMS, VENDOR), (10, "vendor"), "vendor 10c < AH 15c")
        self.assertEqual(K.unit_price(2321, ITEMS, VENDOR), (90, "AH"), "AH 90c < vendor 100c")
        self.assertEqual(K.unit_price(2678, ITEMS, VENDOR), (2, "vendor"), "nobody lists it: vendor")
        self.assertEqual(K.unit_price(2996, ITEMS, VENDOR), (62, "AH"))
        self.assertIsNone(K.unit_price(99999, ITEMS, VENDOR), "no AH row, no vendor: no price")

    def test_profit_after_the_ah_cut(self):
        e = K.evaluate(6385, 1, [(2997, 4), (2605, 2), (4340, 1), (2321, 1)], ITEMS, VENDOR, 0.05)
        self.assertEqual(e["cost"], 4 * 522 + 2 * 100 + 342 + 90)   # dye from the vendor, gray dye + thread from the AH
        self.assertEqual(e["sells"], 7490)
        self.assertEqual(e["cut"], 375, "5% of 74s 90c, half up")
        self.assertEqual(e["profit"], 7490 - 375 - e["cost"])
        loss = K.evaluate(4344, 1, [(2996, 1), (2320, 1)], ITEMS, VENDOR, 0.30)
        self.assertEqual(loss["profit"], 100 - 30 - 72)
        self.assertLess(loss["profit"], 0)

    def test_missing_prices_leave_the_line_out(self):
        bop = K.evaluate(253885, 1, [(2996, 8), (2321, 2)], ITEMS, VENDOR)
        self.assertEqual(bop["cost"], 8 * 62 + 2 * 90)
        self.assertIsNone(bop["sells"]); self.assertIsNone(bop["profit"]); self.assertIsNone(bop["cut"])
        miss = K.evaluate(4344, 1, [(2996, 2), (99999, 1)], ITEMS, VENDOR)
        self.assertIsNone(miss["cost"]); self.assertIsNone(miss["profit"]); self.assertEqual(miss["missing"], [99999])
        self.assertEqual(miss["sells"], 100, "sells for still shown")

    def test_multi_output_recipe_sells_times_count(self):
        e = K.evaluate(6888, 5, [(6889, 1)], ITEMS, VENDOR)
        self.assertEqual(e["sells"], 250)
        self.assertEqual(e["profit"], 250 - 13 - 159)

    def test_ah_cut_default_invoices_config(self):
        self.assertEqual(K.ah_cut(None, self.con), (0.05, "default"))
        mail = {"mails": [{"invoice": {"type": "seller", "item": "Linen Cloak", "buyout": 2000, "fee": 120}},
                          {"invoice": {"type": "seller", "item": "Linen Bag", "buyout": 1000, "fee": 60}},
                          {"invoice": {"type": "buyer", "item": "Silk", "buyout": 500}}]}
        with self.con:
            self.con.execute("INSERT INTO sections (char_key, section, captured_at, sha256, json, ingested_at)"
                             " VALUES (?,?,?,?,?,?)", (CK, "mail", 1, "x", json.dumps(mail), 1))
        self.assertEqual(K.ah_cut(None, self.con), (0.06, "your AH invoices"))

        class Cfg:
            def section(self, name):
                return {"cut": "5.5"} if name == "ah" else {}
        self.assertEqual(K.ah_cut(Cfg(), self.con), (0.055, "config"))

    def test_captured_vendor_prices_beat_the_list(self):
        v = {"npcs": {"5": {"npcID": 5, "items": [
            {"itemID": 2320, "price": 9, "stack": 1},                       # rep discount
            {"itemID": 3371, "price": 20, "stack": 5},                      # 4c each
            {"itemID": 4291, "price": 400, "limited": 3},                   # limited stock: not a price to count on
            {"itemID": 2325, "price": 0, "cost": [{"currencyID": 1}]}]}}}   # currency cost
        with self.con:
            self.con.execute("INSERT INTO sections (char_key, section, captured_at, sha256, json, ingested_at)"
                             " VALUES (?,?,?,?,?,?)", (CK, "vendors", 1, "x", json.dumps(v), 1))
        got = K.vendor_prices(self.con)
        self.assertEqual(got[2320], 9); self.assertEqual(got[3371], 4); self.assertEqual(got[4291] if 4291 in got else None, None)
        self.assertNotIn(2325, got); self.assertEqual(got[2678], 2, "list prices still there")

    def test_shipped_vendor_list_is_game_data_and_sane(self):
        with open(K.VENDOR_FILE, encoding="utf-8") as f:
            d = json.load(f)
        self.assertGreater(len(d["items"]), 20)
        for k, v in d["items"].items():
            self.assertTrue(k.isdigit()); self.assertGreater(v[0], 0); self.assertIsInstance(v[1], str)
        self.assertEqual(d["items"]["3371"][0], 4, "Empty Vial: 20c for 5")
        self.assertEqual(d["items"]["2321"][0], 100, "Fine Thread 1s")


class VendorList(unittest.TestCase):
    def test_addon_vendor_table_matches_the_json(self):
        """addon/ForeverScribe/VendorPrices.lua (the profession window's vendor prices, 0.11) is generated from
        data/vendor-prices.json by tools/build_vendor_prices.py --lua: the two must agree."""
        import re
        with open(K.VENDOR_FILE, encoding="utf-8") as f:
            want = {int(k): int(v[0]) for k, v in json.load(f)["items"].items()}
        with open(os.path.join(ROOT, "addon", "ForeverScribe", "VendorPrices.lua"), encoding="utf-8") as f:
            lua = f.read()
        got = {int(a): int(b) for a, b in re.findall(r"^\t\[(\d+)\] = (\d+),", lua, re.M)}
        self.assertEqual(got, want, "run: python3 tools/build_vendor_prices.py --lua")
        self.assertIn("ForeverScribe.VendorPrices = {", lua)
        with open(os.path.join(ROOT, "addon", "ForeverScribe", "ForeverScribe.toc"), encoding="utf-8") as f:
            toc = f.read()
        self.assertLess(toc.index("VendorPrices.lua"), toc.index("Craft.lua"), "loaded before Craft.lua")


def fake_pages(rows, captured="2026-11-16T22:21:42.000Z", calls=None):
    def page(market, n):
        if calls is not None:
            calls.append(n)
        per = 2
        chunk = rows[(n - 1) * per:n * per]
        return {"capturedAt": captured, "label": "PvP Alliance US", "pages": max(1, -(-len(rows) // per)), "rows": chunk}
    return page


class MarketSnapshot(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.mkdtemp(prefix="fs-ah-", dir=os.environ.get("TMPDIR"))
        os.environ["FOREVERSCRIBE_PRICE_DIR"] = self.t
        self.saved = dict(ah.FETCH), ah.PAGE_PAUSE
        ah.PAGE_PAUSE = 0

    def tearDown(self):
        os.environ.pop("FOREVERSCRIBE_PRICE_DIR", None)
        ah.FETCH.clear(); ah.FETCH.update(self.saved[0]); ah.PAGE_PAUSE = self.saved[1]
        shutil.rmtree(self.t, ignore_errors=True)

    def cfg(self, enabled=True):
        class Cfg:
            data_dir = self.t

            def section(self, name):
                return {"enabled": enabled, "wowgg_key": "test-key", "market": "forever.pvp.alliance.us"} if name == "ah" else {}

            def path(self, *p):
                return os.path.join(self.data_dir, *p)
        return Cfg()

    def test_fetch_cache_and_rescan_only_when_the_scan_changed(self):
        rows = [{"itemId": 2996, "median": 62, "minBuyout": 55, "quantity": 900, "median7d": 60, "median30d": 61},
                {"itemId": 4344, "median": 100, "minBuyout": 95, "quantity": 10, "other": {"median": 120}},
                {"itemId": 10302, "median": 12500, "itemClass": "Recipe"}]
        calls = []
        ah.FETCH["page"] = fake_pages(rows, calls=calls)
        snap = ah.market_snapshot(self.cfg())
        self.assertEqual(snap["items"]["2996"], [62, 55, 900, 60, 61, None, 0])
        self.assertEqual(snap["items"]["4344"][5], 120)
        self.assertEqual(snap["items"]["10302"][6], 1)
        self.assertEqual(calls, [1, 2])
        ah.market_snapshot(self.cfg())
        self.assertEqual(calls, [1, 2], "younger than 30 min: from disk")
        ah.market_snapshot(self.cfg(), max_age=0)
        self.assertEqual(calls, [1, 2, 1], "scan unchanged: one page only")
        ah.FETCH["page"] = fake_pages(rows, captured="2026-11-17T00:00:00.000Z", calls=calls)
        self.assertEqual(ah.market_snapshot(self.cfg(), max_age=0)["capturedAt"], "2026-11-17T00:00:00.000Z")
        self.assertEqual(calls, [1, 2, 1, 1, 2], "new scan: whole market")

    def test_off_by_default(self):
        with self.assertRaises(ah.Disabled):
            ah.market_snapshot(self.cfg(enabled=False))
        self.assertIsNone(K.market_snapshot(self.cfg(enabled=False)))

    def test_offline_falls_back_to_the_last_snapshot(self):
        ah.FETCH["page"] = fake_pages([{"itemId": 2996, "median": 62}])
        ah.market_snapshot(self.cfg())
        path = ah.snapshot_path(self.cfg(), "forever.pvp.alliance.us")
        with open(path) as f:
            d = json.load(f)
        d["fetchedAt"] = 0  # stale: the next call asks wow.gg
        with open(path, "w") as f:
            json.dump(d, f)

        def down(market, n):
            raise OSError("network down")
        ah.FETCH["page"] = down
        snap = K.market_snapshot(self.cfg())
        self.assertIsNotNone(snap)
        self.assertIn("2996", snap["items"])


class Report(Sandbox):
    def test_profit_report_ranks_and_explains(self):
        saved = K.market_snapshot
        K.market_snapshot = lambda cfg: {"market": "forever.pvp.alliance.us", "capturedAt": "2026-11-16T22:21:42.000Z",
                                         "items": ITEMS}
        try:
            rep = K.profit_report(self.con, CK, None)
            tailoring = K.profit_report(self.con, CK, None, "tailoring")
        finally:
            K.market_snapshot = saved
        names = [x["recipe"] for x in rep["best"]]
        self.assertEqual(names[0], "Stylish Green Shirt")
        self.assertEqual([x["profit"] for x in rep["best"]], sorted((x["profit"] for x in rep["best"]), reverse=True))
        self.assertEqual(rep["best"][0]["skill_up"], "yellow")
        self.assertEqual({x["recipe"] for x in rep["not_priced"]}, {"Novice Arcanist's Sash", "Silky Circlet"})
        self.assertTrue(all(x["profit"] is None for x in rep["not_priced"]))
        self.assertEqual({x["profession"] for x in tailoring["best"] + tailoring["not_priced"]}, {"Tailoring"})
        text = K.render(rep)
        self.assertIn("Stylish Green Shirt (Tailoring)", text)
        self.assertIn("AH cut 5% (default)", text)

    def test_mcp_tool_listed_and_mapped(self):
        self.assertIn("craft_profit", mcp_server.TOOLS)
        argv = mcp_server.TOOLS["craft_profit"][2]({"profession": "Cooking", "limit": 5})
        self.assertEqual(argv, ["craft", "--profit", "Cooking", "--limit", "5"])

    def test_store_migration_adds_output_qty_and_rereads_saved_variables(self):
        old = os.path.join(self.t, "old.db")
        c = sqlite3.connect(old)
        c.executescript("CREATE TABLE recipes (char_key TEXT NOT NULL, profession TEXT NOT NULL, recipe_key TEXT NOT NULL,"
                        " recipe_id INTEGER, name TEXT, difficulty INTEGER, skill_ups INTEGER, output_item INTEGER,"
                        " reagents_json TEXT, scanned_at INTEGER, PRIMARY KEY (char_key, profession, recipe_key));"
                        "CREATE TABLE ingest_runs (id INTEGER PRIMARY KEY, started_at INTEGER, finished_at INTEGER,"
                        " source_path TEXT, kind TEXT, sha256 TEXT, size INTEGER, status TEXT, chars INTEGER,"
                        " events_new INTEGER, events_dup INTEGER, error TEXT);"
                        "INSERT INTO ingest_runs (kind, sha256, status) VALUES ('sv', 'abc', 'ok');")
        c.commit(); c.close()
        con = store.connect(old)
        cols = [r[1] for r in con.execute("PRAGMA table_info(recipes)")]
        self.assertIn("output_qty", cols)
        self.assertEqual(con.execute("SELECT status FROM ingest_runs").fetchone()[0], "ok-pre-0.8")
        con.close()
        con = store.connect(old)  # second open: no-op
        self.assertEqual(con.execute("SELECT status FROM ingest_runs").fetchone()[0], "ok-pre-0.8")
        con.close()

    def test_ingest_keeps_the_craft_quantity(self):
        sv = os.path.join(fsenv.FIX, "sv_v5.lua")
        con = store.connect(os.path.join(self.t, "ing.db"))
        store.ingest_sv_file(con, sv)
        rows = con.execute("SELECT output_qty FROM recipes WHERE recipe_id IS NOT NULL").fetchall()
        con.close()
        if rows:
            self.assertTrue(all(r[0] in (None, 1) or r[0] > 0 for r in rows))

    def test_cli_route(self):
        from foreverscribe import cli
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = cli.main(["craft", "--profit", "--help"])
        self.assertEqual(rc, 0)
        self.assertIn("Cost to craft", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
