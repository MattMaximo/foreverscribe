# Prices: craft profit in game (Goonberg Terminal) and AH prices for your agent

Two sources for your agent's `foreverscribe ah` (0.12):

| Source | What it is | Needs | When `ah` uses it |
|---|---|---|---|
| **Goonberg (in-game)** | exactly what the Goonberg Terminal addon shows you in game: its Goonberg Data pack (Blizzard's daily AH data for your market) merged with your own AH scans | Goonberg Terminal + the opt-in export below | first, while it is fresh (`[ah] goonberg_max_age_days`, default 3) |
| **wow.gg** | AHledger's scan via wow.gg | `[ah]` enabled with a key (`config.example.toml`) | when Goonberg's is missing or stale, or for an item Goonberg has no price for |

`foreverscribe ah --source goonberg|wowgg <item>` picks one. Each answer says its source and date.

Since 0.11 ForeverScribe puts no auction-house prices into the game itself. The **Goonberg Terminal** addon shows
AH prices in item tooltips (and much more), and ForeverScribe's profession-window profit uses Goonberg's prices.
The `ForeverScribe_Prices` addon, the `Auction House` tooltip block and `foreverscribe prices write` are gone; the
installers delete the old `ForeverScribe_Prices` folder. Your agent can still look prices up itself
(`foreverscribe ah`, `foreverscribe craft --profit`, below).

## Craft cost & profit in the profession window

With Goonberg Terminal installed and enabled, select a recipe in the profession window and three lines appear in the
recipe pane, under the **Reagents:** list (gold labels, white amounts with coin icons, as Blizzard draws that pane):

| Line | Meaning |
|---|---|
| **Cost to craft:** | every material at Goonberg's market price, or the vendor's price where a vendor sells it cheaper |
| **Sells for:** (makes N) | the crafted item's Goonberg value × how many one craft makes |
| **Profit:** | sells for − the AH cut − cost; green when positive, red when negative; "after 5% AH cut" in small grey |

Without Goonberg Terminal nothing is drawn (no message, no placeholder). `/scribe craftprices on|off`;
`/scribe craftdebug` prints whether Goonberg is loaded and which materials got a price.

Which Goonberg number each line uses (ForeverScribe only calls Goonberg's public global, `GoonbergTerminal`; none of
its GPL-2 code is copied):
- **Materials: `GoonbergTerminal:Price(itemID)`**, its market price (the cheapest listings right now). You buy
  materials today at today's listings; Goonberg's own crafting tab prices materials the same way (the cheaper of a
  vendor and the AH market).
- **Crafted item: `GoonbergTerminal:ValuePrice(itemID)`**, what one is worth when you own it: never above the market
  price and capped at its usual (recent median) price, so one silly listing on a thin market can't make a craft look
  profitable.
- **AH cut: `GoonbergTerminal:CutRate()`**, Goonberg's rate for the market it prices (5% faction AH, 15% neutral),
  else 5%.
- Every call is protected: an error or no answer means "no price" for that item, never a guess.

Rules:
- A line that can't be calculated is left out. A material with no Goonberg price that no vendor sells leaves out
  **Cost** and **Profit**; a crafted item that binds when picked up, or that Goonberg has no price for, leaves out
  **Sells for** and **Profit**. Nothing computable: nothing shown.
- Vendor prices: the price your characters saw at a vendor (merchant capture, unlimited stock, money only) wins;
  otherwise the shipped list (`addon/ForeverScribe/VendorPrices.lua`, generated from `data/vendor-prices.json`: the
  client's list price for materials 50+ vendors sell). Limited-stock sellers don't count.
- Only the basic materials count (not optional or finishing reagents). Recipe, product, count and materials come from
  the client's own recipe schematic (`C_TradeSkillUI.GetRecipeSchematic`).
- Prices are re-read every 5 seconds while a recipe stays selected (Goonberg's prices move when it scans).

When the reagent list leaves no room above **Track Recipe**, the lines sit in the pane's bottom-left corner instead
(without the grey note).

Empty window: when a profession tab is clicked but the profession spell doesn't cast (dead or a ghost, in combat,
interrupted), Forever's window still flips to the empty recipe page. After 1.5 s ForeverScribe writes in its middle
"You can't use professions while dead. Resurrect, then open it again." (or "This profession didn't open. Try again."),
and "You're alive again. Close this window and open your profession again." once you resurrect. It never reopens the
profession for you.

## Goonberg prices for your agent (0.12, opt-in)

Off by default. Turn it on in game with `/scribe goonberg on` (or Esc → Options → AddOns → ForeverScribe →
**Agent AH prices**), or install with `--goonberg` (macOS) / `-Goonberg` (Windows); `/scribe goonberg off` turns it off.
`/scribe goonberg` shows its state, `/scribe goonberg now` exports at once.

- What it saves: for every item Goonberg has a price for (its data pack's items plus your own scanned items), the
  market price (`GoonbergTerminal:Price`), the usual price (`:ValuePrice`) and, when Goonberg has it, how many are
  listed, in copper, plus the market name and the date of the data. A whole Forever market (~7,500 items) is about
  170 KB of SavedVariables. Over 12,000 items it keeps the items that matter to you first (bags, bank, equipped, your
  known recipes' materials and products, your auctions, Goonberg's watch list), then the most-listed.
- When: about a minute after login, then at most every 10 minutes (and shortly after you close the auction house),
  never in combat (it pauses), spread over many frames (150 items a frame) so there is no hitch. It is written into a
  new table and swapped in only when complete, so a /reload or logout mid-way keeps the last full export. Your agent
  gets it with your next /reload or logout, like everything else.
- Only Goonberg's global is called, each call in a raw `pcall`; nothing of its GPL-2 code is copied. Its item lists
  (`Pack:Items`, the market's `items`) are internal: if they ever can't be read, only the items that matter are
  exported. Without Goonberg Terminal nothing happens.
- Whose data: Goonberg Data is Blizzard's Game Data API auction data, which Goonberg ships for your own use and
  keeps for at most 30 days. ForeverScribe keeps only the newest export per market on your own computers, deletes
  exports older than 30 days, and never sends them anywhere else.
- Item names: Goonberg's data has item IDs only; `ah` maps names through what ForeverScribe already knows (your
  items, loot, vendors, the vendor price list, cached Wowhead tooltips) and Wowhead Forever's name search.

## For your agent: `ah` and `craft --profit`

`ah` with Goonberg (above): market, usual and listed per item. wow.gg is off by default (`[ah]` in `config.toml`:
see `config.example.toml` for why). With it on:
- `foreverscribe ah <item> [...] [--json]` (MCP `ah_price`): min buyout, median, 7d/30d median, listed, other faction.
- `foreverscribe craft --profit [profession] [--limit N] [--all] [--json]` (MCP `craft_profit`) ranks the character's
  known recipes by profit right now, with the skill-up colour (orange/yellow/green raise the skill, gray doesn't) and
  why any recipe can't be priced. It uses a cached whole-market snapshot (`foreverscribe ah --market-scan`), refreshed
  when older than 30 minutes (one page first; the whole market only when wow.gg's AH scan changed). The AH cut comes
  from `[ah] cut`, else the median rate of your own AH sale invoices, else 5%.

`craft --profit` still prices from wow.gg's whole-market snapshot; the profession window's numbers are Goonberg's, so
the two can differ.

## For developers

- `addon/ForeverScribe/Craft.lua`: `K.Goonberg()` (loaded via `C_AddOns.IsAddOnLoaded("GoonbergTerminal")`, legacy
  `IsAddOnLoaded` fallback, and the global present), `K.BuyPrice` / `K.SellPrice` / `K.Cut` (raw `pcall` into
  Goonberg), `K.VendorPrice`, `K.FromSchematic`, `K.Evaluate`, `K.Rows`. No hooks on Blizzard frames (see
  `CAPTURE-MATRIX.md`).
- `addon/ForeverScribe/VendorPrices.lua` is generated: `python3 tools/build_vendor_prices.py --lua` (the test suite
  checks it matches `data/vendor-prices.json`).
- `addon/ForeverScribe/Goonberg.lua` (0.12 export): `G.Enabled` (setting `goonbergexport`, else
  `ForeverScribe_Defaults.goonbergExport`), `G.Start` / `step` / `finish` (batched, combat-paused, atomic swap),
  `G.Wanted`, `G.MarketIDs`, `G.MarketInfo`. Companion: `foreverscribe/goonberg.py` (ingest, prune, market pick,
  name lookup), `foreverscribe/ah.py` (`--source`). Tests: `tests/lua/test_addon.lua` `v12 goonberg …` (off by default,
  loaded / not loaded, raising methods and unreadable internals, combat, interval, logout mid-export, cap and
  chunking, size), `tests/test_goonberg_prices.py`.
- Tests: `tests/lua/test_addon.lua` (`v8 …` / `v11 …`: Goonberg loaded / not loaded / global missing, a material
  without a price, a raising `Price` / `ValuePrice`, refresh, vendor prices, craftdebug); the stand-in for Goonberg is
  `W.Goonberg()` in `tests/lua/wow_stub_craft.lua`. `tests/test_craft.py` covers `craft --profit` and the market
  snapshot.
