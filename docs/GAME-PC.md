# ForeverScribe — game computer kit

This folder installs the ForeverScribe addon for World of Warcraft: Forever and, when your AI agent runs on a
different computer, a small sync agent that ships your SavedVariables to it after every `/reload`, logout or exit.
The addon is read-only: it records your character, it never plays, chats, trades or posts for you.

## macOS

Open Terminal in this folder, then one of:

```sh
./install.sh --addon-only                          # your agent runs on this Mac
./install.sh --pair fs1.xxxxxxxx                   # push to your agent's computer (code from `foreverscribe pair`)
./install.sh --pair fs2.xxxxxxxx                   # through a hosted relay (code from `foreverscribe relay pair`)
./install.sh --folder "$HOME/Dropbox/ForeverScribe"   # or any synced folder: iCloud Drive, OneDrive, Google Drive…
```

Options: `--wow-dir "/Applications/World of Warcraft/_forever_"` (if WoW lives elsewhere), `--remind 30`
(one chat line after 30 min without a save; `/scribe remind off` stops it), `--goonberg` / `-Goonberg` (0.12: save
Goonberg Terminal's prices for your agent; `/scribe goonberg off` in game), `--dry-run` (show, change nothing).
Undo everything: `./uninstall.sh`.

## Windows

Open PowerShell in this folder, then one of:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -AddonOnly
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Pair fs1.xxxxxxxx     # or the fs2.… code from `foreverscribe relay pair`
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Folder "$env:USERPROFILE\Dropbox\ForeverScribe"
```

Options: `-WowDir "D:\World of Warcraft\_forever_"`, `-Remind 30`, `-Live` (optional pixel strip, see below), `-DryRun`.
Undo: `.\install.ps1 -Uninstall`.
The sync agent runs as a per-user scheduled task ("ForeverScribe Sync", at logon); no administrator rights.

## After installing

1. Fully quit and restart WoW (needed once: new addon folders are only found at launch).
2. At character select → AddOns, make sure **ForeverScribe** (scroll icon) is enabled. Its dropdown holds
   **ForeverScribe · Agent waypoints 1–3 of 3**: data-only helpers your agent fills (routes for `/fs go`); leave them
   ticked.
3. Log in, type `/scribe status`, then `/reload`. Your agent sees it within a minute.

Options (0.10): **Esc → Options → AddOns → ForeverScribe**, the ForeverScribe minimap button (0.10.1; drag it around
the edge, `/scribe minimap` hides it), the minimap's addons menu, or just `/scribe`. Craft profit, reload reminder
(off/15/30/60 min), waypoint arrow (Auto/Game), minimap button, and one status line (version, last save). Every switch is the same setting as its slash command; NPC targeting notes and
the login /played request stay slash-only (`/scribe npcs target on|off`, `/scribe played on|off`).

In-game commands (`/scribe` or `/fs`): `help | status | last [n] | snapshot | errors | remind <min>|off | played on|off | craftprices on|off|debug | craftdebug | goonberg on|off|now | minimap [on|off] | way <x> <y> [zone] [title]` (map pin + arrow; `way clear`, `way addon auto|native`) | `npcs` (NPCs noted; `npcs target off`) | `live on|off` (only with the optional Live addon).

Routes from your agent: `/fs go` loads the route it wrote (arrow to each stop, next stop on arrival), `/fs next`,
`/fs back`, `/fs route` (list), `/fs route clear`. Bind `/fs go` and "next stop" under Esc > Options > Keybindings >
AddOns > ForeverScribe. `/fs go` picks up a new route 3 times per session; `/reload` resets that and keeps your place.

AH prices: install the **Goonberg Terminal** addon; it shows AH prices in tooltips, and ForeverScribe's profession
window profit (Cost to craft / Sells for / Profit) uses its prices. Without it the profession window shows no
numbers. ForeverScribe 0.11 no longer adds its own AH tooltip; the installer removes the old `ForeverScribe_Prices`.

## What it touches

- `Interface/AddOns/ForeverScribe` and `ForeverScribe_Route01`…`03` (an existing folder with that name is backed up
  first and restored on uninstall). It removes `ForeverScribe_Route04`…`10`, `ForeverScribe_Live` and (0.11)
  `ForeverScribe_Prices` that an older kit installed (only folders that are ours).
- `ForeverScribe_Live` (optional, macOS/Windows: `--live` / `-Live`): a tiny pixel strip of recent events in the screen
  corner that `live_capture.py` reads off the screen between saves. Not installed by default; the kit keeps it in
  `optional/`.
- macOS: `~/Library/Application Support/ForeverScribe/` and `~/Library/LaunchAgents/io.foreverscribe.sync.plist`.
- Windows: `%LOCALAPPDATA%\ForeverScribe\` and the "ForeverScribe Sync" scheduled task.
- With an fs2 (relay) code, files are encrypted on this computer before they leave it; the relay only holds
  ciphertext. The key is in `relay.key` in the folder above (readable only by you).
- It reads `WTF/Account/*/SavedVariables/ForeverScribe.lua` plus files listed in `--extra` (default
  `ForeverForge*.lua Polestar.lua`), both in the account folder and in each character's
  `WTF/Account/<acct>/<realm>/<character>/SavedVariables/` folder (Polestar keeps your guide progress there).
  `--extra ""` ships ForeverScribe's file only. The only things it writes inside the WoW folder are `ForeverScribe_RouteNN/Route.lua` when
  your agent sends a route (checked line by line: plain data, never code).
