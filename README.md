# ForeverScribe

Your World of Warcraft: Forever character, readable by your AI agent.

A small **read-only addon** records what your character is doing (level, gear, bags, quests, professions,
reputation, talents, mail, auctions, vendors you visit, where you actually met each NPC, and more) into the game's
normal SavedVariables file.
A **companion** (Python 3.8+, standard library only) turns that file into answers for any agent:
a CLI (`foreverscribe summary`) and an **MCP server** (`foreverscribe mcp`) for Claude Desktop, Claude Code,
Codex, Hermes, or anything else that speaks MCP. No account, and nothing leaves your machines unless you set up a
transport between your own computers. The optional hosted relay (0.9) only ever holds end-to-end encrypted files.

> **Install:** tell your AI agent `install https://github.com/MattMaximo/foreverscribe`.
> **Agents:** follow [`SETUP-FOR-AGENTS.md`](SETUP-FOR-AGENTS.md).

## How it fits together

```
 game computer                                   agent computer (can be the same one)
 ┌──────────────────────────────┐                ┌───────────────────────────────────────┐
 │ WoW: Forever                 │                │ foreverscribe (CLI + MCP server)      │
 │  └ ForeverScribe addon       │   transport    │  └ SQLite store in your data dir       │
 │     writes SavedVariables on │ ─────────────▶ │                                       │
 │     /reload, logout, exit    │ local | folder │ your agent: Claude / Codex / Hermes … │
 │  └ sync agent (optional)     │ | http | relay │                                       │
 └──────────────────────────────┘                └───────────────────────────────────────┘
```

Four ways to run it (all first-class, pick in `config.toml`):

| Mode | When | What you install |
|---|---|---|
| `local` | WoW and your agent on the **same computer** | the addon; the companion reads `WTF/Account/*/SavedVariables` directly |
| `folder` | different computers, **no networking**: iCloud Drive, Dropbox, OneDrive, Google Drive, Syncthing | addon + game-side sync agent that copies into the synced folder |
| `http` | different computers on any route you control: LAN, Tailscale/WireGuard, or your own tunnel (e.g. Cloudflare Tunnel) | addon + sync agent that pushes each save, signed with a per-install **pairing key** |
| `relay` | different computers on **different networks**, nothing to open: both connect out to a small hosted relay ([`docs/RELAY.md`](docs/RELAY.md), ~$5/month on DigitalOcean) | addon + sync agent that uploads each save **end-to-end encrypted**; `foreverscribe relay sync` on the agent side |

Details and trade-offs: [`docs/TRANSPORTS.md`](docs/TRANSPORTS.md).

## Quick start

Agent side (any OS with Python 3.8+):

```sh
git clone <this repo> foreverscribe && cd foreverscribe
bin/foreverscribe setup            # writes ~/.config/foreverscribe/config.toml (Windows: %APPDATA%\foreverscribe)
bin/foreverscribe doctor           # shows what it reads and whether anything is missing
```

Game side: unzip the kit for your OS from `dist/` (build with `tools/build_dist.sh`), then

