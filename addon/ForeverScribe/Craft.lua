-- ForeverScribe craft cost & profit in the profession window (0.11). Read-only. Three lines written into the recipe
-- detail pane, under Blizzard's "Reagents:" list, in Blizzard's own fonts:
--   Cost to craft  materials at Goonberg Terminal's market price, or the vendor's price where a vendor sells them cheaper
--   Sells for      the crafted item's value in Goonberg Terminal x how many one craft makes
--   Profit         sells for - the AH cut - cost (green / red), "after 5% AH cut" in small grey beside it
-- Prices come only from the Goonberg Terminal addon (when it is loaded): its public runtime global, called through
-- pcall. Without Goonberg nothing is drawn (no message, no placeholder). A line that can't be calculated is left out,
-- never guessed (bind-on-pickup result, material with no price).
-- When the crafting page is shown but no profession loaded (the profession spell didn't cast: dead, ghost, combat,
-- interrupted) a short message sits in the middle of the empty window instead.
-- Never hooks Blizzard code, never writes to or calls anything on a Blizzard frame except getters (IsShown,
-- GetRecipeInfo, GetBottom, GetFrameStrata, GetFrameLevel): our own frames, parented to UIParent, are anchored to
-- the window and drawn just above it. It never crafts, buys or sells, never touches the Create buttons, never casts.
-- Recipe product, count and materials come from the client's own recipe schematic.
-- Frame and API names: Forever UI source, Blizzard_Professions (ProfessionsFrame.CraftingPage.SchematicForm and its
-- Reagents / OptionalReagents containers, ProfessionsRecipeSchematicFormMixin:GetRecipeInfo()),
-- C_TradeSkillUI.GetRecipeSchematic / GetChildProfessionInfo / GetBaseProfessionInfo (TradeSkillUIDocumentation.lua).
-- /scribe craftprices on|off|debug

local FS = ForeverScribe
local U = FS.Util
local Try, Call, Clean, Fn = U.Try, U.Call, U.Clean, U.Fn

local K = {}
FS.Craft = K

K.DEFAULT_CUT = 0.05
K.GOONBERG = "GoonbergTerminal"
local MAX_MATS = 12

local GOOD, BAD = "ff4fd36b", "ffff5e57"
K.COLORS = { GOOD = GOOD, BAD = BAD }
local function color(hex, s) return "|c" .. hex .. s .. "|r" end

