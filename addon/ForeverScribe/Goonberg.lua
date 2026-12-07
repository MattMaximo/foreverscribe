-- Goonberg Terminal's prices for your agent (0.12, opt-in, off by default).
--
-- With `/scribe goonberg on` (or Options > "Goonberg prices") and the Goonberg Terminal addon loaded, ForeverScribe
-- copies the prices Goonberg shows in game (its Goonberg Data pack for your market merged with your own AH scans)
-- into ForeverScribeDB.goonberg, so your agent's `foreverscribe ah <item>` answers with the same numbers.
--
-- Read-only and gentle: we only call Goonberg's runtime global (GPL-2 addon; none of its code is copied), every call in
-- a raw pcall (an error means "no price" / "no data", never our error). An export runs at most every 10 minutes,
-- never in combat (it pauses), and spreads its work over many frames (G.BATCH items per frame), so there is no
-- hitch. It writes into a new table and swaps it in only when complete: a /reload or logout mid-way keeps the last
-- full export. Nothing is sent anywhere: the game writes it to SavedVariables like everything else.
--
-- Saved: ForeverScribeDB.goonberg = { v = 1, markets = { [<Goonberg market key>] = { key, label, packAt, scanAt,
--   exportedAt, n, total, full, cut, by, chunks = { "itemID,price,usual,qty;...", ... } } } }   (copper)
--   price = GoonbergTerminal:Price(id) (market), usual = :ValuePrice(id) (usual price, capped at market),
--   qty = units listed in its latest data (GoonbergTerminal:Item(id).qty), when it has one.
-- Which items: every item Goonberg has a price for (its pack's items + your own scanned items) when it can list them;
-- a market bigger than G.MAX_ITEMS keeps the items that matter to this character (bags, bank, equipped, known
-- recipes' materials and products, your auctions, Goonberg's watch list) plus the most-listed rest. If Goonberg's
-- item lists can't be read (its internals changed), only the items that matter are exported.

local FS = ForeverScribe
local U = FS.Util
local Try, Call, Clean, Fn = U.Try, U.Call, U.Clean, U.Fn

local G = {}
FS.GoonbergExport = G
G.ADDON = "GoonbergTerminal"
G.INTERVAL = 600   -- seconds between exports, at most
G.FIRST = 60       -- the first one this long after login (Goonberg loads its data pack at login)
G.BATCH = 150      -- items priced per frame
G.CHUNK = 400      -- items per saved string
G.MAX_ITEMS = 12000 -- a whole Forever market is ~7,500 items (~230 KB saved)
G.PAUSE = 2        -- seconds between checks while in combat
G.last = { at = 0 }

local function now() return (Try(time)) or 0 end

local function db()
	local d = FS.db or ForeverScribeDB
	return type(d) == "table" and d or nil
end

local function settings()
	local d = db()
	if not d then return {} end
	if type(d.settings) ~= "table" then d.settings = {} end
	return d.settings
end

-- On only when the player turned it on (setting), or the installer's Defaults.lua did (--goonberg) and the player
-- never turned it off.
function G.Enabled()
	local s = settings().goonbergexport
	if s == "on" then return true end
	if s == "off" then return false end
	return type(ForeverScribe_Defaults) == "table" and ForeverScribe_Defaults.goonbergExport == true
end

function G.Set(on)
	settings().goonbergexport = on and "on" or "off"
	if on then G.Schedule(5) else G.Cancel("turned off") end
end

-- Goonberg's global when its addon is loaded, else nil.
function G.Terminal()
	if FS.Craft and FS.Craft.Goonberg then return FS.Craft.Goonberg() end
	local loaded = Clean((Call("C_AddOns.IsAddOnLoaded", G.ADDON))) or Clean((Call("IsAddOnLoaded", G.ADDON)))
	local T = rawget(_G, "GoonbergTerminal")
	if loaded and type(T) == "table" then return T end
	return nil
end

-- One call into Goonberg, raw pcall: nil on any error.
local function gcall(T, method, ...)
	local args = { ... }
	local n = select("#", ...)
	local ok, v = pcall(function()
		local f = T[method]
		if type(f) ~= "function" then return nil end
		return f(T, unpack(args, 1, n))
	end)
	if ok then return v end
	return nil
end

local function num(v)
	v = Clean(v)
	if type(v) == "number" and v == v and v >= 0 and v < 2 ^ 53 then return math.floor(v + 0.5) end
	return nil
end

---------------------------------------------------------------------------
-- What to price
---------------------------------------------------------------------------

local function addIDs(set, t, field)
	if type(t) ~= "table" then return end
	for k, v in pairs(t) do
		local id = (field and type(v) == "table" and v[field]) or (type(k) == "number" and k) or nil
		id = num(id)
		if id and id > 0 then set[id] = true end
	end
end

-- Items that matter to this character, from what ForeverScribe already recorded.
function G.Wanted(T, realm)
	local set = {}
	local d = db()
	local c = d and type(d.chars) == "table" and FS.charKey and d.chars[FS.charKey]
	if type(c) == "table" then
		local s = type(c.snapshot) == "table" and c.snapshot or {}
		addIDs(set, s.bags and s.bags.items, "itemID")
		addIDs(set, s.equipment, "itemID")
		addIDs(set, c.bank and c.bank.items, "itemID")
		if type(c.recipes) == "table" then
			for _, pr in pairs(c.recipes) do
				if type(pr) == "table" and type(pr.recipes) == "table" then
					for _, r in pairs(pr.recipes) do
						if type(r) == "table" then
							local o = num(r.output)
							if o and o > 0 then set[o] = true end
							addIDs(set, r.reagents, "itemID")
						end
					end
				end
			end
		end
		addIDs(set, c.auctions and c.auctions.list, "itemID")
	end
	-- Goonberg's own watch list (internal: { [itemID] = ... } in its market table)
	pcall(function() if type(realm) == "table" and type(realm.watch) == "table" then addIDs(set, realm.watch) end end)
	return set
end

-- Every item Goonberg has a price for: its data pack's items (GoonbergTerminal.Pack:Items) plus your own scanned
-- items (the market's .items). Both are Goonberg internals, read in pcall; nil when they can't be read.
function G.MarketIDs(T, realm)
	local ids, any, pack = {}, false, false
	pcall(function()
		local P = T.Pack
		if not (P and type(P.Items) == "function") then return end
		local items = P:Items(realm)
		pack = true -- (nil: no data pack loaded; then your own scans are everything Goonberg has)
		if type(items) == "table" then
			for id in pairs(items) do if type(id) == "number" then ids[id] = true; any = true end end
		end
	end)
	pcall(function()
		if type(realm) == "table" and type(realm.items) == "table" then
			for id in pairs(realm.items) do if type(id) == "number" then ids[id] = true; any = true end end
		end
	end)
	return any and ids or nil, pack
end

-- Market key/label and data times, all optional.
function G.MarketInfo(T)
	local info = {}
	local realm = gcall(T, "Realm")
	info.realm = type(realm) == "table" and realm or nil
	pcall(function() info.key = type(T.realmKey) == "string" and T.realmKey or nil end)
	if not info.key then
		pcall(function() local k = T.Markets and T.Markets.Keys and T.Markets.Keys(); if type(k) == "string" then info.key = k end end)
	end
	pcall(function() local m = T.Pack and T.Pack.market; if type(m) == "string" then info.label = m end end)
	pcall(function() info.packAt = num(T.Pack and T.Pack.Time and T.Pack:Time(info.realm)) end)
	pcall(function() info.scanAt = num(info.realm and info.realm.lastScan) end)
	if info.scanAt == 0 then info.scanAt = nil end
	info.cut = Clean(gcall(T, "CutRate"))
	if type(info.cut) ~= "number" then info.cut = nil end
	info.key = info.key or info.label or "Goonberg"
	info.label = info.label or info.key
	return info
end

---------------------------------------------------------------------------
-- The export (spread over frames)
---------------------------------------------------------------------------

local run -- the export in progress: { ids = {}, i, out = {}, ... }

local function after(delay, fn)
	local f = Fn("C_Timer.After")
	if f then Try(f, delay, fn) else fn() end
end

local function inCombat() return Clean((Call("InCombatLockdown"))) == true end

function G.Cancel(why)
	if run then run.cancelled = why or "cancelled" end
	run = nil
end

local function finish(r)
	local list = r.out
	local total = #list
	if total > G.MAX_ITEMS then
		table.sort(list, function(a, b)
			local wa, wb = r.wanted[a[1]] and 1 or 0, r.wanted[b[1]] and 1 or 0
			if wa ~= wb then return wa > wb end
			return (a[4] or 0) > (b[4] or 0)
		end)
		for k = #list, G.MAX_ITEMS + 1, -1 do list[k] = nil end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local chunks, buf = {}, {}
	for k, e in ipairs(list) do
		buf[#buf + 1] = e[1] .. "," .. e[2] .. "," .. (e[3] or "") .. "," .. (e[4] or "")
		if #buf >= G.CHUNK or k == #list then chunks[#chunks + 1] = table.concat(buf, ";"); buf = {} end
	end
	local d = db()
	if not d then return end
	if type(d.goonberg) ~= "table" then d.goonberg = { v = 1, markets = {} } end
	if type(d.goonberg.markets) ~= "table" then d.goonberg.markets = {} end
	local m = r.info
	d.goonberg.v = 1
	d.goonberg.markets[m.key] = {
		key = m.key, label = m.label, packAt = m.packAt, scanAt = m.scanAt, exportedAt = now(), cut = m.cut,
		n = #list, total = total, full = r.full and #list == total or false, by = FS.charKey, sig = r.sig, chunks = chunks,
	}
	G.last = { at = now(), n = #list, total = total, key = m.key, sig = r.sig, full = r.full and #list == total,
		reason = r.reason, frames = r.frames }
end

local function step()
	local r = run
	if not r or r.cancelled then return end
	if not G.Enabled() then G.Cancel("turned off"); return end
	if FS.state and FS.state.leaving then G.Cancel("logging out"); return end
	if inCombat() then after(G.PAUSE, step); return end
	local T = G.Terminal()
	if not T then G.Cancel("Goonberg Terminal not loaded"); return end
	r.frames = r.frames + 1
	local stop = math.min(r.i + G.BATCH - 1, #r.ids)
	for k = r.i, stop do
		local id = r.ids[k]
		local price = num(gcall(T, "Price", id))
		if price and price > 0 then
			local usual = num(gcall(T, "ValuePrice", id))
			local qty
			local it = gcall(T, "Item", id)
			if type(it) == "table" then pcall(function() qty = num(it.qty) end) end
			r.out[#r.out + 1] = { id, price, usual, qty }
		end
	end
	r.i = stop + 1
	if r.i > #r.ids then
		run = nil
		finish(r)
		return
	end
	after(0, step)
end

-- Start an export now unless one ran in the last 10 minutes (force: `/scribe goonberg now`). Returns a reason
-- string when it didn't start.
function G.Start(reason, force)
	if not G.Enabled() then return "off" end
	if run then return "running" end
	if FS.state and FS.state.leaving then return "logging out" end
	local T = G.Terminal()
	if not T then return "Goonberg Terminal isn't loaded" end
	if (G.last.at or 0) == 0 then -- after a /reload: the export saved last session counts
		local d = db()
		local ms = d and type(d.goonberg) == "table" and type(d.goonberg.markets) == "table" and d.goonberg.markets or {}
		for _, v in pairs(ms) do
			if type(v) == "table" and (v.exportedAt or 0) > (G.last.at or 0) then
				G.last = { at = v.exportedAt, n = v.n, total = v.total, key = v.key, sig = v.sig, full = v.full, saved = true }
			end
		end
	end
	if not force and now() - (G.last.at or 0) < G.INTERVAL then return "too soon" end
	local info = G.MarketInfo(T)
	local wanted = G.Wanted(T, info.realm)
	local market, packListed = G.MarketIDs(T, info.realm)
	local sig = tostring(info.key) .. ":" .. tostring(info.packAt) .. ":" .. tostring(info.scanAt)
	-- unchanged prices, full export within the hour: nothing to do
	if not force and G.last.full and G.last.sig == sig and now() - (G.last.at or 0) < 3600 then return "unchanged" end
	local set = {}
	for id in pairs(wanted) do set[id] = true end
	if market then for id in pairs(market) do set[id] = true end end
	local ids = {}
	for id in pairs(set) do ids[#ids + 1] = id end
	table.sort(ids)
	run = { ids = ids, i = 1, out = {}, info = info, wanted = wanted, full = packListed, sig = sig,
		reason = reason, frames = 0, started = now() }
	if #ids == 0 then run = nil; return "no items" end
	after(0, step)
	return nil
end

-- Try now, and again every G.INTERVAL seconds while the game runs.
function G.Schedule(delay)
	FS.Schedule("goonberg", delay or G.FIRST, function()
		if G.Enabled() then
			if inCombat() then G.Schedule(5) return end
			G.Start("timer")
		end
		G.Schedule(G.INTERVAL)
	end)
end

function G.Status()
	if not G.Enabled() then return "Goonberg prices for your agent: off (/scribe goonberg on)" end
	if not G.Terminal() then return "Goonberg prices for your agent: on, but Goonberg Terminal isn't loaded" end
	if run then return string.format("Goonberg prices: exporting (%d of %d items)", run.i - 1, #run.ids) end
	local l = G.last
	if not l.at or l.at == 0 then
		local d = db()
		local m = d and type(d.goonberg) == "table" and type(d.goonberg.markets) == "table" and d.goonberg.markets
		local any
		if m then for _, v in pairs(m) do if type(v) == "table" then any = v end end end
		if any then return string.format("Goonberg prices: %d items saved earlier (%s); next export within 10 min", any.n or 0, tostring(any.label)) end
		return "Goonberg prices: on; first export about a minute after login"
	end
	return string.format("Goonberg prices: %d items (%s%s), %d min ago; your agent gets them after /reload or logout",
		l.n or 0, tostring(l.key), l.full and ", whole market" or "", math.floor((now() - l.at) / 60))
end

function G.Command(arg)
	arg = (arg or ""):lower()
	if arg == "on" then
		G.Set(true)
		FS.Print("Goonberg prices for your agent: on" .. (G.Terminal() and "" or " (needs the Goonberg Terminal addon)"))
	elseif arg == "off" then
		G.Set(false)
		FS.Print("Goonberg prices for your agent: off")
	elseif arg == "now" then
		local why = G.Start("command", true)
		FS.Print(why and ("Goonberg export not started: " .. why) or "Goonberg export started (a few seconds)")
	else
		FS.Print(G.Status())
	end
end

---------------------------------------------------------------------------
-- Events: our own frame (no Blizzard frame is touched)
---------------------------------------------------------------------------

local H = {}
function H.PLAYER_LOGIN() G.Schedule(G.FIRST) end
function H.AUCTION_HOUSE_CLOSED() -- your scan may have changed Goonberg's prices: export at the next allowed time
	if G.Enabled() then FS.Schedule("goonberg_ah", 5, function() G.Start("auction house") end) end
end
function H.PLAYER_LEAVING_WORLD() G.Cancel("leaving world") end
G.handlers = H

if CreateFrame then
	local frame = CreateFrame("Frame", "ForeverScribeGoonbergFrame")
	frame:SetScript("OnEvent", function(_, ev, ...)
		local h = H[ev]
		if h then
			local ok, err = pcall(h, ...)
			if not ok then FS.errors = (FS.errors or 0) + 1; FS.lastError = "goonberg: " .. tostring(err) end
		end
	end)
	for ev in pairs(H) do pcall(frame.RegisterEvent, frame, ev) end
end

return G
