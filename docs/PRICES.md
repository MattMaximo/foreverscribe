# Prices: craft profit in game (Goonberg Terminal) and AH prices for your agent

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

## For your agent: `ah` and `craft --profit`

Off by default (`[ah]` in `config.toml`: see `config.example.toml` for why). With it on:
- `foreverscribe ah <item> [...] [--json]` (MCP `ah_price`): min buyout, median, 7d/30d median, listed, other faction.
- `foreverscribe craft --profit [profession] [--limit N] [--all] [--json]` (MCP `craft_profit`) ranks the character's
  known recipes by profit right now, with the skill-up colour (orange/yellow/green raise the skill, gray doesn't) and
  why any recipe can't be priced. It uses a cached whole-market snapshot (`foreverscribe ah --market-scan`), refreshed
  when older than 30 minutes (one page first; the whole market only when wow.gg's AH scan changed). The AH cut comes
  from `[ah] cut`, else the median rate of your own AH sale invoices, else 5%.

These are the agent's numbers (wow.gg); the profession window's are Goonberg's, so the two can differ.

## For developers

- `addon/ForeverScribe/Craft.lua`: `K.Goonberg()` (loaded via `C_AddOns.IsAddOnLoaded("GoonbergTerminal")`, legacy
  `IsAddOnLoaded` fallback, and the global present), `K.BuyPrice` / `K.SellPrice` / `K.Cut` (raw `pcall` into
  Goonberg), `K.VendorPrice`, `K.FromSchematic`, `K.Evaluate`, `K.Rows`. No hooks on Blizzard frames (see
  `CAPTURE-MATRIX.md`).
- `addon/ForeverScribe/VendorPrices.lua` is generated: `python3 tools/build_vendor_prices.py --lua` (the test suite
  checks it matches `data/vendor-prices.json`).
- Tests: `tests/lua/test_addon.lua` (`v8 …` / `v11 …`: Goonberg loaded / not loaded / global missing, a material
  without a price, a raising `Price` / `ValuePrice`, refresh, vendor prices, craftdebug); the stand-in for Goonberg is
  `W.Goonberg()` in `tests/lua/wow_stub_craft.lua`. `tests/test_craft.py` covers `craft --profit` and the market
  snapshot.