```sh
./install.sh --addon-only                    # macOS, same computer
./install.sh --pair fs1.…                    # macOS, push to the agent computer (code from `foreverscribe pair`)
./install.sh --pair fs2.…                    # macOS, through a hosted relay (code from `foreverscribe relay pair`)
./install.sh --folder ~/Dropbox/ForeverScribe   # macOS, synced folder
```
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -AddonOnly        # Windows, same PC
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Pair fs1.…       # Windows, push
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Pair fs2.…       # Windows, through a relay
```

Restart WoW, enable **ForeverScribe** at character select, log in, `/reload`. Then:

```sh
bin/foreverscribe summary
```

Connect your agent with MCP: [`docs/AGENT-SETUP.md`](docs/AGENT-SETUP.md) has copy-paste config for Claude Desktop,
Claude Code, Codex, Hermes, and notes for ChatGPT / claude.ai.

## What your agent gets (information tiers)

- **HOT** — `summary`: who/level/gold/where, data freshness, gear one-liner, quest log, and *what is new since the
  last check* (auction sales, new mail, level-ups, rare drops). Under ~40 lines. Agents call it first.
- **WARM** — focused commands on demand: `equipment`, `inventory`, `professions --recipes`, `reputation`, `talents`,
  `quest <id|name>`, `mail`, `auctions`, `vendor [npc]`, `currencies`, `history <timeframe>`, `achievements`,
  `explored`, `collections`, `stats` (full character sheet), `buffs`, `pet`, `lockouts`, `dungeons`, `compare <item>`,
  plus Wowhead-backed `gear`, `rate`,
  `craft`, `wowhead …`, `way <npc|place>` (where it is + a paste-in-chat waypoint), `npcs [--disagree]` (NPCs you
  met and where Wowhead is wrong), `route …` (multi-stop routes for `/fs go`), and optional AH prices `ah <item>`.
- **COLD** — `cold addons | keybinds | actionbars | macros`: only when the user asks.

## Safety (read-only by design)

The addon never sends chat, whispers, mail, or network traffic, never buys/sells/posts/bids, never sends AH queries
(it only reads what Blizzard's own AH window already loaded), never calls protected functions, never automates input,
and never calls `ReloadUI`. The **only** chat event it listens to is `CHAT_MSG_SYSTEM`, and only lines matching the
client's own auction-outcome format strings (`ERR_AUCTION_SOLD_S` and friends, in your client's language) are kept
as *kind + item name*; every other line is dropped unread. Player names from mail, auctions or invoices are never
stored, and macro bodies are never read; NPC sightings skip players, pets and anything secret. The only thing the
companion ever puts into the game folder is the data-only route file (`route write`), which you load with `/fs go`. See [`docs/CAPTURE-MATRIX.md`](docs/CAPTURE-MATRIX.md) for every API used.

## What's new in 0.12

- **Characters with the same name stay apart.** Forever lets several characters share a first name and its realm name
  reads empty, so older versions merged them (one character's gear, both quest histories). Each character is now
  keyed by its unique game ID; your existing history is split per character automatically on upgrade (the database
  is backed up first). `foreverscribe characters` lists each one; pick with `--char Name-class`, `Name-Surname` or
  its number. A name that matches two characters asks which one instead of guessing.
- **Your agent sees Goonberg's prices.** Opt in with `/scribe goonberg on` (or Options → Agent AH prices): with
  Goonberg Terminal installed, ForeverScribe saves the prices Goonberg shows you in game, and `foreverscribe ah`
  answers from them first ("Goonberg (in-game)", with their date), falling back to wow.gg. Details:
  [`docs/PRICES.md`](docs/PRICES.md).
- Upgrading: re-run the installer, then **fully restart WoW** (new file + a per-character saved file).

## What's new in 0.11

- **Profession profit priced by Goonberg Terminal.** Cost to craft / Sells for / Profit in the profession window now
  use Goonberg Terminal's prices (only when it's installed). Vendor materials still use vendor prices.
- **No more ForeverScribe AH tooltip.** Goonberg Terminal already shows AH prices; our tooltip block, the
  `ForeverScribe_Prices` addon and the price-file sync are gone. Your agent keeps `foreverscribe ah` and
  `craft --profit`.
- **Fuller character capture** (parity with the WoWState addon): the whole character sheet (attack power, armor and
  defense parts, both weapons' damage and speed, ranged, ratings, regen, run speed), buffs *and* debuffs with stacks
  and time left, your hunter/warlock pet (level, xp, happiness, loyalty, training points, diet), equipped bags.
  New commands: `foreverscribe buffs`, `foreverscribe pet`; `stats` and `equipment` show more; `summary` gets a short
  buffs line when something is up.
- Upgrading: re-run the installer, then **fully restart WoW** (the addon's file list changed).

## Waypoints ("where is the Stormwind First Aid trainer?")

`foreverscribe way first aid trainer stormwind` (MCP `waypoint`) finds it (your own sightings, then shared ones, then
[forever-db](#data-sources), then Wowhead Forever) and prints one command
to paste in chat, matched to your addons: `/scribe way 52.8 44.8 Stormwind City Shaina Fuller` sets Forever's own map
pin and arrow (and hands it to Polestar's or TomTom's arrow if you use one). Without ForeverScribe 0.4 in game it
prints the TomTom, Polestar or plain-Forever `/run` equivalent. The only thing the addon does here is set the map pin
you asked for. Sources and the Stormwind/Mulgore map-redraw fix: [`docs/WAYPOINTS.md`](docs/WAYPOINTS.md).

## Polestar and forever-db (0.7)

- **Where things are, and how sure we are.** `way` now checks forever-db (Polestar's open database of spawn points)
  next to Wowhead Forever and your own sightings. When the best two sources are more than 25 yards apart the answer
  starts with **⚠ uncertain**: both spots, the distance, which one the command uses (your sighting > shared sightings
  > forever-db > Wowhead), and how to help: talk to the NPC once and `foreverscribe correction draft <npc>` writes a
  forever-db correction (its `corrections/npcs.json` format, with your in-game evidence) plus a Wowhead comment, as
  files under `<data_dir>/upstream/`. Nothing is ever sent; you review and submit them yourself.
- **Your Polestar guide.** With Polestar loaded, the addon reads (never changes) the guide it shows: guide, step N of
  M, the step's open goals with progress, and its arrow's target and next leg. The sync agent also ships Polestar's
  own SavedVariables (account `Polestar.lua` and each character's
  `WTF/Account/<acct>/<realm>/<character>/SavedVariables/Polestar.lua`). `foreverscribe guide` (MCP `guide`) and one
  line in `summary` give your agent "Polestar: Westfall step 11/70 — Sentinel Hill: Hand in …".
- **Routes on Polestar's arrow.** `/fs go` hands each stop to Polestar's arrow (`Polestar.Nav.API.Navigate`, which
  plans flights and boats) when Polestar is loaded, else Forever's own pin and arrow. Polestar's API takes one target,
  so stops go one at a time; if its guide takes the arrow back, ForeverScribe says so once and `/fs go` re-points it.

## Craft cost & profit in the profession window (priced by Goonberg Terminal)

With the [Goonberg Terminal](https://github.com/gusnino123/goonberg) addon installed, open a profession and select a recipe:
under the **Reagents:** list in the recipe pane, in the window's own fonts, you see **Cost to craft** (materials at
Goonberg's market price, or the vendor's price where a vendor sells them cheaper: threads, dyes, spices, vials),
**Sells for** (the crafted item's Goonberg value × how many one craft makes) and **Profit** after Goonberg's AH cut
(green or red). A number that can't be calculated is left out, never guessed. Without Goonberg nothing is shown. If
the window opens empty because the profession didn't load (you're dead or a ghost, in combat, or the cast was
interrupted), it says so in the middle of the window. `/scribe craftprices on|off`, `/scribe craftdebug`.
Your agent can rank recipes by profit itself: `foreverscribe craft --profit [profession]` (MCP tool `craft_profit`,
needs `[ah]`). Details: [`docs/PRICES.md`](docs/PRICES.md).

AH prices in item tooltips are Goonberg Terminal's job since 0.11: ForeverScribe no longer adds them (the
`ForeverScribe_Prices` addon is retired; the installers remove it).

## Real NPC locations and routes (0.5)

Wowhead Forever still has many NPCs at their Classic pins. When you talk to an NPC (or target a friendly one up
close) the addon notes its id and where you stood, so `way` answers "confirmed in game" and flags "Wowhead's pin is
~X yd off". `foreverscribe npcs --export-shared` makes a sanitized file (id, map, x, y, count, date) you can add to
[`data/npc-locations.json`](data/npc-locations.json) by pull request; everyone's lookups use it next.

Ask your agent for a route ("vendor, then the trainer, then the flight master") and press **`/fs go`** (bindable):
an arrow to each stop, the next one set as you arrive. The agent writes the route into small load-on-demand
"route slot" addons; one keypress loads it, three new routes per session (`/reload` frees them). Details, transports and limits:
[`docs/ROUTES-AND-NPCS.md`](docs/ROUTES-AND-NPCS.md).

## Optional extras

- **Save reminder**: WoW writes SavedVariables only on `/reload`, logout or exit. `/scribe remind 30` (or installer
  `--remind 30`) prints one chat line after 30 minutes without a save. Off by default.
- **Auction-house prices for your agent** (`ah`, `craft --profit`): Goonberg Terminal's in-game prices with
  `/scribe goonberg on` (0.12), and/or wow.gg (off by default; see `[ah]` in [`config.example.toml`](config.example.toml)
  for why). Nothing goes into the game.
- **Other addons' SavedVariables** (e.g. Forever Forge, Polestar): listed in `[sync] extra_saved_variables` (matched
  in the account folder and every character's folder), shipped alongside; Polestar's is parsed, others kept raw until
  a parser exists (`foreverscribe files`).
- **Options panel** (0.10): Esc → Options → AddOns → ForeverScribe, the ForeverScribe minimap button (drag to move,
  `/scribe minimap` hides it), or `/scribe`: craft profit, reload reminder, waypoint arrow, status.
- **Live strip** (macOS, advanced, opt-in): `install.sh --live` adds `ForeverScribe_Live`; `foreverscribe/live_capture.py`
  then reads events off the screen between saves. Not installed by default.

## Data sources

- **forever-db** by Polestar (https://github.com/fitzforge/polestar, `forever-db/`), release 2026.11.1: NPC and object
  spawn points. GPL-3.0 tables (with a CC BY 4.0 layer) — fetched at runtime and cached on your computer, never
  bundled in this repository. Credits and licences: [`NOTICE.md`](NOTICE.md).
- **Wowhead Forever** tooltips and map pins (cached 7 days); which crafting materials vendors sell.
- **Forever's client item table** (ItemSparse, via wago.tools): vendor list prices in
  [`data/vendor-prices.json`](data/vendor-prices.json).
- **Your own sightings** and the shared [`data/npc-locations.json`](data/npc-locations.json).

## Repository layout

```
addon/            ForeverScribe (+ ForeverScribe_Route01-03 route slots, optional ForeverScribe_Live) — the WoW addon
data/             npc-locations.json: shared NPC sightings (contributions by pull request); vendor-prices.json
foreverscribe/    Python package: store, queries, CLI, MCP server, receiver, auth, config, wowhead, waypoints, npcs, routes, ah, crafting, live capture
bin/              foreverscribe (POSIX) and foreverscribe.cmd (Windows) launchers
installers/       macos/ (install.sh, uninstall.sh, sync agent)  windows/ (install.ps1, sync agent)
relay/            the optional hosted relay (FastAPI; Dockerfile at the root, .do/app.yaml for DigitalOcean)
skills/           agent instructions: generic + Hermes skill source
docs/             transports, relay, agent setup, game-PC guide, capture matrix, development
tests/            Lua addon tests (simulated client) + Python tests
tools/            build_dist.sh, pii_check.py, API checkers, get_lua.sh
```

Development and tests: [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md). License: MIT ([`LICENSE`](LICENSE)); the
live-strip pixel codec is adapted from chelinho139/wow-ai (MIT, [`addon/ForeverScribe_Live/LICENSE-wow-ai.txt`](addon/ForeverScribe_Live/LICENSE-wow-ai.txt)).

Not affiliated with Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.
