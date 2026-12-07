# Development

## Layout and rules

- `addon/ForeverScribe/` — Lua 5.1, read-only. Every game call goes through `U.Call("Namespace.Func", ...)` (pcall'd,
  missing APIs return nil) and every stored value through `U.Clean`/`U.Sanitize` (secret values dropped). Collectors
  in `Collect.lua` return plain data or nil on an empty read; `Core.lua` wires events and never lets an empty read
  replace good data (`state.leaving` blocks scans during logout teardown).
- Never add: network, chat output beyond `Print`, chat capture beyond the auction format-string match, protected
  calls, input automation, `ReloadUI`, AH queries, buy/sell/post/mail actions. `tests/lua/test_addon.lua` greps the
  addon source for the obvious ones.
- The one exception to "never write towards the game" is deliberate and narrow: the companion/sync agent may rewrite
  only `Interface/AddOns/ForeverScribe_RouteNN/Route.lua` (data-only route slots, loaded only by the player's `/fs go`).
  The AH price file (`ForeverScribe_Prices`) was retired in 0.11; the installers delete that folder.
- Other addons: call only their public runtime globals, each call in raw `pcall` (errors and nil mean "no data"), and
  only when the addon is loaded. Never copy code from GPL addons (Goonberg Terminal, Polestar); read them for facts.
- `foreverscribe/` — Python 3.8+ standard library only (macOS ships 3.9). Config parsing falls back to a small TOML
  subset parser when `tomllib` (3.11+) is missing.

- Optional third-party data (forever-db) is fetched at runtime from a pinned release with sha256 checks
  (`foreverscribe/foreverdb.py`) and never committed: its tables are GPL-3.0 (`NOTICE.md`). Tests stub it
  (`tests/test_polestar.py` `FakeRelease`; `tests/fsenv.py` sets `FOREVERSCRIBE_FOREVERDB=off`).
- Polestar: only its documented API (`docs/WAYPOINTS.md` "Polestar"); no Polestar code is copied here (GPL).

## Tests

```sh
tools/get_lua.sh                               # once: builds Lua 5.1.5 into tools/lua (or have lua5.1 on PATH)
python3 -m unittest discover -s tests          # Python + the Lua addon suite (tests/test_config_mcp_v3.py runs it)
tools/lua/bin/lua tests/lua/test_addon.lua tests/fixtures   # Lua only; also regenerates the synthetic fixtures
```

Relay (0.9): the server's own tests and the live end-to-end test in `tests/test_relay.py` need its venv; the
PowerShell interop checks need `pwsh` on PATH (macOS: the portable `osx-arm64` tarball is enough). Without them those
tests skip and the Windows sync agent is only parse-checked.

```sh
python3 -m venv relay/.venv && relay/.venv/bin/pip install -r relay/requirements-dev.txt
relay/.venv/bin/python -m unittest discover -s relay -p 'test_*.py'
```

The envelope format is shared by `foreverscribe/relaycrypto.py`, the macOS sync agent (`relay_seal`/`relay_open`)
and the Windows one (`Relay-Seal`/`Relay-Open`): change all three together and regenerate
`tests/fixtures/relay_vector.json`.

Fixtures in `tests/fixtures/` are produced by the simulated client (`tests/lua/wow_stub*.lua`) on the synthetic realm
`Forever-Test`; never commit a real SavedVariables file.

API checks against Forever's UI source (clone once: `git clone --depth 1 -b forever https://github.com/Gethe/wow-ui-source research/wow-ui-source-forever`):

```sh
python3 tools/check_api.py          # every Call()/event used: doc / ui-source / UNVERIFIED
python3 tools/api_lookup.py Name    # signature from the generated docs
```

## Before every push

```sh
python3 tools/pii_check.py --history    # generic patterns + your own denylist (kept outside the repo)
```

Put personal strings (character names, account folder, usernames, IPs, keys) one per line in
`~/.config/foreverscribe/pii-denylist.txt` (or `$FOREVERSCRIBE_PII_DENYLIST`). The test suite runs the same check.

## Release kits

```sh
tools/build_dist.sh                  # dist/ForeverScribe-<ver>-macos.zip, -windows.zip, -addon-<ver>.zip, SHA256SUMS
```

Bump the version in three places together: `addon/ForeverScribe/ForeverScribe.toc`, `addon/ForeverScribe/Core.lua`
(`FS.VERSION`), `foreverscribe/__init__.py` (the build refuses a mismatch); also the route slot TOCs
(`addon/ForeverScribe_RouteNN/*.toc`, `## Version`) and the installers' manifest `version=`. A TOC file-list change
or a new addon folder needs a full game restart, not just `/reload`.

Craft profit in game (0.11): `addon/ForeverScribe/Craft.lua` prices from the Goonberg Terminal addon's global
(`Price` for materials, `ValuePrice` for the product, `CutRate`), see `docs/PRICES.md`. Vendor materials come from
`addon/ForeverScribe/VendorPrices.lua`, generated from `data/vendor-prices.json`: rebuild the JSON with
`tools/build_vendor_prices.py <ItemSparse.csv> <wowhead-pages-dir>` and then the Lua with
`python3 tools/build_vendor_prices.py --lua` (`tests/test_craft.py` fails when they disagree). The agent's
`craft --profit` lives in `foreverscribe/crafting.py`, its whole-market snapshot in `foreverscribe/ah.py`.

Characters (0.12): the addon keys `ForeverScribeDB.chars` by `UnitGUID("player")`; `foreverscribe/chars.py` splits
pre-0.12 records that merged same-named characters (`split`), hands them to their GUID character (`adopt`), remembers
both in `char_aliases`, and runs once over an existing database after backing it up to `<db>.pre-0.12.bak`
(`migrate`, from `store.connect`). Every reader resolves the character through `queries.resolve_char` (an explicit
`--char` must be unambiguous; the configured default picks the last played match). Fixtures:
`tests/fixtures/sv_v12_merged_1.lua`, `sv_v12_merged_2.lua` (a pre-0.12 merged record) and `sv_v12.lua` (GUID
records + a Goonberg export); tests in `tests/test_chars.py`.

Route slots: `addon/ForeverScribe_Route01-03` ship with an empty `Route.lua`; never commit a written route there.
The slot file format is defined once in `foreverscribe/routes.py` (`render_lua`) and checked line by line by both
sync agents (`ROUTE_LINE` / `$RouteLine`): change all three together. `tests/lua/route_e2e.lua` boots the simulated
client against a slot folder for the Python tests.