---------------------------------------------------------------------------
-- Money text (Blizzard's coin icons when the client has them)
---------------------------------------------------------------------------

function K.Money(c)
	c = math.floor(tonumber(c) or 0)
	for _, name in ipairs({ "GetMoneyString", "GetCoinTextureString" }) do
		local f = Fn(name)
		if f then
			local s = Try(f, c, name == "GetMoneyString" or nil)
			if type(s) == "string" and s ~= "" then return s end
		end
	end
	local gold, silver, copper = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if gold > 0 then out[#out + 1] = gold .. "g" end
	if silver > 0 then out[#out + 1] = silver .. "s" end
	if copper > 0 or #out == 0 then out[#out + 1] = copper .. "c" end
	return table.concat(out, " ")
end

---------------------------------------------------------------------------
-- Prices: Goonberg Terminal (GPL-2, a separate addon). We only call its public global; none of its code is here.
---------------------------------------------------------------------------

-- Goonberg's global when the addon is loaded, else nil (then the profession window shows nothing of ours).
function K.Goonberg()
	local loaded
	if Fn("C_AddOns.IsAddOnLoaded") then
		local loadedOrLoading, done = Call("C_AddOns.IsAddOnLoaded", K.GOONBERG)
		loaded = Clean(done)
		if loaded == nil then loaded = Clean(loadedOrLoading) end
	else
		loaded = Clean((Call("IsAddOnLoaded", K.GOONBERG)))
	end
	local G = rawget(_G, "GoonbergTerminal")
	if loaded and type(G) == "table" then return G end
	return nil
end

-- One Goonberg price in copper, or nil. Raw pcall: an error inside another addon is "no price", not our error.
local function gprice(G, method, itemID)
	local ok, v = pcall(function() return G[method](G, itemID) end)
	if not ok then return nil end
	v = tonumber(Clean(v))
	if not v or v ~= v or v <= 0 or v >= 1e11 then return nil end
	return math.floor(v + 0.5)
end

-- Materials: GoonbergTerminal:Price(itemID), its market price (the cheapest listings right now). You buy materials
-- today, at today's listings, which is also the number Goonberg's own crafting tab buys them at (its reagent price is
-- the cheaper of a vendor and the AH market). ValuePrice would be wrong here: it caps the price at the item's usual
-- price, and nobody sells to you at the usual price after a jump.
function K.BuyPrice(itemID, G)
	G = G or K.Goonberg()
	if not G or type(itemID) ~= "number" then return nil end
	return gprice(G, "Price", itemID)
end

-- The crafted item: GoonbergTerminal:ValuePrice(itemID), what one is worth when you own it: never above the market
-- price, and capped at its usual price (recent median), so one silly listing on a thin market can't turn a craft into
-- "profit". Selling means matching listings, so the lower, steadier number is the honest one.
function K.SellPrice(itemID, G)
	G = G or K.Goonberg()
	if not G or type(itemID) ~= "number" then return nil end
	return gprice(G, "ValuePrice", itemID)
end

-- The AH's cut of a sale: Goonberg's own rate for the market it prices (5% faction AH, 15% neutral), else 5%.
function K.Cut(G)
	G = G or K.Goonberg()
	if G then
		local ok, r = pcall(function() return G:CutRate() end)
		r = ok and tonumber(Clean(r)) or nil
		if r and r >= 0 and r < 0.5 then return r end
	end
	return K.DEFAULT_CUT
end

-- Vendor prices: what your characters saw at a vendor (merchant capture: unlimited stock, money only; the cheapest
-- wins), else the shipped list price (VendorPrices.lua, game data). Same rule as the companion's `craft --profit`.
local seenIndex, seenSig = {}, nil
local function seenVendorPrices()
	local db = FS.db or ForeverScribeDB
	local chars = type(db) == "table" and type(db.chars) == "table" and db.chars or {}
	local sig = {}
	for k, c in pairs(chars) do
		local v = type(c) == "table" and c.vendors
		if type(v) == "table" then sig[#sig + 1] = tostring(k) .. ":" .. tostring(v.capturedAt) end
	end
	table.sort(sig)
	sig = table.concat(sig, "|")
	if sig == seenSig then return seenIndex end
	seenIndex, seenSig = {}, sig
	for _, c in pairs(chars) do
		local npcs = type(c) == "table" and type(c.vendors) == "table" and c.vendors.npcs
		for _, npc in pairs(type(npcs) == "table" and npcs or {}) do
			for _, it in ipairs(type(npc) == "table" and type(npc.items) == "table" and npc.items or {}) do
				local id, price = type(it) == "table" and tonumber(it.itemID), type(it) == "table" and tonumber(it.price)
				if id and price and price > 0 and it.limited == nil and it.cost == nil and it.currencyID == nil then
					local unit = math.ceil(price / math.max(1, tonumber(it.stack) or 1))
					if not seenIndex[id] or unit < seenIndex[id] then seenIndex[id] = unit end
				end
			end
		end
	end
	return seenIndex
end

function K.VendorPrice(itemID)
	if type(itemID) ~= "number" then return nil end
	local seen = seenVendorPrices()[itemID]
	if seen then return seen, "seen" end
	local list = type(FS.VendorPrices) == "table" and tonumber(FS.VendorPrices[itemID])
	if list and list > 0 then return list, "list" end
	return nil
end

-- The cheaper way to get one unit of a material: (copper, "vendor" | "AH"), or nil when neither has a price.
function K.Unit(itemID, G)
	local v, ah = K.VendorPrice(itemID), K.BuyPrice(itemID, G)
	if v and (not ah or v <= ah) then return v, "vendor" end
	if ah then return ah, "AH" end
	return nil
end

---------------------------------------------------------------------------
-- The recipe (client data)
---------------------------------------------------------------------------

-- {product, qty, mats = {{itemID, n}, ...}} from the client's recipe schematic, or nil.
function K.FromSchematic(recipeID)
	local s = Call("C_TradeSkillUI.GetRecipeSchematic", recipeID, false)
	if type(s) ~= "table" then return nil end
	local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
	local mats = {}
	local slots = type(s.reagentSlotSchematics) == "table" and s.reagentSlotSchematics or {}
	for i = 1, math.min(#slots, 20) do
		local slot = slots[i]
		if type(slot) == "table" then
			local ty, req = Clean(slot.reagentType), Clean(slot.required)
			local first = type(slot.reagents) == "table" and slot.reagents[1]
			local id, n = type(first) == "table" and Clean(first.itemID), Clean(slot.quantityRequired)
			-- only the materials every craft uses (not optional / finishing reagents)
			if id and (ty == nil or ty == basic) and req ~= false and #mats < MAX_MATS then
				mats[#mats + 1] = { id, math.max(1, tonumber(n) or 1) }
			end
		end
	end
	local prod = Clean(s.outputItemID)
	if #mats == 0 and not prod then return nil end
	return { product = tonumber(prod), qty = math.max(1, tonumber(Clean(s.quantityMin)) or 1), mats = mats }
end

function K.Recipe(recipeID)
	recipeID = tonumber(Clean(recipeID))
	if not recipeID then return nil end
	return K.FromSchematic(recipeID)
end

-- Numbers for one craft. ctx.bop = the crafted item binds when picked up (can't be listed).
-- Returns { cost, sells, fee, cut, profit, qty, missing = n, mats = {{itemID, n, unit, source}} } with nil for
-- anything that can't be calculated; nil when Goonberg Terminal isn't loaded.
function K.Evaluate(rec, ctx)
	ctx = ctx or {}
	local G = ctx.goonberg or K.Goonberg()
	if not G or not rec then return nil end
	local out = { mats = {}, missing = 0, qty = rec.qty or 1 }
	local sum = 0
	for _, m in ipairs(rec.mats or {}) do
		local unit, src = K.Unit(m[1], G)
		out.mats[#out.mats + 1] = { m[1], m[2], unit, src }
		if unit then sum = sum + unit * m[2] else out.missing = out.missing + 1 end
	end
	out.cost = (#out.mats > 0 and out.missing == 0) and sum or nil
	local each = rec.product and not ctx.bop and K.SellPrice(rec.product, G) or nil
	out.sells = each and each * out.qty or nil
	if out.sells then
		out.cut = K.Cut(G)
		out.fee = math.floor(out.sells * out.cut + 0.5)
		if out.cost then out.profit = out.sells - out.fee - out.cost end
	end
	return out
end

local function pctText(cut)
	local p = cut * 100
	return (p == math.floor(p) and tostring(math.floor(p)) or string.format("%.1f", p)) .. "%"
end

local function Signed(c)
	if c < 0 then return color(BAD, "-" .. K.Money(-c)) end
	if c > 0 then return color(GOOD, "+" .. K.Money(c)) end
	return K.Money(0)
end

-- The lines for the detail pane: { {label, value, note}, ... }, only the ones that can be calculated (maybe none);
-- nil without Goonberg Terminal. ctx.bop = the crafted item binds when picked up.
function K.Rows(rec, ctx)
	local e = rec and K.Evaluate(rec, ctx)
	if not e then return nil end
	local out = {}
	if e.cost then out[#out + 1] = { "Cost to craft:", K.Money(e.cost) } end
	if e.sells then
		out[#out + 1] = { e.qty > 1 and ("Sells for (makes " .. e.qty .. "):") or "Sells for:", K.Money(e.sells) }
	end
	if e.profit then out[#out + 1] = { "Profit:", Signed(e.profit), "after " .. pctText(e.cut) .. " AH cut" } end
	return out
end

---------------------------------------------------------------------------
-- Game side
---------------------------------------------------------------------------

function K.Enabled()
	local db = FS.db or ForeverScribeDB
	return not (db and db.settings and db.settings.craftprices == "off")
end

local function BindsOnPickup(id)
	if not id then return false end
	local bindType = select(14, Call("C_Item.GetItemInfo", id))
	return Clean(bindType) == 1 -- Enum.ItemBind.OnAcquire
end

-- Blizzard frames are only ever read: these getters, nothing else (tests/lua/test_addon.lua "do-not-touch").
local function get(f, m, ...)
	local fn = type(f) == "table" and f[m]
	if type(fn) ~= "function" then return nil end
	local ok, a = pcall(fn, f, ...)
	if not ok then return nil end
	return Clean(a)
end
local function shown(f) return get(f, "IsShown") and true or false end

local function Window()
	local pf = _G.ProfessionsFrame
	if type(pf) ~= "table" or not shown(pf) then return nil end
	local page = type(pf.CraftingPage) == "table" and pf.CraftingPage or nil
	local form = page and type(page.SchematicForm) == "table" and page.SchematicForm or nil
	return pf, page, form
end

local function Selected(form)
	if not form or not shown(form) or type(form.GetRecipeInfo) ~= "function" then return nil end
	local ok, info = pcall(form.GetRecipeInfo, form)
	if not ok or type(info) ~= "table" then return nil end
	return tonumber(Clean(info.recipeID))
end

-- Did a profession actually open? Blizzard's own test (ProfessionsMixin:Refresh): professionID ~= 0.
K.tradeOpen = false -- TRADE_SKILL_SHOW .. TRADE_SKILL_CLOSE
local function ProfessionLoaded()
	if K.tradeOpen then return true end
	for _, info in ipairs({ Call("C_TradeSkillUI.GetChildProfessionInfo") or false,
		Call("C_TradeSkillUI.GetBaseProfessionInfo") or false }) do
		local id = type(info) == "table" and tonumber(Clean(info.professionID))
		if id and id > 0 then return true end
	end
	return false
end

-- Our frames are never parented to Blizzard's. 0.8.2/0.8.3 used the window's own strata at its level+40, but the
-- recipe pane's art (and the window raising itself when clicked) sits higher, so the numbers were drawn but hidden
-- behind it. Draw one strata above the window instead (MEDIUM -> HIGH); the frames only exist while it is open.
local STRATA_UP = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
	FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "FULLSCREEN_DIALOG" }
local function Layer(f, pf)
	local strata = get(pf, "GetFrameStrata")
	strata = type(strata) == "string" and STRATA_UP[strata] or "HIGH"
	if f.strata ~= strata then f.strata = strata; Try(f.SetFrameStrata, f, strata) end
	if f.level ~= 50 then f.level = 50; Try(f.SetFrameLevel, f, 50) end
end

local function FontString(f, font)
	local fs = Try(f.CreateFontString, f, nil, "OVERLAY", font)
	return fs
end

---------------------------------------------------------------------------
-- The three lines in the detail pane
---------------------------------------------------------------------------

local ROW_H, GAP, LABEL_GAP, NOTE_GAP = 15, 14, 8, 6
local TRACK_ROW = 40 -- Track Recipe checkbox: BOTTOMRIGHT of the form, y 11, 26 high (Camelot OverrideArt)
local box, boxFailed -- ForeverScribeCraftNumbers

local function Box()
	if box then return box end
	if boxFailed or not CreateFrame then return nil end
	boxFailed = true
	local ok, f = pcall(CreateFrame, "Frame", "ForeverScribeCraftNumbers", UIParent)
	if not ok or not f then return nil end
	f.rows = {}
	for i = 1, 3 do
		local r = { label = FontString(f, "GameFontNormalSmall"), value = FontString(f, "GameFontHighlightSmall"),
			note = FontString(f, "GameFontDisableSmall") }
		if not (r.label and r.value and r.note) then return nil end
		f.rows[i] = r
	end
	Try(f.SetSize, f, 260, ROW_H * 3)
	Try(f.Hide, f)
	box, boxFailed = f, nil
	return f
end
function K.Box() return box end

local function setText(fs, s)
	if not fs then return end
	Try(fs.SetText, fs, s or "")
	if s and s ~= "" then Try(fs.Show, fs) else Try(fs.Hide, fs) end
end

local function Fill(f, rows)
	local labelW = 0
	for i = 1, 3 do
		local r, l = f.rows[i], rows[i]
		setText(r.label, l and l[1]); setText(r.value, l and l[2]); setText(r.note, l and l[3])
		r.hasNote = l and l[3] and true or false
		if l then labelW = math.max(labelW, tonumber(Try(r.label.GetStringWidth, r.label)) or 0) end
	end
	local x = math.floor(labelW + LABEL_GAP + 0.5)
	for i, r in ipairs(f.rows) do
		local y = -(i - 1) * ROW_H
		Try(r.label.ClearAllPoints, r.label); Try(r.label.SetPoint, r.label, "TOPLEFT", f, "TOPLEFT", 0, y)
		Try(r.value.ClearAllPoints, r.value); Try(r.value.SetPoint, r.value, "TOPLEFT", f, "TOPLEFT", x, y)
		Try(r.note.ClearAllPoints, r.note); Try(r.note.SetPoint, r.note, "LEFT", r.value, "RIGHT", NOTE_GAP, 0)
	end
	f.n = #rows
	Try(f.SetHeight, f, math.max(1, #rows) * ROW_H)
end

-- Under the last reagent container; when that leaves no room above the Track Recipe row, in the bottom-left corner
-- (left of Track Recipe) without the grey note; when that would cover reagents too, not at all.
local function Place(f, form)
	-- Optional reagents only count when the container actually has slots (Forever keeps an empty one shown).
	local opt = form.OptionalReagents
	local ot, ob = tonumber(get(opt, "GetTop")), tonumber(get(opt, "GetBottom"))
	local optUsed = shown(opt) and ot and ob and (ot - ob) > 4 or false
	local below = (optUsed and opt) or (shown(form.Reagents) and form.Reagents) or nil
	local h = (f.n or 3) * ROW_H
	local fb = tonumber(get(form, "GetBottom"))
	local ab = below and tonumber(get(below, "GetBottom"))
	local mode = "below"
	if not below then mode = "corner"
	elseif fb and ab and ab - GAP - h < fb + TRACK_ROW then mode = "corner" end
	f.mode, f.dbg = mode, { below = below and (below == opt and "optional" or "reagents") or "none", fb = fb, ab = ab, h = h }
	local key = mode .. ":" .. tostring(below)
	if f.placed ~= key then
		f.placed = key
		Try(f.ClearAllPoints, f)
		if mode == "below" then Try(f.SetPoint, f, "TOPLEFT", below, "BOTTOMLEFT", 0, -GAP)
		else Try(f.SetPoint, f, "BOTTOMLEFT", form, "BOTTOMLEFT", 28, 12) end
	end
	for _, r in ipairs(f.rows) do
		if r.note then
			if mode == "below" and r.hasNote then Try(r.note.Show, r.note) else Try(r.note.Hide, r.note) end
		end
	end
	return true
end

function K.HideNumbers()
	if box then box.rid = nil; Try(box.Hide, box) end
end

-- Draw (or refresh the place of) the numbers for recipeID in the window's form. Prices are re-read every few seconds
-- while the same recipe stays selected (Goonberg's prices move when it scans the auction house).
K.REFRESH = 5
local function clock() return tonumber((Try(GetTime))) or 0 end
function K.ShowNumbers(rid, pf, form)
	local f = Box()
	if not f then return end
	local t = clock()
	if f.rid ~= rid or t - (f.at or 0) >= K.REFRESH or t < (f.at or 0) then
		f.at = t
		local rec = K.Recipe(rid)
		local rows = rec and K.Rows(rec, { bop = BindsOnPickup(rec.product) })
		if not rows or #rows == 0 then f.rid = rid; f.empty = true; return Try(f.Hide, f) end
		f.rid, f.empty = rid, false
		Fill(f, rows)
	end
	if f.empty then return end
	Layer(f, pf)
	if Place(f, form) then Try(f.Show, f) else Try(f.Hide, f) end
end

---------------------------------------------------------------------------
-- The empty-window message
---------------------------------------------------------------------------

K.GRACE = 1.5 -- seconds the crafting page may sit empty while a profession spell is still casting
local note, noteFailed -- ForeverScribeCraftNotice
local function Notice()
	if note then return note end
	if noteFailed or not CreateFrame then return nil end
	noteFailed = true
	local ok, f = pcall(CreateFrame, "Frame", "ForeverScribeCraftNotice", UIParent)
	if not ok or not f then return nil end
	f.title = FontString(f, "GameFontNormalLarge")
	f.body = FontString(f, "GameFontHighlight")
	if f.title then Try(f.title.SetPoint, f.title, "BOTTOM", f, "CENTER", 0, 4) end
	if f.body then Try(f.body.SetPoint, f.body, "TOP", f, "CENTER", 0, -4) end
	Try(f.SetSize, f, 420, 60)
	Try(f.Hide, f)
	note, noteFailed = f, nil
	return f
end
function K.Notice() return note end

K.TEXT = {
	dead = { "You can't use professions while dead.", "Resurrect, then open it again." },
	alive = { "You're alive again.", "Close this window and open your profession again." },
	failed = { "This profession didn't open.", "Try again." },
}

function K.HideNotice()
	if note then note.kind = nil; Try(note.Hide, note) end
end

function K.ShowNotice(kind, pf, page)
	local f = Notice()
	if not f then return end
	if f.kind ~= kind then
		f.kind = kind
		local t = K.TEXT[kind] or K.TEXT.failed
		setText(f.title, t[1]); setText(f.body, t[2])
	end
	if f.anchor ~= page then
		f.anchor = page
		Try(f.ClearAllPoints, f); Try(f.SetPoint, f, "CENTER", page or pf, "CENTER", 0, 0)
	end
	Layer(f, pf)
	Try(f.Show, f)
end

---------------------------------------------------------------------------
-- Watcher: our own frame polls the window, read-only, only while it is open
---------------------------------------------------------------------------

-- No hooks into Blizzard_Professions at all, as a precaution: nothing of ours runs inside Blizzard's profession code,
-- so nothing of ours can change how it behaves.
K.hooked = false
local watcher, acc = nil, 0
K.emptyFor = 0 -- seconds the crafting page has been shown with no profession loaded
K.wasDead = false

function K.HideAll()
	K.HideNumbers(); K.HideNotice()
	K.emptyFor, K.wasDead = 0, false
end

function K.Update(dt)
	local pf, page, form = Window()
	if not pf or not K.Enabled() or (page and not shown(page)) then return K.HideAll() end
	-- Loaded first: the form keeps its last recipe after the window closes (Init only on a new recipe), so a recipe
	-- in the form doesn't mean this open worked.
	if not page or ProfessionLoaded() then
		K.HideNotice(); K.emptyFor, K.wasDead = 0, false
		local rid = Selected(form)
		if rid then return K.ShowNumbers(rid, pf, form) end
		return K.HideNumbers()
	end
	K.HideNumbers()
	K.emptyFor = K.emptyFor + (dt or 0)
	if K.emptyFor < K.GRACE then return end
	local dead = Clean((Call("UnitIsDeadOrGhost", "player"))) and true or false
	local kind = "failed"
	if dead then kind = "dead"; K.wasDead = true
	elseif K.wasDead then kind = "alive" end
	K.ShowNotice(kind, pf, page)
end

function K.Tick(elapsed)
	acc = acc + (elapsed or 0)
	if acc < 0.25 then return end
	local dt = acc
	acc = 0
	K.Update(dt)
end

function K.Hook()
	if K.hooked or not CreateFrame then return K.hooked end
	watcher = CreateFrame("Frame")
	watcher:SetScript("OnUpdate", function(_, e)
		local pf = _G.ProfessionsFrame
		if not (type(pf) == "table" and shown(pf)) then
			if (box and box.rid) or (note and note.kind) then pcall(K.HideAll) end
			acc = 0
			return
		end
		pcall(K.Tick, e)
	end)
	K.hooked = true
	return true
end

local function goonbergLoaded()
	local a, b = Call("C_AddOns.IsAddOnLoaded", K.GOONBERG)
	if a == nil and b == nil then a = Call("IsAddOnLoaded", K.GOONBERG) end
	return tostring(Clean(b) or Clean(a) or false), tostring(type(rawget(_G, "GoonbergTerminal")) == "table")
end

function K.Debug()
	local P = FS.Print or print
	local pf, page, form = Window()
	local loaded, global = goonbergLoaded()
	local G = K.Goonberg()
	P(("craftdebug: goonberg loaded=%s global=%s usable=%s cut=%s"):format(loaded, global, tostring(G ~= nil),
		pctText(K.Cut(G))))
	P(("craftdebug: window=%s page=%s form=%s formShown=%s loaded=%s tradeOpen=%s enabled=%s"):format(
		tostring(pf ~= nil), tostring(page and shown(page)), tostring(form ~= nil), tostring(form and shown(form)),
		tostring(ProfessionLoaded()), tostring(K.tradeOpen), tostring(K.Enabled())))
	local rid = form and Selected(form)
	local rec = rid and K.Recipe(rid)
	local e = rec and G and K.Evaluate(rec, { goonberg = G, bop = BindsOnPickup(rec.product) })
	local rows = rec and K.Rows(rec, { goonberg = G, bop = BindsOnPickup(rec.product) })
	P(("craftdebug: recipe=%s schematic=%s product=%s x%s rows=%s"):format(tostring(rid), tostring(rec ~= nil),
		tostring(rec and rec.product), tostring(rec and rec.qty), tostring(rows and #rows)))
	if e then
		local found, parts = 0, {}
		for _, m in ipairs(e.mats) do
			if m[3] then found = found + 1 end
			parts[#parts + 1] = ("%s x%s=%s"):format(tostring(m[1]), tostring(m[2]), m[3] and (m[3] .. "c " .. m[4]) or "no price")
		end
		P(("craftdebug: reagents priced %d/%d: %s"):format(found, #e.mats, table.concat(parts, ", ")))
		P(("craftdebug: product %s sells=%s cost=%s profit=%s"):format(tostring(rec.product), tostring(e.sells),
			tostring(e.cost), tostring(e.profit)))
	end
	local b = box
	if b then
		local d = b.dbg or {}
		P(("craftdebug: box shown=%s mode=%s anchor=%s formBottom=%s anchorBottom=%s h=%s top=%s left=%s"):format(
			tostring(shown(b)), tostring(b.mode), tostring(d.below), tostring(d.fb), tostring(d.ab), tostring(d.h),
			tostring(get(b, "GetTop")), tostring(get(b, "GetLeft"))))
		local r1 = b.rows and b.rows[1]
		P(("craftdebug: strata=%s level=%s window=%s/%s alpha=%s text1=%s"):format(tostring(get(b, "GetFrameStrata")),
			tostring(get(b, "GetFrameLevel")), tostring(get(pf, "GetFrameStrata")), tostring(get(pf, "GetFrameLevel")),
			tostring(get(b, "GetEffectiveAlpha")), tostring(r1 and get(r1.label, "GetText"))))
	else P("craftdebug: no numbers frame yet") end
	P("craftdebug: errors " .. tostring(FS.errors or 0) .. " last: " .. tostring(FS.lastError))
end

-- On/off without a chat line (the options panel); redraws an open profession window.
function K.Set(on)
	local db = FS.db or ForeverScribeDB
	if db and db.settings then db.settings.craftprices = on and "on" or "off" end
	K.Apply()
end

function K.Apply()
	if K.Enabled() then
		if box then box.rid, box.at = nil, nil end
		pcall(K.Update, 0)
	else pcall(K.HideAll) end
end

function K.Command(arg)
	local db = FS.db or ForeverScribeDB
	if tostring(arg or ""):lower() == "debug" then return K.Debug() end
	arg = tostring(arg or ""):lower()
	if db and db.settings and (arg == "on" or arg == "off") then db.settings.craftprices = arg end
	K.Apply()
	FS.Print("craft cost & profit in the profession window " .. (K.Enabled() and "on" or "off") .. ". /scribe craftprices on|off")
	if K.Enabled() and not K.Goonberg() then
		FS.Print("prices come from the Goonberg Terminal addon: install and enable it to see them.")
	end
end

if CreateFrame then
	local f = CreateFrame("Frame")
	f:RegisterEvent("ADDON_LOADED")
	f:RegisterEvent("PLAYER_LOGIN")
	f:RegisterEvent("TRADE_SKILL_SHOW")
	f:RegisterEvent("TRADE_SKILL_CLOSE")
	f:SetScript("OnEvent", function(_, ev, a1)
		if ev == "ADDON_LOADED" then
			if a1 == "Blizzard_Professions" then pcall(K.Hook) end
		elseif ev == "TRADE_SKILL_CLOSE" then
			K.tradeOpen = false
		else -- PLAYER_LOGIN, TRADE_SKILL_SHOW
			if ev == "TRADE_SKILL_SHOW" then K.tradeOpen = true end
			pcall(K.Hook)
		end
	end)
end
