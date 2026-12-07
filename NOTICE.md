# NOTICE

ForeverScribe is MIT-licensed (LICENSE). It uses, but does not contain, the data below.

## forever-db (Polestar)

NPC and object spawn points come from **forever-db**, the open World of Warcraft: Forever database built by Polestar's
`forge` (https://github.com/fitzforge/polestar/tree/next/forever-db), release 2026.11.1 (tag `data-v2026.11.1`), and
its `corrections/npcs.json` / `objects.json` at commit f93a8ee.

- The tables used (`npc`, `object`, `spawn`, `ui_map`) are licensed **GPL-3.0-only**; forever-db's own layer
  (steps, mechanics, notes, schemas, the corrections' notes and sources, its documentation) is **CC BY 4.0**. Credits
  for its sources (EG Link / Efficient Games, CMaNGOS, VMaNGOS, Factoruide, ForeverTDB, QuestieDB, pfQuest, the
  game client) are in forever-db's NOTICE.md.
- ForeverScribe never commits or redistributes those files. `foreverscribe/foreverdb.py` downloads them at runtime
  from that pinned release, checks each file's sha256 against the release's `datapackage.json`, and keeps a local
  index under your own data folder (`<data_dir>/forever-db/2026.11.1/`).
- Names and titles in the data are the game's own words, which stay Blizzard's.

## Wowhead Forever

Tooltips and map pins are read from Wowhead's public tooltip service for WoW: Forever (cached 7 days). Wowhead is a
trademark of its owner; ForeverScribe is not affiliated with it.

## Vendor prices

`data/vendor-prices.json` lists crafting materials that ordinary vendors sell and one unit's price. The prices are the
game client's own item data (Forever's `ItemSparse` table, as exported by wago.tools); which items vendors sell comes
from Wowhead Forever's item pages. Facts about the game, rebuilt with `tools/build_vendor_prices.py` (which also writes
the same list into the addon as `addon/ForeverScribe/VendorPrices.lua`).

## Goonberg Terminal

When the Goonberg Terminal addon (https://github.com/gusnino123/goonberg, GPL-2.0) is installed, the profession
window's craft profit calls its public runtime functions (`GoonbergTerminal:Price`, `:ValuePrice`, `:CutRate`) for
prices. ForeverScribe contains none of its code and does not ship it; it is read only to learn what those functions
return.

## WoWState

The 0.11 capture additions (full character sheet, debuffs, pet, equipped bags) were checked field by field against
the WoWState research addon (MIT). ForeverScribe's collectors are its own code; no WoWState code is included.

## World of Warcraft

World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc.
ForeverScribe is not made, endorsed or supported by Blizzard Entertainment. No game assets are included.
