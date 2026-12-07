-- ForeverScribe addon tests. Run: tools/lua/bin/lua tests/lua/test_addon.lua [fixtureDir]
-- Each test boots a fresh simulated client (tests/lua/wow_stub.lua).

local ROOT = (arg and arg[0] or ""):match("^(.*)tests/lua/[^/]+$") or "./"
dofile(ROOT .. "tests/lua/wow_stub.lua")
W.ROOT = ROOT
local FIXTURES = arg and arg[1]

local passed, failed = 0, {}
local function test(name, fn)
	dofile(ROOT .. "tests/lua/wow_stub.lua") -- fresh API tables (some tests delete APIs)
	W.Reset()
	W.ROOT = ROOT
	local ok, err = pcall(fn)
	if ok then passed = passed + 1; io.write(".") else failed[#failed + 1] = name .. ": " .. tostring(err); io.write("F") end
end
local function eq(a, b, msg) if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. " got " .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(msg or "expected truthy", 2) end end

local function C() return ForeverScribeDB.chars[ForeverScribe.charKey] end
local function events(kind)
	local out = {}
	for _, e in ipairs(C().events) do if not kind or e.type == kind then out[#out + 1] = e end end
	return out
end
local function bagUpdate() W.Fire("BAG_UPDATE_DELAYED"); W.Advance(1) end

test("boot creates character, baseline is silent", function()
	W.Boot()
	eq(ForeverScribe.charKey, "Forever-Test:Pixelpop")
	local s = C().snapshot
	eq(s.level, 23); eq(s.money, 123456); eq(s.location.zone, "Loch Modan"); eq(s.location.x, 35.12)
	eq(s.equipment.wrist.itemID, 6268); eq(s.equipment.wrist.name, "Pioneer Bracers"); eq(s.equipment.wrist.dur, 30)
	eq(s.bags.items[2589].count, 7)
	eq(#s.questsCompleted, 3); eq(s.questsCompleted[1], 7)
	eq(s.quests[1].title, "Filthy Paws"); eq(s.quests[1].zone, "Loch Modan")
	eq(s.skills[2].name, "First Aid"); eq(s.skills[2].group, "Secondary Skills")
	eq(s.spells[133].name, "Fireball"); eq(s.talents.trees[2].points, 5)
	eq(s.played.total, 360000); eq(s.hearth, "Thelsamar")
	eq(s.identity.class, "MAGE"); eq(s.identity.client.toc, 16001)
	local evs = events()
	eq(#evs, 1, "only SESSION_START"); eq(evs[1].type, "SESSION_START")
	truthy(evs[1].id:match("^%d+%-%x+%-%d+:1$"), "id format session:seq")
end)

test("1 level-up event", function()
	W.Boot()
	W.player.level = 24
	W.Fire("PLAYER_LEVEL_UP", 24, 0, 0)
	local e = events("LEVEL_UP")
	eq(#e, 1); eq(e[1].payload.level, 24); eq(e[1].payload.from, 23)
end)

test("2 loot quantity", function()
	W.Boot()
	W.loot = { { itemID = 2589, count = 5 } }
	W.Fire("LOOT_OPENED")
	W.bags[0][2].count = 12
	W.Fire("BAG_UPDATE_DELAYED")
	W.Fire("LOOT_CLOSED")
	W.Advance(1)
	local a = events("ITEM_ACQUIRED")
	eq(#a, 1); eq(a[1].payload.itemID, 2589); eq(a[1].payload.qty, 5); eq(a[1].payload.reason, "loot"); eq(a[1].payload.total, 12, "bank unknown until opened")
	eq(#events("LOOT"), 1)
	eq(events("LOOT_WINDOW")[1].payload.items[1].qty, 5)
end)

test("3 bag move is not an acquisition", function()
	W.Boot()
	W.bags[2][3] = W.bags[0][2]; W.bags[0][2] = nil
	bagUpdate()
	-- split a stack across bags too
	W.bags[2][3].count = 4; W.bags[0][5] = { itemID = 2589, count = 3 }
	bagUpdate()
	eq(#events("ITEM_ACQUIRED"), 0); eq(#events("ITEM_REMOVED"), 0)
end)

test("4 equip from bag: EQUIPMENT_CHANGED, no false acquire/remove", function()
	W.Boot()
	W.bags[1][1] = { itemID = 6268, count = 1 }
	W.equip[9] = 3647
	W.Fire("PLAYER_EQUIPMENT_CHANGED", 9, true)
	bagUpdate()
	local e = events("EQUIPMENT_CHANGED")
	eq(#e, 1); eq(e[1].payload.slot, "wrist"); eq(e[1].payload.new.name, "Bright Bracers"); eq(e[1].payload.new.ilvl, 26); eq(e[1].payload.old.itemID, 6268)
	eq(#events("ITEM_ACQUIRED"), 0); eq(#events("ITEM_REMOVED"), 0)
	eq(C().snapshot.equipment.wrist.stats.ITEM_MOD_INTELLECT_SHORT, 5)
	eq(C().snapshot.bags.items[6268].equipLoc, "INVTYPE_WRIST", "bag gear carries comparison data")
end)

test("5 quest accept, progress, complete, abandon", function()
	W.Boot()
	table.insert(W.quests, { title = "Ironband's Excavation", questID = 436, level = 15, objectives = { { text = "Find Ironband", numFulfilled = 0, numRequired = 1, finished = false } } })
	W.Fire("QUEST_ACCEPTED", 436); W.Advance(1)
	eq(events("QUEST_ACCEPTED")[1].payload.title, "Ironband's Excavation")
	W.quests[2].objectives[1].numFulfilled = 2
	W.Fire("QUEST_LOG_UPDATE"); W.Advance(1)
	local p = events("QUEST_PROGRESS")
	eq(#p, 1); eq(p[1].payload.have, 2); eq(p[1].payload.need, 4)
	-- turn in 307
	W.Fire("QUEST_TURNED_IN", 307, 1450, 1500)
	table.remove(W.quests, 2); W.completed[307] = true
	W.Fire("QUEST_REMOVED", 307); W.Advance(5)
	local c = events("QUEST_COMPLETED")
	eq(#c, 1); eq(c[1].payload.questID, 307); eq(c[1].payload.title, "Filthy Paws"); eq(c[1].payload.xp, 1450)
	eq(#events("QUEST_ABANDONED"), 0)
	local found = false
	for _, q in ipairs(C().snapshot.questsCompleted) do if q == 307 then found = true end end
	truthy(found, "completed set refreshed")
	-- abandon 436
	table.remove(W.quests, 2)
	W.Fire("QUEST_REMOVED", 436); W.Advance(3)
	local ab = events("QUEST_ABANDONED")
	eq(#ab, 1); eq(ab[1].payload.questID, 436); eq(ab[1].confidence, "medium")
end)

test("6 First Aid skill-up", function()
	W.Boot()
	W.skills[4].rank = 81
	W.Fire("SKILL_LINES_CHANGED"); W.Advance(1)
	local e = events("PROFESSION_SKILL_UP")
	eq(#e, 1); eq(e[1].payload.skill, "First Aid"); eq(e[1].payload.from, 80); eq(e[1].payload.to, 81)
end)

test("7 zone change", function()
	W.Boot()
	W.zone.zone, W.zone.subzone, W.zone.mapID = "Dun Morogh", "Kharanos", 1426
	W.Fire("ZONE_CHANGED_NEW_AREA")
	eq(C().snapshot.location.mapID, 1426) -- location updates immediately
	eq(#events("ZONE_CHANGED"), 0)        -- event waits for the zone to settle
	W.Advance(21)
	local e = events("ZONE_CHANGED")
	eq(#e, 1); eq(e[1].payload.zone, "Dun Morogh"); eq(e[1].payload.from, "Loch Modan")
end)

test("7b zone border bouncing collapses", function()
	W.Boot(); W.Advance(1)
	local function go(z, m) W.zone.zone, W.zone.mapID = z, m; W.Fire("ZONE_CHANGED_NEW_AREA"); W.Advance(3) end
	-- Loch Modan -> Dun Morogh -> Loch Modan -> Dun Morogh -> Wetlands within seconds
	go("Dun Morogh", 1426); go("Loch Modan", 1432); go("Dun Morogh", 1426); go("Wetlands", 1437)
	W.Advance(25)
	local e = events("ZONE_CHANGED")
	eq(#e, 1); eq(e[1].payload.from, "Loch Modan"); eq(e[1].payload.zone, "Wetlands")
	-- step over the border and straight back: no event at all
	go("Arathi Highlands", 1417); go("Wetlands", 1437); W.Advance(25)
	eq(#events("ZONE_CHANGED"), 1)
end)

test("8 /reload keeps history, no duplicate events, new session ids", function()
	W.Boot()
	W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24)
	local before = #events()
	local s1 = ForeverScribe.session
	W.Relog(true)
	local s2 = ForeverScribe.session
	truthy(s1 ~= s2, "new session")
	local ids, types = {}, {}
	for _, e in ipairs(events()) do
		truthy(not ids[e.id], "duplicate id " .. e.id); ids[e.id] = true
		types[e.type] = (types[e.type] or 0) + 1
	end
	eq(#events(), before + 1, "only the new SESSION_START")
	eq(types.LEVEL_UP, 1); eq(types.SESSION_START, 2)
	eq(#C().sessions, 2)
	eq(C().sessions[1].levelEnd, 24)
end)

test("9 relog with Forever SavedVariables load bug: no crash, fresh but valid", function()
	W.Boot()
	W.Relog(false, { svLoadBug = true })
	eq(#events(), 1); eq(events()[1].type, "SESSION_START")
	truthy(C().snapshot.capturedAt)
end)

test("two characters share one account file without mixing", function()
	W.Boot()
	W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24)
	W.Relog(false, { beforeBoot = function() W.player.name, W.player.class, W.player.level = "Coilbyte", "WARLOCK", 20 end })
	eq(ForeverScribe.charKey, "Forever-Test:Coilbyte")
	local mage = ForeverScribeDB.chars["Forever-Test:Pixelpop"]
	eq(mage.snapshot.level, 24); eq(mage.snapshot.identity.class, "MAGE")
	eq(C().snapshot.level, 20); eq(C().snapshot.identity.class, "WARLOCK")
	eq(#C().events, 1)
end)

test("secret identity is never stored", function()
	W.secretIdentity = true
	W.Boot()
	eq(ForeverScribe.charKey, "Forever-Test:UnknownCharacter")
	eq(C().snapshot.identity.name, nil); eq(C().snapshot.identity.class, nil)
	eq(C().snapshot.identity.identitySecret, true)
	local text = W.SerializeSV("ForeverScribeDB", ForeverScribeDB) -- would error on a secret table
	truthy(not text:find("<secret>"))
end)

test("missing APIs degrade without errors", function()
	C_TradeSkillUI, C_TaxiMap, C_SpellBook, C_QuestLog = nil, nil, nil, nil
	GetNumTalentTabs = nil
	W.Boot()
	W.Fire("TRADE_SKILL_SHOW"); W.Fire("TAXIMAP_OPENED"); W.Fire("QUEST_LOG_UPDATE"); W.Advance(3)
	truthy(C().snapshot.level == 23)
	eq(ForeverScribe.registered.TRAIT_CONFIG_UPDATED, nil, "unknown event skipped")
end)

test("only CHAT_MSG_SYSTEM is registered; no other chat or whisper event", function()
	W.Boot()
	for ev in pairs(W.Registered()) do
		truthy(not ev:find("^CHAT_MSG") or ev == "CHAT_MSG_SYSTEM", "registered " .. ev)
		truthy(not ev:find("WHISPER"), "registered " .. ev)
	end
	truthy(W.Registered().CHAT_MSG_SYSTEM, "system channel for auction outcomes")
end)

test("merchant sale, gold throttled into one event", function()
	W.Boot()
	W.Fire("MERCHANT_SHOW")
	W.bags[0][2] = nil; bagUpdate()
	for i = 1, 5 do W.player.money = W.player.money + 10; W.Fire("PLAYER_MONEY"); W.Advance(1) end
	W.Fire("MERCHANT_CLOSED"); W.Advance(15)
	local r = events("ITEM_REMOVED")
	eq(#r, 1); eq(r[1].payload.reason, "merchant"); eq(r[1].payload.qty, 7)
	local g = events("GOLD_CHANGED")
	eq(#g, 1); eq(g[1].payload.delta, 50)
end)

test("bank open does not count as acquisition; deposit is a move", function()
	W.Boot()
	W.Fire("BANKFRAME_OPENED"); W.Advance(1)
	W.bags[-1][2] = W.bags[0][2]; W.bags[0][2] = nil; bagUpdate()
	W.Fire("BANKFRAME_CLOSED"); W.Advance(1)
	eq(#events("ITEM_ACQUIRED"), 0); eq(#events("ITEM_REMOVED"), 0)
	eq(C().bank.items[2589].count, 27)
end)

test("Forever bag layout: keyring -1, reagent bag 5, bank tabs 6+", function()
	KEYRING_CONTAINER = -1; BANK_CONTAINER = nil; NUM_BANKBAGSLOTS = nil
	Enum.BagIndex = { Backpack = 0, Keyring = -1, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7 }
	W.bagSize[5], W.bags[5] = 4, { { itemID = 2589, count = 2 } }  -- reagent bag
	W.bagSize[6], W.bags[6] = 8, { { itemID = 2070, count = 10 } } -- bank tab
	W.bags[-1] = { { itemID = 6948, count = 1 } }                   -- keyring slot
	W.Boot()
	eq(C().snapshot.bags.items[2589].count, 9, "backpack 7 + reagent bag 2")
	W.Fire("BANKFRAME_OPENED"); W.Advance(1)
	eq(C().bank.items[2070].count, 10)
	eq(C().bank.items[2589], nil, "reagent bag not counted as bank")
	W.Fire("BANKFRAME_CLOSED"); W.Advance(1)
	eq(#events("ITEM_ACQUIRED"), 0)
end)

test("recipes and RECIPE_LEARNED", function()
	W.Boot()
	W.trade = { name = "Tailoring", level = 75, max = 150, recipes = {
		[2387] = { name = "Linen Cloak", learned = true, relativeDifficulty = 2, output = 2570 },
		[3915] = { name = "Brown Linen Shirt", learned = true, relativeDifficulty = 1, output = 4344 },
		[2389] = { name = "Red Linen Robe", learned = false } } }
	W.Fire("TRADE_SKILL_SHOW"); W.Advance(2)
	local r = C().recipes.Tailoring
	eq(r.count, 2); eq(r.recipes[3915].difficulty, 1); eq(r.recipes[3915].reagents[1].itemID, 2589)
	W.trade.recipes[2389].learned = true
	W.Fire("NEW_RECIPE_LEARNED", 2389)
	W.Fire("TRADE_SKILL_LIST_UPDATE"); W.Advance(2)
	local e = events("RECIPE_LEARNED")
	eq(#e, 1, "event once, not again from the diff"); eq(e[1].payload.name, "Red Linen Robe")
end)

test("flight paths: first scan is baseline, new node emits", function()
	W.Boot()
	W.Fire("TAXIMAP_OPENED"); W.Advance(1)
	eq(#events("FLIGHT_PATH_LEARNED"), 0)
	eq(C().taxi["Ironforge, Dun Morogh"].baseline, true)
	eq(C().taxi["Menethil Harbor, Wetlands"], nil)
	W.taxi[3].state = 1
	W.Fire("TAXIMAP_OPENED"); W.Advance(1)
	local e = events("FLIGHT_PATH_LEARNED")
	eq(#e, 1); eq(e[1].payload.name, "Menethil Harbor, Wetlands")
end)

test("dungeon: instance enter/exit, boss kill, death", function()
	W.Boot()
	W.zone = { zone = "The Deadmines", subzone = "", mapID = 291, instance = { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 } }
	W.Fire("PLAYER_ENTERING_WORLD", false, false)
	W.Fire("ENCOUNTER_START", 1144, "Rhahk'Zor", 1, 5)
	W.Advance(30)
	W.Fire("ENCOUNTER_END", 1144, "Rhahk'Zor", 1, 5, 1)
	W.Fire("PLAYER_DEAD")
	W.zone = { zone = "Westfall", subzone = "Moonbrook", mapID = 1436, x = 0.4, y = 0.7, instance = { "Westfall", "none", 0, "", 5, 0, false, 0 } }
	W.Fire("PLAYER_ENTERING_WORLD", false, false)
	eq(events("INSTANCE_ENTERED")[1].payload.name, "The Deadmines")
	local b = events("BOSS_KILLED")[1]
	eq(b.payload.name, "Rhahk'Zor"); eq(b.payload.instance, "The Deadmines"); eq(b.payload.duration, 30)
	eq(#events("DEATH"), 1)
	eq(events("INSTANCE_EXITED")[1].payload.name, "The Deadmines")
end)

test("spell learned (event + spellbook diff do not double count)", function()
	W.Boot()
	table.insert(W.spells, { spellID = 2136, name = "Fire Blast", subName = "Rank 3" })
	W.Fire("LEARNED_SPELL_IN_SKILL_LINE", 2136, 1)
	W.Fire("SPELLS_CHANGED"); W.Advance(3)
	eq(#events("SPELL_LEARNED"), 1)
end)

test("talent change", function()
	W.Boot()
	W.talents[2].talents[2].rank = 1
	W.Fire("CHARACTER_POINTS_CHANGED", -1); W.Advance(2)
	local e = events("TALENT_CHANGED")
	eq(#e, 1); eq(e[1].payload.changes[1].to, 1)
end)

test("event ring buffer is bounded", function()
	W.Boot()
	ForeverScribe.EVENT_CAP = 50
	for i = 1, 200 do W.Fire("PLAYER_DEAD") end
	truthy(#C().events <= 56, "bounded: " .. #C().events)
	truthy((C().dropped or 0) >= 140)
	local last = C().events[#C().events]
	truthy(last.id:match(":201$"), "newest kept " .. last.id)
end)

test("slash status and last", function()
	W.Boot()
	SlashCmdList.FOREVERSCRIBE("status")
	truthy(W.chat[#W.chat - 1]:find("Forever%-Test:Pixelpop"))
	SlashCmdList.FOREVERSCRIBE("last 3")
	truthy(W.chat[#W.chat]:find("SESSION_START"))
end)

test("14 live off: module not loaded, nothing drawn; on: strip encodes events", function()
	W.Boot()
	eq(ForeverScribe.Live, nil, "LOD module not loaded while off")
	eq(_G.ForeverScribeLiveStrip, nil)
	SlashCmdList.FOREVERSCRIBE("live on")
	truthy(ForeverScribe.Live and ForeverScribe.Live.IsEnabled())
	W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24); W.Advance(0.2)
	local p = ForeverScribe.Live.lastPayload
	truthy(p and p:find("LEVEL_UP"), "payload has event")
	truthy(_G.ForeverScribeLiveStrip.shown)
	SlashCmdList.FOREVERSCRIBE("live off")
	eq(_G.ForeverScribeLiveStrip.shown, false)
	local frames = ForeverScribe.Live.frames
	W.Fire("PLAYER_DEAD"); W.Advance(1)
	eq(ForeverScribe.Live.frames, frames, "no redraw while off")
	eq(#events("DEATH"), 1, "base addon unaffected")
end)

test("live on with module missing: base addon keeps working", function()
	W.liveMissing = true
	W.Boot()
	SlashCmdList.FOREVERSCRIBE("live on")
	eq(ForeverScribeDB.settings.live, false)
	W.Fire("PLAYER_DEAD")
	eq(#events("DEATH"), 1)
end)


-- v0.2: everything about the character --------------------------------------
local function settle() W.Advance(30) end
local FS = function() return ForeverScribe end

test("v2 baseline captures every section silently and without errors", function()
	W.Boot(); settle()
	local c = C()
	eq(FS().errors or 0, 0, "collector errors: " .. tostring(FS().lastError))
	eq(#events(), 1, "baseline is silent")
	-- reputation
	eq(c.reputation.count, 4); eq(c.reputation.watched, 72)
	local byId = {}; for _, f in ipairs(c.reputation.factions) do byId[f.id] = f end
	eq(byId[72].standing, 5); eq(byId[72].value, 4000); eq(byId[72].group, "Alliance"); eq(byId[15].atWar, true)
	-- Legacy
	eq(c.legacy.trees[1].key, "adventure"); eq(c.legacy.points.unspent, 2); eq(c.legacy.points.maxAvailable, 10)
	eq(c.legacy.track.level, 3); eq(c.legacy.unlocked, true)
	eq(#c.legacy.trees[1].talents, 3, "untaken Legacy nodes included")
	-- achievements / Legacy Challenges + statistics
	local a = c.achievements
	eq(a.total, 3); eq(a.earned, 1); eq(a.earnedAccount, 2); eq(a.points, 15)
	eq(a.list[50001].done, true); eq(a.list[50001].d, "2026-11-12"); eq(a.list[50001].lp, 5)
	eq(a.list[50002].q, "1/2"); eq(a.list[50002].todo[1], "Polymorph a humanoid"); eq(a.list[50002].lp, 10)
	eq(a.list[50003].account, true, "earned by another character counts as not done here")
	eq(c.statistics.values[60001].v, 12); eq(c.statistics.values[60002], nil, "'--' skipped"); eq(c.statistics.count, 2)
	-- exploration
	eq(c.explored.zones[1432].n, 2); eq(c.explored.zones[1432].areas[1], "Thelsamar"); eq(c.explored.zones[1432].continent, "Eastern Kingdoms")
	eq(c.explored.zones[1426].n, 0); eq(c.explored.zonesWithExploration, 1)
	-- titles, collections, currencies
	eq(c.titles.count, 1); eq(c.titles.currentName, "Private %s")
	eq(c.collections.numMounts, 1); eq(c.collections.mounts[11].n, "Black Ram"); eq(c.collections.numPets, 1); eq(c.collections.numToys, 1)
	eq(#c.currencies.list, 2); eq(c.currencies.list[1].name, "Honor Points"); eq(c.currencies.list[1].group, "Player vs. Player")
	-- character sheet + misc
	local s = c.snapshot
	eq(s.stats.health, 640); eq(s.stats.power, 910); eq(s.stats.primary.int.eff, 78); eq(s.stats.spellPowerMax, 28)
	eq(s.stats.resist.frost, 10); eq(s.stats.armor, 230); eq(s.stats.manaRegen.base, 12); eq(s.stats.defense, 115)
	eq(s.buffs[1].n, "Arcane Intellect"); eq(s.buffs[1].self, true)
	eq(s.durability.min, 86); eq(s.guild.name, "Muffin Mafia"); eq(s.guild.rank, "Member")
	eq(s.mode.experiencePreset, "enhanced"); eq(s.pvp.lifetimeHK, 12); eq(s.pvp.flagged, true)
	eq(c.lockouts.list[1].name, "The Deadmines"); eq(c.lockouts.list[1].bosses, "2/6")
	eq(c.questTitles[33], "Collecting Kelp"); eq(c.questTitles[783], "A Threat Within"); eq(c.questTitles[7], nil)
end)

test("v2 talents: every node incl. untaken, groups, unspent; changes carry names", function()
	W.useTraits = true
	W.Boot(); settle()
	local t = C().snapshot.talents
	eq(t.system, "traits"); eq(t.loadout, "Frost leveling"); eq(t.unspent, 1)
	local tree = t.trees[1]
	eq(#tree.talents, 4, "untaken node included")
	eq(tree.talents[3].name, "Permafrost"); eq(tree.talents[3].rank, 0); eq(tree.talents[3].max, 2); eq(tree.talents[3].group, "Frost")
	eq(tree.groups[3].name, "Frost"); eq(tree.groups[3].spent, 8); eq(tree.points, 9)
	W.traitTrees[1112].nodes[3].rank = 1
	W.Fire("CHARACTER_POINTS_CHANGED", -1); W.Advance(2)
	local e = events("TALENT_CHANGED")
	eq(#e, 1); eq(e[1].payload.changes[1].name, "Permafrost"); eq(e[1].payload.changes[1].to, 1); eq(e[1].payload.changes[1].max, 2)
	W.traitTrees[1188].nodes[3].rank = 1
	W.Fire("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1188); W.Advance(2)
	e = events("TALENT_CHANGED")
	eq(#e, 2); eq(e[2].payload.changes[1].legacy, true); eq(e[2].payload.changes[1].tree, "Legacy Adventure")
	eq(e[2].payload.changes[1].name, "Hearty Appetite")
	-- a tree that fails to read is not a refund
	local saved = W.traitTrees[1188]; W.traitTrees[1188] = nil
	W.Fire("CHARACTER_POINTS_CHANGED"); W.Advance(2)
	eq(#events("TALENT_CHANGED"), 2)
	W.traitTrees[1188] = saved
end)

test("v2 reputation: changes aggregate, standing change emits at once, deltas exact", function()
	W.Boot(); settle()
	W.factions[3].currentStanding = 2900; W.Fire("UPDATE_FACTION"); W.Advance(3)
	eq(#events("REPUTATION_CHANGED"), 0, "held in the aggregate window")
	W.factions[3].currentStanding = 3100; W.factions[3].reaction = 5; W.Fire("UPDATE_FACTION"); W.Advance(3)
	local e = events("REPUTATION_CHANGED")
	eq(#e, 1); eq(e[1].payload.name, "Ironforge"); eq(e[1].payload.delta, 600); eq(e[1].payload.standingFrom, 4); eq(e[1].payload.standingTo, 5)
	W.factions[2].currentStanding = 4100; W.Fire("UPDATE_FACTION"); W.Advance(40)
	e = events("REPUTATION_CHANGED")
	eq(#e, 2); eq(e[2].payload.name, "Stormwind"); eq(e[2].payload.delta, 100)
	eq(C().reputation.factions[1].value, 4100)
end)

test("v2 exploration: new area emits EXPLORATION_DISCOVERED with its name", function()
	W.Boot(); settle()
	table.insert(W.explored[1432], { file = 7003, rect = { 400, 500, 0, 100 }, area = 146 })
	W.Fire("MAP_EXPLORATION_UPDATED"); W.Advance(2)
	local e = events("EXPLORATION_DISCOVERED")
	eq(#e, 1); eq(e[1].payload.zone, "Loch Modan"); eq(e[1].payload.areas[1], "Stonewrought Dam"); eq(e[1].payload.explored, 3)
	eq(C().explored.zones[1432].n, 3)
	W.Fire("MAP_EXPLORATION_UPDATED"); W.Advance(2)
	eq(#events("EXPLORATION_DISCOVERED"), 1, "no repeat")
end)

test("v2 achievements, titles, mounts, pets, toys: one event each", function()
	W.Boot(); settle()
	W.achievements[2].done, W.achievements[2].mine = true, true
	W.Fire("ACHIEVEMENT_EARNED", 50002, false); W.Advance(3)
	local a = events("ACHIEVEMENT_EARNED")
	eq(#a, 1); eq(a[1].payload.name, "Polymorph Master"); eq(a[1].payload.legacyPoints, 10)
	eq(C().achievements.list[50002].done, true); eq(C().achievements.list[50002].todo, nil)
	W.titles[2][2] = true; W.Fire("KNOWN_TITLES_UPDATE", "player"); W.Advance(2)
	eq(events("TITLE_EARNED")[1].payload.name, "%s the Explorer")
	W.mounts[12][3] = true; W.Fire("NEW_MOUNT_ADDED", 12); W.Advance(3)
	eq(#events("MOUNT_LEARNED"), 1); eq(events("MOUNT_LEARNED")[1].payload.name, "Swift Mechanostrider")
	W.pets["BattlePet-0-2"] = { 55, "Sprocket", 1, "Lil' Smoky" }; W.Fire("NEW_PET_ADDED", "BattlePet-0-2"); W.Advance(3)
	eq(#events("PET_LEARNED"), 1); eq(events("PET_LEARNED")[1].payload.name, "Lil' Smoky")
	W.toys[17712][2] = true; W.Fire("COMPANION_LEARNED"); W.Advance(3)
	eq(#events("TOY_LEARNED"), 1, "toy found by diff"); eq(events("TOY_LEARNED")[1].payload.name, "Winter Veil Disguise Kit")
	eq(C().collections.numMounts, 2); eq(C().collections.numPets, 2); eq(C().collections.numToys, 2)
end)

test("v2 currency change aggregates into CURRENCY_CHANGED", function()
	W.Boot(); settle()
	W.currencies[2].quantity = 180; W.Fire("CURRENCY_DISPLAY_UPDATE", 1901, 180, 30); W.Advance(4)
	W.currencies[2].quantity = 200; W.Fire("CURRENCY_DISPLAY_UPDATE", 1901, 200, 20); W.Advance(200)
	local e = events("CURRENCY_CHANGED")
	eq(#e, 1); eq(e[1].payload.name, "Honor Points"); eq(e[1].payload.delta, 50); eq(e[1].payload.to, 200)
end)

test("v2 stats refresh after a gear change; durability; buffs", function()
	W.Boot(); settle()
	W.equip[9] = 3647; W.auras = {}
	W.Fire("PLAYER_EQUIPMENT_CHANGED", 9, true); W.Fire("UNIT_AURA", "player"); W.Advance(4)
	truthy(C().snapshot.stats.capturedAt >= W.time - 4)
	eq(#C().snapshot.buffs, 0, "buffs cleared while in world")
end)

test("v2 teardown: an empty read never replaces good data, and relog stays silent", function()
	W.useTraits = true
	W.Boot(); settle()
	local before = {}
	-- 1) reads while leaving the world are skipped outright
	W.teardown = true
	W.Fire("PLAYER_LEAVING_WORLD")
	FS().ScanAll(false); FS().ScanTalents(); FS().SnapshotFull(); W.Advance(30)
	-- 2) a teardown-shaped read that arrives while not flagged is still rejected by each collector's guard
	FS().state.leaving = false
	FS().ScanAll(false); FS().ScanTalents(); FS().ScanStats(); FS().ScanBuffs(); FS().ScanLockouts(); FS().SnapshotFull(); W.Advance(30)
	local c = C()
	eq(c.reputation.count, 4); eq(c.explored.zones[1432].n, 2); eq(c.achievements.total, 3); eq(c.titles.count, 1)
	eq(c.collections.numMounts, 1); eq(#c.currencies.list, 2); eq(c.snapshot.stats.health, 640); eq(#c.snapshot.buffs, 1)
	eq(c.snapshot.talents.system, "traits"); eq(#c.snapshot.talents.trees[1].talents, 4); eq(#c.legacy.trees, 1)
	eq(c.lockouts.list[1].name, "The Deadmines", "unexpired lockout kept"); eq(c.snapshot.guild.name, "Muffin Mafia")
	eq(c.snapshot.durability.min, 86)
	local n = #events()
	local text = W.Relog(false, { beforeBoot = function() W.teardown = false end }); settle()
	truthy(text:find("Defias Brotherhood"), "sections survive the SavedVariables round trip")
	local after = {}
	for i = n + 1, #events() do after[#after + 1] = events()[i].type end
	eq(#after, 1, "only SESSION_START after relog: " .. table.concat(after, ","))
	eq(C().reputation.count, 4); eq(C().achievements.total, 3)
end)

test("v2 mail summary keeps no player-to-player text", function()
	W.Boot(); settle()
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); W.Advance(2)
	local m = C().mail
	eq(m.count, 2); eq(m.mails[1].from, "Thomas Miller"); eq(m.mails[1].subject, "Your auction sold"); eq(m.mails[1].money, 5000)
	eq(m.mails[2].from, "player"); eq(m.mails[2].subject, nil); eq(m.mails[2].items[1].itemID, 2589); eq(m.mails[2].items[1].count, 20)
	local text = W.SerializeSV("ForeverScribeDB", ForeverScribeDB)
	truthy(not text:find("Fizzwick"), "player sender not stored"); truthy(not text:find("secret plans"), "player subject not stored")
end)

test("v2 recipe cooldowns ride along with the recipe scan", function()
	W.Boot(); settle()
	W.trade = { name = "Tailoring", level = 250, max = 300, recipes = { [18560] = { name = "Mooncloth", learned = true, relativeDifficulty = 1 } } }
	W.recipeCooldowns[18560] = 3600
	W.Fire("TRADE_SKILL_SHOW"); W.Advance(2)
	local cd = C().recipes.Tailoring.cooldowns[18560]
	eq(cd.name, "Mooncloth"); eq(cd.daily, true); truthy(cd.readyAt >= W.time + 3500)
end)

test("v2 missing APIs degrade without errors", function()
	C_Reputation, C_Traits, C_MajorFactions, C_MapExplorationInfo, C_MountJournal, C_PetJournal, C_ToyBox = nil, nil, nil, nil, nil, nil, nil
	C_CurrencyInfo, C_UnitAuras, C_EquipmentSet, C_GameRules, C_ClassTalents = nil, nil, nil, nil, nil
	GetCategoryList, GetStatisticsCategoryList, GetNumTitles, GetNumSavedInstances, UnitStat, UnitHealthMax = nil, nil, nil, nil, nil, nil
	W.Boot(); settle()
	eq(FS().errors or 0, 0, tostring(FS().lastError)); eq(C().snapshot.level, 23)
	eq(C().reputation, nil); eq(C().achievements, nil)
end)

-- v0.3 ----------------------------------------------------------------------

local function sv() return W.SerializeSV("ForeverScribeDB", ForeverScribeDB) end

test("v3 pending mail without opening the mailbox; player senders never stored", function()
	W.Boot(); settle()
	eq(C().mailPending.hasNew, false)
	W.newMail = true; W.mailSenders = { "Stormwind Auction House", "Fizzwick" }
	W.Fire("UPDATE_PENDING_MAIL"); W.Advance(2)
	local m = C().mailPending
	eq(m.hasNew, true); eq(m.senders[1], "Stormwind Auction House"); eq(m.senders[2], "player")
	local e = events("MAIL_PENDING"); eq(#e, 1); eq(e[1].payload.senders[1], "Stormwind Auction House")
	W.Fire("UPDATE_PENDING_MAIL"); W.Advance(2)
	eq(#events("MAIL_PENDING"), 1, "unchanged state does not re-emit")
	truthy(not sv():find("Fizzwick"), "player sender never stored")
end)

test("v3 auction outcomes from the client's format strings (system lines)", function()
	W.Boot(); settle()
	W.Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
	W.Fire("CHAT_MSG_SYSTEM", "Your auction of Pattern: Silky Gown has expired.")
	W.Fire("CHAT_MSG_SYSTEM", "You have been outbid on Bright Bracers.")
	W.Fire("CHAT_MSG_SYSTEM", "You won an auction for Heavy Linen Bandage")
	W.Fire("CHAT_MSG_SYSTEM", "Auction cancelled.")
	eq(events("AUCTION_SOLD")[1].payload.item, "Linen Cloth"); eq(events("AUCTION_SOLD")[1].source, "system")
	eq(events("AUCTION_EXPIRED")[1].payload.item, "Pattern: Silky Gown")
	eq(events("AUCTION_OUTBID")[1].payload.item, "Bright Bracers")
	eq(events("AUCTION_WON")[1].payload.item, "Heavy Linen Bandage")
	eq(#events("AUCTION_REMOVED"), 1)
end)

test("v3 every other system or chat line is dropped unread", function()
	W.Boot(); settle()
	local before = #C().events
	for _, line in ipairs({ "Fizzwick has come online.", "You are now AFK: secret plans", "Quest accepted: Filthy Paws",
		"A buyer has been found for your auction", "[Trade] Fizzwick: WTS stuff" }) do
		W.Fire("CHAT_MSG_SYSTEM", line, "Fizzwick")
	end
	eq(#C().events, before, "no event from non-auction lines")
	local text = sv()
	truthy(not text:find("Fizzwick"), "no sender kept"); truthy(not text:find("secret plans"), "no text kept")
	truthy(not text:find("online"), "no line kept")
end)

test("v3 auction lines match a non-English client (format strings, not English)", function()
	W.SetStrings({ ERR_AUCTION_SOLD_S = "Ein Käufer für Eure Auktion von %s wurde gefunden." })
	W.Boot(); settle()
	FS().Collect.ResetAuctionPatterns()
	W.Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
	eq(#events("AUCTION_SOLD"), 0, "English line ignored on a German client")
	W.Fire("CHAT_MSG_SYSTEM", "Ein Käufer für Eure Auktion von Leinenstoff wurde gefunden.")
	eq(events("AUCTION_SOLD")[1].payload.item, "Leinenstoff")
	local pat = FS().Collect.FormatToPattern("Sold %1$s (x%2$d) for 50%%.")
	eq(("Sold Bolt (x3) for 50%."):match(pat), "Bolt")
end)

test("v3 owned auctions (read when the AH is open, never queried) + structured notifications", function()
	W.Boot(); settle()
	W.owned = {
		{ auctionID = 77, itemKey = { itemID = 2589, itemLevel = 1, itemSuffix = 0, battlePetSpeciesID = 0 },
		  itemLink = W.Link(2589), status = 0, quantity = 20, timeLeftSeconds = 40000, timeLeft = 3, bidAmount = nil, buyoutAmount = 9000, bidder = nil },
		{ auctionID = 78, itemKey = { itemID = 6268 }, itemLink = W.Link(6268), status = 1, quantity = 1, buyoutAmount = 12000, bidder = "Fizzwick" },
	}
	W.Fire("AUCTION_HOUSE_SHOW"); W.Advance(3)
	local a = C().auctions
	eq(a.count, 2); eq(a.list[1].itemID, 2589); eq(a.list[1].buyout, 9000); eq(a.list[1].status, "active")
	eq(a.list[2].status, "sold"); eq(a.list[2].hasBidder, true)
	truthy(not sv():find("Fizzwick"), "bidder name never stored")
	-- an empty, not-yet-loaded list never replaces good data
	W.owned, W.ownedFull = {}, false; W.Fire("OWNED_AUCTIONS_UPDATED"); W.Advance(1)
	eq(C().auctions.count, 2)
	W.Fire("AUCTION_HOUSE_CLOSED")
	-- the server notification and the chat line for the same sale give one event, enriched from the owned list
	W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Linen Cloth", 77)
	W.Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
	local s = events("AUCTION_SOLD"); eq(#s, 1); eq(s[1].payload.itemID, 2589); eq(s[1].payload.buyout, 9000); eq(s[1].payload.qty, 20)
	eq(s[1].source, "notification")
	W.Fire("AUCTION_HOUSE_SHOW_NOTIFICATION", 0) -- BidPlaced: not an outcome
	eq(#events("AUCTION_REMOVED") + #events("AUCTION_WON"), 0)
end)

test("v3 auction invoice mail: payout kept, buyer name never stored", function()
	W.Boot(); settle()
	W.invoices[1] = { type = "seller", item = "Linen Cloth", buyer = "Fizzwick", bid = 0, buyout = 9000, deposit = 60, fee = 450, count = 20 }
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); W.Advance(2)
	local inv = C().mail.mails[1].invoice
	eq(inv.type, "seller"); eq(inv.item, "Linen Cloth"); eq(inv.buyout, 9000); eq(inv.fee, 450); eq(inv.count, 20)
	eq(C().mail.mails[2].invoice, nil, "player mail has no invoice read")
	truthy(not sv():find("Fizzwick"), "buyer never stored")
end)

test("v3 vendor capture on MERCHANT_SHOW: prices, currency costs, stock, usable, known", function()
	W.Boot(); settle()
	W.merchant = { guid = "Creature-0-1-0-1-256735-0000ABCD", name = "Mivin Shadowweave", items = {
		{ id = 253964, name = "Pattern: Silky Gown", price = 0, cost = { { currencyID = 3402, name = "Merchant's Favor", qty = 30 } }, known = true },
		{ id = 2320, name = "Coarse Thread", price = 10, stack = 1 },
		{ id = 6270, name = "Pattern: Blue Linen Vest", price = 200, avail = 1, usable = false },
		{ id = 9999, name = "Barter Thing", price = 500, cost = { { itemID = 2589, name = "Linen Cloth", qty = 5 } } },
	} }
	W.Fire("MERCHANT_SHOW"); W.Advance(1)
	local v = C().vendors.npcs[256735]
	eq(v.name, "Mivin Shadowweave"); eq(v.npcID, 256735); eq(#v.items, 4); eq(C().vendors.last, 256735)
	eq(v.items[1].cost[1].currencyID, 3402); eq(v.items[1].cost[1].qty, 30); eq(v.items[1].known, true)
	eq(v.items[2].price, 10); eq(v.items[2].limited, nil, "unlimited stock")
	eq(v.items[3].limited, 1); eq(v.items[3].usable, false)
	eq(v.items[4].cost[1].itemID, 2589); eq(v.items[4].price, 500)
	W.Fire("MERCHANT_CLOSED")
	W.Fire("MERCHANT_UPDATE"); W.Advance(2) -- closed: no rescan
	eq(#C().vendors.npcs[256735].items, 4)
end)

test("v3 cold tier: addons, keybinds, action bars, macro names (never bodies); stored only on change", function()
	W.Boot(); settle()
	local c = C()
	eq(#c.addons.list, 3); eq(c.addons.list[2].name, "Polestar"); eq(c.addons.list[2].title, "Polestar"); eq(c.addons.list[2].version, "1.4.2")
	eq(c.addons.list[3].enabled, nil); eq(c.addons.list[3].loaded, false)
	eq(#c.bindings.list, 2); eq(c.bindings.list[1].key1, "W"); eq(c.bindings.list[1].key2, "UP")
	eq(c.actionbars.slots[1].name, "Fireball"); eq(c.actionbars.slots[2].name, "Linen Cloth"); eq(c.actionbars.slots[3].name, "Sheep")
	eq(c.macros.account[1], "Mount"); eq(c.macros.character[1], "Sheep")
	local text = sv()
	truthy(not text:find("@focus", 1, true), "macro body never stored"); truthy(not text:find("secret note"), "macro body never stored")
	local at = c.bindings.capturedAt
	W.time = W.time + 100
	W.Fire("UPDATE_BINDINGS"); W.Advance(4)
	eq(C().bindings.capturedAt, at, "unchanged: not rewritten")
	W.bindings[3] = { "TOGGLEBAG", "BINDING_HEADER_INTERFACE", "B" }
	W.Fire("UPDATE_BINDINGS"); W.Advance(4)
	eq(#C().bindings.list, 3); truthy(C().bindings.capturedAt > at)
	W.actions[4] = { "spell", 133 }; W.Fire("ACTIONBAR_SLOT_CHANGED", 4); W.Advance(4)
	eq(C().actionbars.slots[4].type, "spell")
end)

test("v3 save reminder: off by default, one line every N minutes, never calls ReloadUI", function()
	W.Boot(); settle()
	W.time = W.time + 7200; W.Advance(120)
	for _, m in ipairs(W.chat) do truthy(not m:find("no save"), "reminder off by default") end
	ForeverScribe.Slash("remind 30")
	local n0 = #W.chat
	W.combat = true; W.time = W.time + 60; W.Advance(61)
	local hits = 0; for i = n0 + 1, #W.chat do if W.chat[i]:find("no save") then hits = hits + 1 end end
	eq(hits, 0, "quiet in combat")
	W.combat = false; W.time = W.time + 60; W.Advance(61)
	hits = 0; for i = n0 + 1, #W.chat do if W.chat[i]:find("no save") then hits = hits + 1 end end
	eq(hits, 1)
	W.time = W.time + 600; W.Advance(600)
	hits = 0; for i = n0 + 1, #W.chat do if W.chat[i]:find("no save") then hits = hits + 1 end end
	eq(hits, 1, "not again within 30 minutes")
	eq(W.reloads, 0, "ReloadUI never called")
	ForeverScribe.Slash("remind off"); eq(ForeverScribe.ReminderMinutes(), 0)
end)

test("v3 reminder default comes from the installer's Defaults.lua", function()
	ForeverScribe_Defaults = nil
	W.Boot()
	eq(ForeverScribe.ReminderMinutes(), 0)
	ForeverScribe_Defaults = { saveReminderMinutes = 30 }
	eq(ForeverScribe.ReminderMinutes(), 30)
	ForeverScribe.Slash("remind off"); eq(ForeverScribe.ReminderMinutes(), 0, "in-game choice wins")
	ForeverScribe_Defaults = nil
end)

test("v3 addon source never calls ReloadUI, protected AH or buy/sell functions", function()
	for _, f in ipairs({ "Util.lua", "Defaults.lua", "Collect.lua", "Core.lua", "Waypoint.lua", "Npcs.lua", "Route.lua", "VendorPrices.lua", "Craft.lua" }) do
		local fh = assert(io.open(ROOT .. "addon/ForeverScribe/" .. f)); local src = fh:read("*a"); fh:close()
		src = src:gsub("%-%-[^\n]*", "") -- comments may mention them
		for _, bad in ipairs({ "ReloadUI", "QueryOwnedAuctions", "PostItem", "PostCommodity", "PlaceBid", "BuyMerchantItem",
			"UseContainerItem", "SendMail", "SendChatMessage", "CancelAuction", "StartAuction", "TakeInboxMoney", "RunMacro" }) do
			truthy(not src:find(bad, 1, true), f .. " uses " .. bad)
		end
	end
end)

test("v3 missing APIs degrade without errors", function()
	HasNewMail, GetLatestThreeSenders, C_AuctionHouse, GetMerchantNumItems, C_MerchantFrame, C_TooltipInfo = nil, nil, nil, nil, nil, nil
	GetNumBindings, HasAction, GetActionInfo, GetNumMacros, GetInboxInvoiceInfo = nil, nil, nil, nil, nil
	C_AddOns.GetNumAddOns = nil
	W.Boot(); settle()
	W.Fire("UPDATE_PENDING_MAIL"); W.Fire("AUCTION_HOUSE_SHOW"); W.Fire("MERCHANT_SHOW"); W.Fire("UPDATE_BINDINGS"); W.Advance(5)
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); W.Advance(2)
	eq(FS().errors or 0, 0, tostring(FS().lastError)); eq(C().snapshot.level, 23)
	eq(C().auctions, nil); eq(C().vendors, nil); eq(C().bindings, nil)
end)

local function bigWorld(scale)
	W.factions = {}
	for i = 1, scale.factions do
		if i % 10 == 1 then W.factions[#W.factions + 1] = { name = "Header " .. i, isHeader = true, factionID = 90000 + i } end
		W.factions[#W.factions + 1] = { name = "Faction number " .. i, factionID = 1000 + i, reaction = 4, currentStanding = i * 10, currentReactionThreshold = 0, nextReactionThreshold = 3000 }
	end
	W.achievements, W.achCats = {}, {}
	for c = 1, 30 do W.achCats[c] = 20000 + c; W.achCatInfo[20000 + c] = { "Category " .. c, -1 } end
	for i = 1, scale.achievements do
		local done = i % 3 == 0
		W.achievements[i] = { id = 70000 + i, cat = 20000 + (i % 30) + 1, name = "Legacy challenge with a long name " .. i, points = 10, done = done, mine = done,
			date = done and { 11, 1, 26 } or nil, legacy = 5,
			criteria = (not done) and { { "Defeat the thing number " .. i, i % 2 == 0, 1, 1 }, { "Collect 10 widgets", false, 3, 10 } } or nil }
	end
	W.stats = { [130] = {} }
	for i = 1, scale.stats do W.stats[130][i] = { tostring(i * 7), false, 80000 + i, "Statistic name " .. i } end
	W.zoneTree[1415] = {}
	for z = 1, scale.zones do
		local id = 3000 + z
		W.zoneTree[1415][z] = { mapID = id, name = "Zone " .. z }
		W.explored[id] = {}
		for k = 1, 12 do W.explored[id][k] = { file = id * 100 + k, rect = { k * 50, k * 50 + 40, 0, 40 }, area = id * 100 + k } ; W.areas[id * 100 + k] = "Area " .. z .. "-" .. k end
	end
	W.mounts, W.toys, W.pets = {}, {}, {}
	for i = 1, scale.collect do W.mounts[i] = { "Mount " .. i, 100 + i, true }; W.toys[50000 + i] = { "Toy " .. i, true }; W.pets["BattlePet-" .. i] = { 200 + i, nil, 1, "Pet " .. i } end
	W.completed = {}
	W.questCache = {}
	for q = 1, scale.quests do W.completed[q] = true; W.questCache[q] = "A quest title of average length " .. q end
end

test("v2 size bound: SavedVariables stays bounded at the caps", function()
	local base
	do
		W.Boot(); settle()
		base = #W.SerializeSV("ForeverScribeDB", ForeverScribeDB)
	end
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	bigWorld({ factions = 60, achievements = 800, stats = 150, zones = 80, collect = 40, quests = 900 })
	W.Boot(); settle(); W.Advance(30)
	local realistic = #W.SerializeSV("ForeverScribeDB", ForeverScribeDB)
	if os.getenv("FS_SIZE_DETAIL") then
		for k, v in pairs(C()) do io.write(string.format("\n  %-14s %7d", k, #W.SerializeSV("x", v))) end
		for k, v in pairs(C().snapshot) do io.write(string.format("\n  snap.%-9s %7d", k, #W.SerializeSV("x", v))) end
	end
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	bigWorld({ factions = 1000, achievements = 6000, stats = 2000, zones = 400, collect = 3000, quests = 5000 })
	W.Boot(); settle(); W.Advance(60) -- quest-title backfill is paced at 150/s
	local c = C()
	eq(c.reputation.count, 400, "faction cap"); eq(c.achievements.total, 1500, "achievement cap"); eq(c.statistics.count, 500)
	local zones = 0; for _ in pairs(c.explored.zones) do zones = zones + 1 end
	eq(zones, 250, "zone cap"); eq(c.collections.numMounts, 1000)
	local qt = 0; for _ in pairs(c.questTitles) do qt = qt + 1 end
	eq(qt, 3000, "quest title cap")
	local worst = #W.SerializeSV("ForeverScribeDB", ForeverScribeDB)
	print(string.format("\nSV size: v0.1-shaped stub %d B; realistic v0.2 %d B; worst case at caps %d B", base, realistic, worst))
	local f = io.open((os.getenv("TMPDIR") or "/tmp") .. "/foreverscribe-size.txt", "w")
	if f then f:write(string.format("base=%d realistic=%d worst=%d\n", base, realistic, worst)); f:close() end
	truthy(realistic < 400 * 1024, "realistic size " .. realistic)
	truthy(worst < 2048 * 1024, "worst case size " .. worst)
end)


-- v0.12: one record per real character (names repeat on Forever) ---------------
local GUID_MAGE, GUID_ROGUE = "Player-9999-0000A1B2", "Player-9999-0000C3D4"

local function foreverChar(p) -- a Forever character: GUID, surname, empty realm name
	W.player.guid, W.player.surname, W.player.realm = p.guid, p.surname, ""
	if p.class then W.player.class, W.player.level = p.class, p.level end
end

test("v12 identity: GUID is the key; surname kept; an empty realm name is no realm", function()
	foreverChar({ guid = GUID_MAGE, surname = "Sparkwick" })
	W.Boot()
	eq(ForeverScribe.charKey, GUID_MAGE)
	local id = C().snapshot.identity
	eq(id.guid, GUID_MAGE); eq(id.surname, "Sparkwick"); eq(id.realm, nil, "\"\" is not a realm"); eq(id.realmID, 9999)
	eq(ForeverScribeCharDB.key, GUID_MAGE, "per-character file remembers the key")
	eq(ForeverScribeCharDB.identity.surname, "Sparkwick")
end)

test("v12 two characters with the same name never share a record", function()
	foreverChar({ guid = GUID_MAGE, surname = "Sparkwick" })
	W.Boot()
	W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24)
	W.Relog(false, { beforeBoot = function() foreverChar({ guid = GUID_ROGUE, surname = "Quickstep", class = "ROGUE", level = 9 }) end })
	eq(ForeverScribe.charKey, GUID_ROGUE)
	local mage, rogue = ForeverScribeDB.chars[GUID_MAGE], ForeverScribeDB.chars[GUID_ROGUE]
	eq(mage.snapshot.identity.class, "MAGE"); eq(mage.snapshot.level, 24)
	eq(rogue.snapshot.identity.class, "ROGUE"); eq(rogue.snapshot.level, 9); eq(rogue.snapshot.identity.name, "Pixelpop")
	eq(#rogue.events, 1, "only the rogue's SESSION_START")
	eq(ForeverScribeCharDB.key, GUID_ROGUE, "the rogue's own per-character file")
	-- back to the mage: same record again
	W.Relog(false, { beforeBoot = function() foreverChar({ guid = GUID_MAGE, surname = "Sparkwick", class = "MAGE", level = 24 }) end })
	eq(ForeverScribe.charKey, GUID_MAGE); eq(#C().sessions, 2)
end)

test("v12 GUID unreadable at login: the per-character file's key, never another character's record", function()
	foreverChar({ guid = GUID_MAGE, surname = "Sparkwick" })
	W.Boot()
	W.Relog(false, { beforeBoot = function() W.player.guid = nil end })
	eq(ForeverScribe.charKey, GUID_MAGE, "key from ForeverScribeCharDB")
	eq(C().snapshot.identity.guid, GUID_MAGE, "last good GUID kept")
	-- a brand-new character without a GUID: name + surname, not the bare first name
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	foreverChar({ surname = "Quickstep" })
	W.Boot()
	eq(ForeverScribe.charKey, "UnknownRealm:Pixelpop-Quickstep")
end)

test("v12 realm read empty at login, there later: filled in by the follow-up scan", function()
	foreverChar({ guid = GUID_MAGE, surname = "Sparkwick" })
	W.Boot()
	eq(C().snapshot.identity.realm, nil)
	W.player.realm = "Forever-Test"
	W.Advance(31) -- second ScanAll ~30 s after login
	eq(C().snapshot.identity.realm, "Forever-Test")
	eq(ForeverScribe.charKey, GUID_MAGE, "the key doesn't change")
	-- and an empty read later never wipes it
	W.player.realm = ""
	ForeverScribe.SnapshotFull()
	eq(C().snapshot.identity.realm, "Forever-Test")
end)

test("v12 an older merged record is left as it is (the companion splits it)", function()
	W.Boot() -- pre-0.12-style key: no GUID
	local old = ForeverScribe.charKey
	eq(old, "Forever-Test:Pixelpop")
	W.Relog(false, { beforeBoot = function() foreverChar({ guid = GUID_MAGE, surname = "Sparkwick" }); ForeverScribeCharDB = nil end })
	eq(ForeverScribe.charKey, GUID_MAGE)
	truthy(ForeverScribeDB.chars[old] and #ForeverScribeDB.chars[old].events == 1, "old record kept, untouched")
end)

-- v0.12: Goonberg Terminal's prices exported for the agent ----------------------
local GB = ForeverScribe -- (re-read after each boot)
local function goonMarket(n, opts)
	opts = opts or {}
	W.Goonberg()
	local T = GoonbergTerminal
	local realm = { items = {}, watch = { [70001] = true }, lastScan = W.time - 3600 }
	local pack = {}
	for i = 1, n do
		local id = 50000 + i
		W.gb.price[id] = 1000 + i
		W.gb.value[id] = 900 + i
		pack[id] = "x"
	end
	W.gb.price[70001] = 5000; W.gb.value[70001] = 4000 -- only on the watch list
	W.gb.price[2589], W.gb.value[2589] = 12, 10 -- your own scan of Linen Cloth (in the stub's bags)
	realm.items[2589] = { mkt = 12, qty = 300 }
	W.gb.qty = { [2589] = 300 }
	for i = 1, n do W.gb.qty[50000 + i] = i end
	T.realmKey = "US PvP - Alliance"
	T.Pack = { market = "US PvP - Alliance", Items = function(self, r) if opts.noPack then error("internals changed") end return pack end,
		Time = function(self, r) return W.time - 7200 end }
	T.Realm = function(self) if opts.noRealm then error("no realm") end return realm end
	T.Item = function(self, id) local q = W.gb.qty[id]; if q then return { qty = q } end end
	return T, realm
end
local function lc() return W.chat[#W.chat] or "" end
local function exportOf() return ForeverScribeDB.goonberg and ForeverScribeDB.goonberg.markets["US PvP - Alliance"] end
local function exported(m)
	local out = {}
	for _, ch in ipairs(m.chunks) do
		for ent in ch:gmatch("[^;]+") do
			local id, p, u, q = ent:match("^(%d+),(%d+),(%d*),(%d*)$")
			truthy(id, "entry format " .. ent)
			out[tonumber(id)] = { tonumber(p), tonumber(u), tonumber(q) }
		end
	end
	return out
end

test("v12 goonberg export is off by default: nothing saved, no Goonberg calls", function()
	goonMarket(20)
	local calls = 0
	local p = GoonbergTerminal.Price
	GoonbergTerminal.Price = function(...) calls = calls + 1; return p(...) end
	W.Boot(); W.Advance(700)
	eq(ForeverScribeDB.goonberg, nil); eq(calls, 0)
	eq(ForeverScribe.Options.Get("FOREVERSCRIBE_GOONBERG"), false)
end)

test("v12 goonberg export on: whole market saved in chunks after the first minute, priced by Goonberg", function()
	goonMarket(30)
	W.Boot()
	ForeverScribe.Slash("goonberg on")
	eq(ForeverScribeDB.settings.goonbergexport, "on")
	W.Advance(70)
	local m = exportOf()
	truthy(m, "exported")
	eq(m.label, "US PvP - Alliance"); truthy(m.packAt and m.packAt > 0 and m.scanAt and m.exportedAt, "data times")
	eq(m.full, true); eq(m.by, ForeverScribe.charKey); eq(m.cut, 0.05)
	local e = exported(m)
	eq(e[50001][1], 1001); eq(e[50001][2], 901); eq(e[50001][3], 1)
	eq(e[2589][1], 12, "own scans"); eq(e[2589][3], 300)
	eq(e[70001][1], 5000, "watch list")
	eq(m.n, 32)
	truthy((ForeverScribe.errors or 0) == 0, "no errors: " .. tostring(ForeverScribe.lastError))
	ForeverScribe.Slash("goonberg")
	truthy(lc():find("32 items", 1, true), lc())
end)

test("v12 goonberg export: Goonberg not loaded -> nothing saved, status says so", function()
	W.Boot()
	ForeverScribe.Slash("goonberg on"); W.Advance(700)
	eq(ForeverScribeDB.goonberg, nil)
	ForeverScribe.Slash("goonberg status")
	truthy(lc():find("isn't loaded", 1, true), lc())
	-- the global without the addon loaded counts as not loaded
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	W.Goonberg({ loaded = false }); W.Boot(); ForeverScribe.Slash("goonberg on"); W.Advance(700)
	eq(ForeverScribeDB.goonberg, nil)
end)

test("v12 goonberg export: a raising Price/ValuePrice/Item or private lists means no price, never an error", function()
	goonMarket(10, { noPack = true })
	W.gb.fail.ValuePrice = true
	GoonbergTerminal.Item = function() error("Item broke") end
	local p = GoonbergTerminal.Price
	GoonbergTerminal.Price = function(self, id) if id == 2589 then error("Price broke") end return p(self, id) end
	W.Boot(); ForeverScribe.Slash("goonberg on"); W.Advance(70)
	local m = exportOf()
	truthy(m, "exported what it could")
	eq(m.full, false, "pack list unreadable: not the whole market")
	local e = exported(m)
	eq(e[2589], nil, "raising Price = no price"); eq(e[70001][1], 5000); eq(e[70001][2], nil, "raising ValuePrice = no usual")
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
	-- Realm() itself raising: still no error, still the items that matter
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	goonMarket(5, { noRealm = true }); W.gb.price[2589] = 11
	W.Boot(); ForeverScribe.Slash("goonberg on"); W.Advance(70)
	m = exportOf(); truthy(m); eq(exported(m)[2589][1], 11, "bag item priced"); eq(ForeverScribe.errors or 0, 0)
end)

test("v12 goonberg export: spread over frames, paused in combat, at most every 10 min, logout keeps the last one", function()
	goonMarket(1000)
	W.Boot(); ForeverScribe.Slash("goonberg on")
	local G = ForeverScribe.GoonbergExport
	W.combat = true
	W.Advance(70)
	eq(exportOf(), nil, "nothing while in combat")
	W.combat = false
	W.Advance(10)
	local m = exportOf(); truthy(m, "exported after combat")
	truthy(G.last.frames >= math.ceil(1002 / G.BATCH), "spread over frames: " .. tostring(G.last.frames))
	local first = m.exportedAt
	W.gb.price[50001] = 7777
	W.Fire("AUCTION_HOUSE_CLOSED"); W.Advance(60)
	eq(exportOf().exportedAt, first, "not again within 10 minutes")
	W.Advance(600)
	truthy(exportOf().exportedAt > first, "the next one after 10 minutes"); eq(exported(exportOf())[50001][1], 7777)
	-- logout mid-export: the last complete export stays
	local before = exportOf()
	ForeverScribe.Slash("goonberg now")
	W.Fire("PLAYER_LEAVING_WORLD"); W.Fire("PLAYER_LOGOUT"); W.Advance(5)
	eq(exportOf(), before, "half an export never replaces a full one")
	-- off stops it
	ForeverScribe.GoonbergExport.Set(false); eq(ForeverScribeDB.settings.goonbergexport, "off")
end)

test("v12 goonberg export: a market over the cap keeps the items that matter, then the most listed", function()
	goonMarket(300)
	local G
	W.Boot(); G = ForeverScribe.GoonbergExport
	G.MAX_ITEMS, G.CHUNK = 50, 7
	ForeverScribe.Slash("goonberg on"); W.Advance(70)
	local m = exportOf()
	eq(m.n, 50); eq(m.total, 302); eq(m.full, false)
	eq(#m.chunks, math.ceil(50 / 7), "chunked")
	local e = exported(m)
	truthy(e[2589] and e[70001], "bag item and watch list kept")
	truthy(e[50300] and e[50253] and not e[50001], "then by quantity listed")
end)

test("v12 goonberg export: installer default (--goonberg) turns it on until the player turns it off", function()
	goonMarket(3)
	W.Boot()
	ForeverScribe_Defaults = { saveReminderMinutes = 0, goonbergExport = true } -- what install.sh --goonberg writes
	W.Advance(70)
	truthy(exportOf(), "on from Defaults.lua")
	ForeverScribe.Slash("goonberg off"); eq(ForeverScribe.GoonbergExport.Enabled(), false)
	ForeverScribe_Defaults = nil
end)

test("v12 goonberg export size: a whole Forever market (~7,500 items)", function()
	goonMarket(7500)
	for i = 1, 7500 do local id = 50000 + i; W.gb.price[id] = 15000 + i * 37; W.gb.value[id] = 14000 + i * 31; W.gb.qty[id] = i % 400 end
	W.Boot(); ForeverScribe.Slash("goonberg on"); W.Advance(70)
	local m = exportOf()
	eq(m.n, 7502)
	local bytes = #W.SerializeSV("x", ForeverScribeDB.goonberg)
	print(string.format("\nGoonberg export: %d items, %d chunks, %.0f KB in SavedVariables, %d frames", m.n, #m.chunks, bytes / 1024, ForeverScribe.GoonbergExport.last.frames))
	local f = io.open((os.getenv("TMPDIR") or "/tmp") .. "/foreverscribe-goonberg-size.txt", "w")
	if f then f:write(string.format("items=%d bytes=%d\n", m.n, bytes)); f:close() end
	truthy(bytes < 400 * 1024, "export size " .. bytes)
end)

test("v12 goonberg source: only Goonberg's global, in pcall; no network, chat or Blizzard frames", function()
	local src = assert(io.open(ROOT .. "addon/ForeverScribe/Goonberg.lua")):read("*a"):gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "SendChatMessage", "SendAddonMessage", "C_ChatInfo", "ReloadUI", "hooksecurefunc", "HookScript",
		"EventRegistry", "C_AuctionHouse", "LoadAddOn" }) do
		truthy(not src:find(bad, 1, true), "Goonberg.lua must not use " .. bad)
	end
end)

-- Fixture generation for the Python companion tests --------------------------
-- v0.4 waypoints -------------------------------------------------------------
local function lastChat() return W.chat[#W.chat] or "" end
local function near(a, b, msg) if math.abs(a - b) > 1e-9 then error((msg or "") .. " expected " .. b .. " got " .. tostring(a), 2) end end

test("way: native pin + arrow from x y zone title, case kept", function()
	W.Boot()
	ForeverScribe.Slash("way 52.8 44.8 Stormwind City Shaina Fuller")
	eq(W.waypoint.map, 1453, "zone resolved to the zone, not the same-named micro map"); near(W.waypoint.x, 0.528); near(W.waypoint.y, 0.448)
	eq(W.superTracked, true, "arrow on")
	truthy(lastChat():find("Stormwind City 52.8, 44.8 (Shaina Fuller)", 1, true), lastChat())
	eq(FS and 0 or 0, 0); eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("way: /fs alias, map id, TomTom order, #id, comma coords, current map", function()
	W.Boot()
	eq(SLASH_FOREVERSCRIBE3, "/fs")
	SlashCmdList.FOREVERSCRIBE("way 42.1 65.3 1429 Marshal Dughan"); eq(W.waypoint.map, 1429); near(W.waypoint.x, 0.421)
	SlashCmdList.FOREVERSCRIBE("way Elwynn Forest 30 40 Goldshire"); eq(W.waypoint.map, 1429); near(W.waypoint.y, 0.40)
	SlashCmdList.FOREVERSCRIBE("way #1437 10.5 20.5"); eq(W.waypoint.map, 1437)
	SlashCmdList.FOREVERSCRIBE("way 1436 50 60"); eq(W.waypoint.map, 1436, "bare map id first")
	SlashCmdList.FOREVERSCRIBE("way 45,5 61,5 barrens"); eq(W.waypoint.map, 1413, "prefix + decimal commas"); near(W.waypoint.x, 0.455)
	SlashCmdList.FOREVERSCRIBE("way 45.2, 61.8 wetl"); eq(W.waypoint.map, 1437); near(W.waypoint.y, 0.618)
	SlashCmdList.FOREVERSCRIBE("way 12 34"); eq(W.waypoint.map, 1432, "no zone: the player's map")
	SlashCmdList.FOREVERSCRIBE("WAY 12 34 Loch Modan"); eq(W.waypoint.map, 1432)
end)

test("way: validation refuses bad input and sets nothing", function()
	W.Boot()
	for _, bad in ipairs({ "way 101 20 Elwynn Forest", "way -5 20 Elwynn Forest", "way abc def", "way 50", "way Narnia 10 10", "way 10 10 1" }) do
		W.waypoint = nil
		ForeverScribe.Slash(bad)
		if bad ~= "way 10 10 1" then eq(W.waypoint, nil, bad) end
	end
	W.waypoint = nil
	ForeverScribe.Slash("way stormwind 10 10"); eq(W.waypoint.map, 1453, "unique prefix wins")
	W.waypoint = nil
	ForeverScribe.Slash("way Stormw 10 10"); eq(W.waypoint.map, 1453)
	W.noPins[1458] = true; W.waypoint = nil
	ForeverScribe.Slash("way 50 50 Undercity"); eq(W.waypoint, nil, "map without pins"); truthy(lastChat():find("does not take map pins", 1, true))
	W.pinRule = true
	ForeverScribe.Slash("way 50 50 Elwynn Forest"); eq(W.waypoint, nil, "game rule off"); truthy(lastChat():find("turned off", 1, true), lastChat())
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("way: clear, help, status of arrow addons", function()
	W.Boot()
	ForeverScribe.Slash("way 50 50 Westfall"); truthy(W.waypoint)
	ForeverScribe.Slash("way clear"); eq(W.waypoint, nil); eq(W.superTracked, false)
	ForeverScribe.Slash("way"); truthy(lastChat():find("game's own arrow", 1, true), lastChat())
end)

test("way: Polestar loaded -> its Nav API arrow, game pin kept without a second arrow", function()
	W.Boot(); W.FakePolestar()
	ForeverScribe.Slash("way 52.8 44.8 Stormwind City Shaina Fuller")
	local t = W.polestar.target
	eq(t.owner, "ForeverScribe"); eq(t.map, 1453); near(t.x, 0.528); near(t.y, 0.448); eq(t.title, "Shaina Fuller")
	eq(W.waypoint.map, 1453, "map pin still set"); eq(W.superTracked, false, "one arrow: Polestar's")
	truthy(lastChat():find("arrow: Polestar", 1, true), lastChat())
	ForeverScribe.Slash("way clear"); eq(W.polestar.target, nil, "Polestar target released")
	-- a Polestar table without the loaded addon (or a different API version) is ignored
	W.loadedByName.Polestar = false
	ForeverScribe.Slash("way 10 10 Westfall"); eq(W.polestar.target, nil); eq(W.superTracked, true)
	W.loadedByName.Polestar = true; Polestar.Nav.API.version = 2
	ForeverScribe.Slash("way 10 10 Westfall"); eq(W.polestar.target, nil, "unknown API version not called")
end)

test("way: TomTom loaded -> one TomTom waypoint, replaced each time; native mode skips it", function()
	W.Boot(); W.FakeTomTom()
	ForeverScribe.Slash("way 30 40 Elwynn Forest Goldshire")
	eq(W.TomTomCount(), 1); local uid = next(W.tomtom.list)
	eq(uid[1], 1429); near(uid[2], 0.30); near(uid[3], 0.40); eq(uid.title, "Goldshire"); eq(uid.from, "ForeverScribe")
	ForeverScribe.Slash("way 31 41 Elwynn Forest"); eq(W.TomTomCount(), 1, "previous ForeverScribe waypoint removed")
	eq(W.superTracked, false)
	ForeverScribe.Slash("way addon native"); eq(ForeverScribeDB.settings.wayAddon, "native")
	ForeverScribe.Slash("way 32 42 Elwynn Forest"); eq(W.tomtom.n, 2, "native mode: TomTom not called"); eq(W.superTracked, true)
	ForeverScribe.Slash("way addon auto"); eq(ForeverScribeDB.settings.wayAddon, nil)
	-- Polestar's TomTom stand-in (global without the TomTom addon loaded) is not treated as TomTom
	W.loadedByName.TomTom = false
	ForeverScribe.Slash("way 33 43 Elwynn Forest"); eq(W.tomtom.n, 2)
end)

test("way: missing APIs degrade to a message, never an error", function()
	W.Boot()
	C_SuperTrack, UiMapPoint, C_Map.GetMapChildrenInfo, C_Map.CanSetUserWaypointOnMap = nil, nil, nil, nil
	ForeverScribe.Way = ForeverScribe.Way -- module already loaded
	ForeverScribe.Slash("way 50 50 1429")
	eq(W.waypoint.map, 1429, "falls back to a plain UiMapPoint table")
	C_Map.SetUserWaypoint = nil
	ForeverScribe.Slash("way 50 50 1429"); truthy(lastChat():find("could not set", 1, true), lastChat())
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("way: source makes no protected or movement calls", function()
	local fh = assert(io.open(ROOT .. "addon/ForeverScribe/Waypoint.lua")); local src = fh:read("*a"); fh:close()
	src = src:gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "MoveForward", "TurnLeft", "InteractUnit", "CastSpell", "RunScript", "loadstring", "TargetUnit",
		"SetCVar", "ClickPosition", "CameraOrSelectOrMove", "SendChatMessage", "ReloadUI" }) do
		truthy(not src:find(bad, 1, true), "Waypoint.lua uses " .. bad)
	end
end)


-- v0.5 NPC sightings --------------------------------------------------------
local function npcs() return C().npcs or {} end
local function nkeys() local n = 0 for _ in pairs(npcs()) do n = n + 1 end return n end
local function talk(ev, guid, name, x, y, extra)
	W.zone.x, W.zone.y = x or W.zone.x, y or W.zone.y
	W.units.npc = { guid = guid, name = name, sub = extra and extra.sub, player = extra and extra.player }
	W.Fire(ev, extra and extra.arg)
	W.units.npc = nil
end
local SHAINA = "Creature-0-5250-0-12-2327-00004A3F1C"

test("npcs: gossip records id, name, subtitle, map and the player's spot", function()
	W.Boot()
	W.zone.zone, W.zone.subzone, W.zone.mapID = "Stormwind City", "Cathedral Square", 1453
	talk("GOSSIP_SHOW", SHAINA, "Shaina Fuller", 0.528, 0.448, { sub = "First Aid Trainer" })
	local e = npcs()["2327:1453"]
	truthy(e, "sighting stored under npcID:mapID")
	eq(e.id, 2327); eq(e.name, "Shaina Fuller"); eq(e.sub, "First Aid Trainer"); eq(e.map, 1453)
	near(e.x, 52.8); near(e.y, 44.8); eq(e.n, 1); eq(e.kind, "gossip"); eq(e.zone, "Stormwind City"); eq(e.subzone, "Cathedral Square")
	eq(e.r, 5)
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("npcs: one conversation counts once; a later visit within 5 yd merges; a far spot is its own", function()
	W.Boot()
	W.zone.mapID = 1453
	talk("GOSSIP_SHOW", SHAINA, "Shaina Fuller", 0.528, 0.448)
	talk("TRAINER_SHOW", SHAINA, "Shaina Fuller", 0.5281, 0.4481) -- same conversation, next window
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 7) -- (no npc unit any more: ignored)
	local e = npcs()["2327:1453"]
	eq(e.n, 1, "several windows of one conversation")
	W.Advance(120)
	talk("GOSSIP_SHOW", SHAINA, "Shaina Fuller", 0.5300, 0.4500) -- ~4 yd away (1737 x 1158 yd map)
	eq(#e.spots, 1); eq(e.n, 2); truthy(e.x > 52.8 and e.x < 53.0, "running mean " .. e.x)
	W.Advance(120)
	talk("GOSSIP_SHOW", SHAINA, "Shaina Fuller", 0.60, 0.50)
	eq(#e.spots, 2, "far spot kept separately"); eq(e.n, 3)
	near(e.x, e.spots[1].x, "best spot = most sightings")
	eq(nkeys(), 1)
end)

test("npcs: secret GUIDs, players, pets and objects are never stored", function()
	W.Boot()
	talk("GOSSIP_SHOW", W.Secret(), "Hidden")
	talk("GOSSIP_SHOW", "Player-5250-0A1B2C3D", "Someone", nil, nil, { player = true })
	talk("GOSSIP_SHOW", "Player-5250-0A1B2C3D", "Someone")
	talk("GOSSIP_SHOW", "Pet-0-5250-0-12-416-0100000001", "Imp")
	W.units.target = { guid = "Creature-0-1-0-1-31216-00000001", name = "Mirror Image", sub = "Someone's Minion", friend = true, dist = 3, controlled = true }
	W.Fire("PLAYER_TARGET_CHANGED"); W.units.target = nil
	talk("GOSSIP_SHOW", "GameObject-0-5250-0-12-1731-0000000001", "Copper Vein")
	eq(nkeys(), 0)
	truthy(ForeverScribe.Npcs.skipped.secret >= 1, "secret counted")
	eq(ForeverScribe.Npcs.ParseGUID("Creature-0-1-0-1-2327-00000000"), 2327)
	eq(ForeverScribe.Npcs.ParseGUID("Vehicle-0-1-0-1-2327-00000000"), nil)
	W.zone.x = nil -- no position (instance): skip
	talk("GOSSIP_SHOW", SHAINA, "Shaina Fuller")
	eq(nkeys(), 0, "no position, no sighting")
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("npcs: secret name or position values are dropped", function()
	W.Boot()
	W.units.npc = { guid = SHAINA, name = W.Secret() }
	W.Fire("MERCHANT_SHOW")
	local e = npcs()["2327:1432"]
	truthy(e, "id and spot are enough"); eq(e.name, nil)
	W.units.npc = nil
	local pos = C_Map.GetPlayerMapPosition
	C_Map.GetPlayerMapPosition = function() return { x = W.Secret(), y = W.Secret() } end
	W.units.npc = { guid = "Creature-0-1-0-1-240-00000000", name = "Marshal Dughan" }
	W.Fire("QUEST_DETAIL")
	C_Map.GetPlayerMapPosition = pos
	eq(npcs()["240:1432"], nil, "secret position: skipped")
	-- the whole record survives a /reload as plain SavedVariables data
	W.Relog(true)
	truthy(C().npcs["2327:1432"], "kept across /reload")
end)

test("npcs: every NPC window event and the interaction manager record", function()
	W.Boot()
	local evs = { "GOSSIP_SHOW", "MERCHANT_SHOW", "TRAINER_SHOW", "QUEST_DETAIL", "QUEST_GREETING", "QUEST_PROGRESS",
		"QUEST_COMPLETE", "TAXIMAP_OPENED", "BANKFRAME_OPENED", "AUCTION_HOUSE_SHOW" }
	for i, ev in ipairs(evs) do talk(ev, "Creature-0-1-0-1-" .. (1000 + i) .. "-00000000", "N" .. i) end
	talk("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "Creature-0-1-0-1-2000-00000000", "Innkeeper", nil, nil, { arg = 20 })
	talk("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "Creature-0-1-0-1-2001-00000000", "Mailbox?", nil, nil, { arg = 17 })
	eq(nkeys(), #evs + 1, "mail interaction ignored")
	eq(npcs()["1008:1432"].kind, "flightmaster"); eq(npcs()["2000:1432"].kind, "innkeeper")
	local reg = W.Registered()
	for _, ev in ipairs(evs) do truthy(reg[ev], ev .. " registered") end
	truthy(reg.PLAYER_TARGET_CHANGED)
end)

test("npcs: friendly NPC targeted within 10 yd, out of combat; never far, hostile, players or secret ranges", function()
	W.Boot()
	local function target(u) W.units.target = u; W.Fire("PLAYER_TARGET_CHANGED"); W.units.target = nil end
	target({ guid = "Creature-0-1-0-1-300-00000000", name = "Guard", friend = true, dist = 30 })
	target({ guid = "Creature-0-1-0-1-301-00000000", name = "Wolf", friend = false, dist = 5 })
	target({ guid = "Player-1-00000001", name = "Ally", friend = true, player = true, dist = 5 })
	target({ guid = "Creature-0-1-0-1-302-00000000", name = "Guard", friend = true, secretDist = true })
	W.combat = true
	target({ guid = "Creature-0-1-0-1-303-00000000", name = "Guard", friend = true, dist = 5 })
	W.combat = false
	eq(nkeys(), 0)
	target({ guid = "Creature-0-1-0-1-304-00000000", name = "Guard", friend = true, dist = 5 })
	eq(npcs()["304:1432"].kind, "target"); eq(npcs()["304:1432"].r, 10)
	-- a later window conversation upgrades the kind and radius
	W.Advance(60)
	talk("GOSSIP_SHOW", "Creature-0-1-0-1-304-00000000", "Guard")
	eq(npcs()["304:1432"].kind, "gossip"); eq(npcs()["304:1432"].r, 5)
	ForeverScribe.Slash("npcs target off")
	target({ guid = "Creature-0-1-0-1-305-00000000", name = "Guard", friend = true, dist = 5 })
	eq(npcs()["305:1432"], nil, "targeting off")
	truthy(lastChat():find("1 NPC sightings", 1, true), lastChat())
end)

test("npcs: the table is capped, oldest sightings dropped; spots per NPC capped", function()
	W.Boot()
	local N = ForeverScribe.Npcs
	local store = {}
	local flat = function() return 0 end
	for i = 1, 30 do N.Merge(store, { id = i, map = 1, x = 1, y = 1, kind = "gossip" }, 1000 + i, flat) end
	eq(N.Trim(store, 20), 10); truthy(store[30 .. ":1"] and not store["1:1"], "newest kept")
	local far = function(_, x1, y1, x2, y2) return math.abs(x1 - x2) * 100 end
	for i = 1, 8 do N.Merge(store, { id = 99, map = 1, x = i * 10, y = 1, kind = "gossip" }, 5000 + i * 60, far) end
	eq(#store["99:1"].spots, N.MAX_SPOTS); eq(store["99:1"].n, 8)
end)

-- v0.5 routes ---------------------------------------------------------------
local function slotDir()
	local d = os.tmpname() .. "_slots"
	os.remove(d:gsub("_slots$", ""))
	for i = 1, 10 do os.execute(string.format("mkdir -p '%s/ForeverScribe_Route%02d'", d, i)) end
	return d
end
local function writeSlots(d, body, only)
	for i = 1, 10 do
		if not only or only == i then
			local f = assert(io.open(string.format("%s/ForeverScribe_Route%02d/Route.lua", d, i), "w")); f:write(body); f:close()
		end
	end
end
local function routeLua(rev, stops)
	local out = { "-- ForeverScribe route (written by the companion; data only). rev=" .. rev, "ForeverScribe_RouteData = {",
		"v = 1,", 'rev = "' .. rev .. '",', 'name = "Errands",', "created = 1763250000,", "stops = {" }
	for _, s in ipairs(stops) do
		out[#out + 1] = string.format('{ map = %d, x = %s, y = %s, r = %d, title = "%s" },', s[1], s[2], s[3], s[5] or 15, s[4])
	end
	out[#out + 1] = "},"; out[#out + 1] = "}"
	return table.concat(out, "\n") .. "\n"
end
local STOPS = { { 1453, 52.8, 44.8, "Shaina Fuller" }, { 1453, 60, 50, "Bank" }, { 1453, 40, 70, "Flight master" } }

test("route: /fs go with nothing written says so; the empty slot is used up", function()
	local d = slotDir(); W.slotDir = d
	writeSlots(d, "-- empty\nForeverScribe_RouteData = nil\n")
	W.Boot()
	ForeverScribe.Slash("go")
	truthy(lastChat():find("route file is empty", 1, true), lastChat())
	eq(W.slotsLoaded.ForeverScribe_Route01, true)
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("route: a rewritten slot loads in-session; stops advance on arrival, /fs next, done clears", function()
	local d = slotDir(); W.slotDir = d
	writeSlots(d, "ForeverScribe_RouteData = nil\n")
	W.Boot()
	W.zone.mapID, W.zone.x, W.zone.y = 1453, 0.10, 0.10
	ForeverScribe.Slash("go") -- slot 1: empty
	writeSlots(d, routeLua("r1", STOPS)) -- the companion writes while the game runs
	ForeverScribe.Slash("go") -- slot 2 reads the new file
	local r = ForeverScribeDB.route
	truthy(r and r.rev == "r1", "route stored in SavedVariables"); eq(#r.stops, 3); eq(r.i, 1)
	eq(W.waypoint.map, 1453); near(W.waypoint.x, 0.528); eq(W.superTracked, true)
	eq(W.ActiveTickers(), 1, "one distance ticker")
	W.Advance(3); eq(r.i, 1, "far away: still stop 1")
	W.zone.x, W.zone.y = 0.5285, 0.4485 -- ~1 yd from stop 1
	W.Advance(1.5)
	eq(r.i, 2, "arrived at stop 1 -> stop 2"); near(W.waypoint.x, 0.60)
	ForeverScribe.Slash("next"); eq(r.i, 3); near(W.waypoint.y, 0.70)
	ForeverScribe.Slash("back"); eq(r.i, 2); ForeverScribe.Slash("next")
	W.zone.x, W.zone.y = 0.40, 0.70
	W.Advance(1.5)
	truthy(r.done, "last stop reached"); eq(W.waypoint, nil, "pin cleared"); eq(W.ActiveTickers(), 0, "ticker stopped")
	truthy(table.concat(W.chat, "\n"):find("route Errands done", 1, true))
	ForeverScribe.Slash("route")
	truthy(lastChat():find("x 3. Flight master", 1, true), lastChat())
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("route: same rev keeps progress; slots run out until /reload; progress survives /reload", function()
	local d = slotDir(); W.slotDir = d
	writeSlots(d, routeLua("r2", STOPS))
	W.Boot()
	W.zone.mapID, W.zone.x, W.zone.y = 1453, 0.10, 0.10
	ForeverScribe.Slash("go"); ForeverScribe.Slash("next")
	eq(ForeverScribeDB.route.i, 2)
	ForeverScribe.Slash("go")
	truthy(lastChat():find("stop 2/3", 1, true) or table.concat(W.chat, "\n"):find("same route as before; stop 2/3", 1, true))
	eq(ForeverScribeDB.route.i, 2, "same route: progress kept")
	ForeverScribe.Slash("go") -- slot 3
	ForeverScribe.Slash("go")
	truthy(table.concat(W.chat, "\n"):find("all 3 route slots were used this session; /reload frees them", 1, true))
	eq(ForeverScribeDB.route.i, 2)
	W.Relog(true)
	eq(ForeverScribeDB.route.i, 2, "saved across /reload")
	W.Advance(5)
	eq(W.waypoint and W.waypoint.map, 1453, "current stop back on the map after /reload"); near(W.waypoint.x, 0.60)
	writeSlots(d, routeLua("r3", { { 1429, 42.2, 65.8, "Marshal Dughan" } }))
	ForeverScribe.Slash("go")
	eq(ForeverScribeDB.route.rev, "r3", "slots free again after /reload"); eq(ForeverScribeDB.route.i, 1)
	ForeverScribe.Slash("route clear"); eq(ForeverScribeDB.route, nil); eq(W.waypoint, nil)
end)

test("route: bad data, missing slots and other maps", function()
	local d = slotDir(); W.slotDir = d
	writeSlots(d, routeLua("bad", { { 1453, 150, 20, "Nowhere" } }))
	W.Boot()
	ForeverScribe.Slash("go")
	truthy(lastChat():find("stop 1 is not a valid map position", 1, true), lastChat())
	eq(ForeverScribeDB.route, nil)
	local R = ForeverScribe.Route
	eq(R.Validate({ v = 2, rev = "x", stops = {} }), nil)
	eq(R.Validate({ v = 1, rev = "x y", stops = { { map = 1, x = 1, y = 1 } } }), nil, "rev charset")
	local ok = R.Validate({ v = 1, rev = "x", name = 'a|cffff0000"b', stops = { { map = 1453, x = 1, y = 2, r = 1, title = "T|r" } } })
	eq(ok.name, "acffff0000b"); eq(ok.stops[1].r, 3); eq(ok.stops[1].title, "Tr")
	-- player on another map: no distance, no advance
	writeSlots(d, routeLua("r4", { { 1429, 50, 50, "Goldshire" }, { 1429, 10, 10, "B" } }))
	W.zone.mapID, W.zone.strictMap = 1453, true
	ForeverScribe.Slash("go")
	W.Advance(5); eq(ForeverScribeDB.route.i, 1)
	W.zone.posOn = { [1429] = { 0.5, 0.5 } }
	W.Advance(1.5); eq(ForeverScribeDB.route.i, 2, "arrives via the stop's own map position")
	-- slots not installed
	W.slotCount = 0
	W.Relog(true)
	ForeverScribe.Slash("go")
	truthy(table.concat(W.chat, "\n"):find("route slots are missing or disabled", 1, true))
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("route + npcs: read-only source (no input automation, reload, chat sends or protected calls)", function()
	for _, f in ipairs({ "Npcs.lua", "Route.lua", "Bindings.xml" }) do
		local src = assert(io.open(ROOT .. "addon/ForeverScribe/" .. f)):read("*a"):gsub("%-%-[^\n]*", "")
		for _, bad in ipairs({ "MoveForward", "TurnLeft", "InteractUnit", "CastSpell", "RunScript", "loadstring", "TargetUnit",
			"SetCVar", "ClickPosition", "CameraOrSelectOrMove", "SendChatMessage", "ReloadUI", "BuyMerchantItem", "PlaceBid" }) do
			truthy(not src:find(bad, 1, true), f .. " uses " .. bad)
		end
	end
	W.Boot(); eq(ForeverScribe.Route.SLOTS, 3)
	for i = 1, 10 do
		local n = string.format("ForeverScribe_Route%02d", i)
		local fh = io.open(ROOT .. "addon/" .. n .. "/" .. n .. ".toc")
		if i > 3 then truthy(not fh, n .. " is no longer shipped") else
		local toc = assert(fh):read("*a"); fh:close()
		truthy(toc:find("## LoadOnDemand: 1", 1, true) and toc:find("## Dependencies: ForeverScribe", 1, true), n)
		truthy(toc:find("## Interface: 16001", 1, true), n .. " interface")
		truthy(toc:find("## Title: ForeverScribe · Agent waypoints " .. i .. " of 3", 1, true), n .. " title")
		truthy(toc:find("## Group: ForeverScribe", 1, true), n .. " grouped under ForeverScribe")
		local body = assert(io.open(ROOT .. "addon/" .. n .. "/Route.lua")):read("*a")
		truthy(body:find("ForeverScribe_RouteData = nil", 1, true), n .. " ships empty")
		end
	end
end)



---------------------------------------------------------------------------
-- 0.11: no AH block in item tooltips any more (Goonberg Terminal shows AH prices); the price child addon is gone
---------------------------------------------------------------------------
local function FS() return ForeverScribe end
local function has(lines, s) for _, l in ipairs(lines) do if l == s then return true end end return false end
local function show(lines) return "\n  " .. table.concat(lines, "\n  ") end

test("v11 item tooltips: ForeverScribe adds nothing (no post-call, no hooks), and no price file is read", function()
	W.Boot()
	eq(FS().Tooltip, nil, "Tooltip.lua is gone")
	eq(#W.postCalls, 0, "no TooltipDataProcessor post-call registered")
	W.Hover(4305)
	eq(#W.TipText(), 0, "item tooltip untouched: " .. table.concat(W.TipText(), " / "))
	local toc = assert(io.open(ROOT .. "addon/ForeverScribe/ForeverScribe.toc")):read("*a")
	truthy(not toc:find("Tooltip.lua", 1, true) and not toc:find("ForeverScribe_Prices", 1, true), toc)
	eq(io.open(ROOT .. "addon/ForeverScribe_Prices/ForeverScribe_Prices.toc"), nil, "child addon removed")
	for _, f in ipairs({ "Core.lua", "Craft.lua", "Options.lua", "Minimap.lua" }) do
		local src = assert(io.open(ROOT .. "addon/ForeverScribe/" .. f)):read("*a")
		truthy(not src:find("ForeverScribe_PriceData", 1, true) and not src:find("FS.Tooltip", 1, true), f)
	end
	ForeverScribe.Slash("tooltip off"); ForeverScribe.Slash("prices")
	truthy(lastChat():find("craftprices on|off|debug", 1, true), "old commands just print the help: " .. lastChat())
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

-- v0.8: craft cost & profit in the profession window ------------------------------------------------------
local function panel() return W.PanelText() or {} end
local function openAt(rid)
	W.OpenProfessions(); W.SelectRecipe(rid); return panel()
end
local function box() return ForeverScribeCraftNumbers end

test("v8.2 selected recipe: cost, sells for, green profit with a small grey cut note, written into the detail pane", function()
	W.Goonberg(); W.Boot()
	local l = openAt(7892) -- Stylish Green Shirt: precomputed cost 27s 30c, sells 74s 90c
	local want = { "Cost to craft: 27s 30c", "Sells for: 74s 90c", "Profit: +43s 85c · after 5% AH cut" }
	eq(#l, #want, show(l))
	for i, w in ipairs(want) do eq(l[i], w, show(l)) end
	local f = box()
	eq(f.rows[1].label.font, "GameFontNormalSmall", "gold label like Blizzard's \"Reagents:\"")
	eq(f.rows[1].value.font, "GameFontHighlightSmall", "white value")
	eq(f.rows[3].note.font, "GameFontDisableSmall", "grey note")
	truthy(f.rows[1].value.text:find("|T", 1, true), "coin icons: " .. f.rows[1].value.text)
	truthy(f.rows[3].value.text:find("|cff4fd36b", 1, true), "profit is green: " .. f.rows[3].value.text)
	-- placed under Blizzard's reagent list, drawn just above the window, not parented to it
	local pt = f.points[1]
	eq(pt[1], "TOPLEFT"); eq(pt[2], ProfessionsFrame.CraftingPage.SchematicForm.Reagents); eq(pt[3], "BOTTOMLEFT")
	eq(f.strata, "HIGH", "one strata above the MEDIUM window so its art cannot cover the numbers")
	eq(GameTooltip.shown, false, "no tooltip panel any more")
	eq(rawget(_G, "ForeverScribeCraftTip"), nil, "the 0.8.0/0.8.1 tooltip panel is gone")
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v8.2 placement: 1 reagent and 8 reagents stay under the list and above Track Recipe; no room -> corner, never over reagents", function()
	W.Goonberg(); W.Boot()
	local function bottomOf(f) -- our block's bottom in the stub's screen units
		local pt = f.points[1]
		if pt[1] == "TOPLEFT" then return pt[2]:GetBottom() + pt[5] - f.n * 15 end
		return W.FORM_BOTTOM + pt[5]
	end
	local function check(n, what)
		W.SelectRecipe(7892, n)
		local l = panel(); eq(#l, 3, what .. show(l))
		local f = box()
		eq(f.points[1][2], ProfessionsFrame.CraftingPage.SchematicForm.Reagents, what .. ": under the reagents")
		truthy(bottomOf(f) >= W.FORM_BOTTOM + 37, what .. ": above the Track Recipe row (" .. bottomOf(f) .. ")")
	end
	W.OpenProfessions()
	check(1, "1 reagent"); check(6, "6 reagents"); check(8, "8 reagents")
	-- optional reagents shown: under those instead
	W.SelectRecipe(3915, 2, 2)
	eq(box().points[1][2], ProfessionsFrame.CraftingPage.SchematicForm.OptionalReagents, "under the optional reagents")
	-- a long description pushes the list down: bottom-left corner beside Track Recipe, without the grey note
	W.descExtra = 40
	W.SelectRecipe(7892, 8)
	local l = panel()
	eq(box().points[1][1], "BOTTOMLEFT"); eq(box().points[1][2], ProfessionsFrame.CraftingPage.SchematicForm)
	eq(l[3], "Profit: +43s 85c", "no note in the corner: " .. show(l))
	-- even less room: still shown in the corner (0.8.3: never silently hidden)
	W.descExtra = 80
	W.SelectRecipe(7892, 8)
	truthy(W.PanelText(), "corner when there is no room")
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v11 a loss is red and signed; the AH cut is Goonberg's own rate", function()
	W.Goonberg({ cut = 0.10, price = { [2996] = 85 } }) -- 10%: e.g. Goonberg pricing the neutral AH
	W.Boot()
	local l = openAt(3915)
	truthy(has(l, "Profit: -5c · after 10% AH cut"), show(l)) -- 100 - 10 cut - (85 + 10 vendor thread)
	truthy(box().rows[3].value.text:find("|cffff5e57", 1, true), "loss is red")
	-- a broken or silly CutRate falls back to 5%
	W.gb.fail.CutRate = true; W.SelectRecipe(7892)
	truthy(has(panel(), "Profit: +43s 85c · after 5% AH cut"), show(panel()))
end)

test("v8 a material with no price leaves out cost and profit (never a guess, no reason lines)", function()
	W.Goonberg({ value = { [253885] = 9000 } }); W.Boot()
	W.items[253885].bind = 0 -- even when the result could be sold
	local l = openAt(253886) -- Minor Mana Potion: no Goonberg price, no vendor
	eq(#l, 1, show(l)); eq(l[1], "Sells for: 90s", show(l))
end)

test("v8 bind-on-pickup product: cost only", function()
	W.Goonberg({ price = { [2455] = 67 }, value = { [253885] = 9000 } }); W.Boot()
	local l = openAt(253886) -- 8 x 62 + 2 x 100 (vendor thread) + 2 x 67
	eq(#l, 1, show(l)); eq(l[1], "Cost to craft: 8s 30c", show(l))
end)

test("v8.2 nothing computable: no block at all", function()
	W.Goonberg(); W.Boot()
	eq(#openAt(253886), 0)
	eq(box().shown, false)
end)

test("v8.2 no Shift breakdown: holding Shift changes nothing", function()
	W.Goonberg(); W.Boot(); W.shift = true
	W.bags[0][6] = { itemID = 2996, count = 3 }
	local l = openAt(3915)
	eq(#l, 3, show(l))
	for _, s in ipairs(l) do truthy(not s:find("each", 1, true) and not s:find("AH cut (", 1, true), show(l)) end
end)

test("v11 recipe, count and materials come from the client's schematic; vendor where cheaper", function()
	W.Goonberg({ price = { [6889] = 159 } }); W.Boot()
	W.trade.recipes[6413] = { name = "Herb Baked Egg", learned = true, output = 6888, qty = 1,
		reagents = { { itemID = 6889, qty = 1 }, { itemID = 2678, qty = 1 } } }
	local l = openAt(6413)
	truthy(has(l, "Cost to craft: 1s 61c"), show(l)) -- 159 egg + 2c vendor-only spice (shipped list price)
	truthy(has(l, "Sells for: 50c"), show(l)) -- ValuePrice 50, not the 52 market price
	truthy(has(l, "Profit: -1s 14c · after 5% AH cut"), show(l)) -- 50 - 3 (5% cut of 50c, half up) - 161
end)

test("v8.2 a craft that makes several says so", function()
	W.Goonberg(); W.Boot()
	W.trade.recipes[3915].qty = 5
	truthy(has(openAt(3915), "Sells for (makes 5): 5s"), show(panel()))
end)

test("v8 off hides the numbers; switching recipes and closing the window hide or redraw them", function()
	W.Goonberg(); W.Boot(); W.OpenProfessions()
	ForeverScribe.Slash("craftprices off")
	eq(ForeverScribeDB.settings.craftprices, "off")
	W.SelectRecipe(7892)
	eq(W.PanelText(), nil, "hidden when off")
	ForeverScribe.Slash("craftprices on"); W.SelectRecipe(7892)
	truthy(has(panel(), "Cost to craft: 27s 30c"), "back on")
	W.SelectRecipe(3915)
	truthy(has(panel(), "Cost to craft: 72c"), "redrawn for the new recipe: " .. show(panel()))
	W.CloseProfessions(); eq(W.PanelText(), nil, "closing the window hides the numbers")
end)

test("v8.2 dead/ghost: unloaded crafting page -> no numbers, a clear message, no errors, no recipe scan", function()
	W.Goonberg(); W.Boot()
	W.dead = true
	W.OpenProfessionsFailed()
	W.TickUpdates(0.5)
	eq(W.NoticeText(), nil, "not while the cast may still be landing")
	W.TickUpdates(0.5); W.TickUpdates(0.5); W.TickUpdates(0.5)
	eq(W.NoticeText(), "You can't use professions while dead. Resurrect, then open it again.")
	eq(W.PanelText(), nil, "no numbers")
	local n = ForeverScribeCraftNotice
	eq(n.points[1][1], "CENTER"); eq(n.points[1][2], ProfessionsFrame.CraftingPage, "centred in the empty page")
	eq(n.title.font, "GameFontNormalLarge"); eq(n.body.font, "GameFontHighlight")
	W.Advance(3)
	eq(C().recipes, nil, "no recipe scan (no profession opened)")
	-- resurrected while the message is up: tell them to reopen (we never cast or switch pages)
	W.dead = false; W.TickUpdates(1)
	eq(W.NoticeText(), "You're alive again. Close this window and open your profession again.")
	-- reopening alive loads the profession: message gone, numbers back
	W.CloseProfessions()
	eq(W.NoticeText(), nil, "closed with the window")
	W.OpenProfessions(); W.SelectRecipe(7892)
	eq(W.NoticeText(), nil); truthy(has(panel(), "Profit: +43s 85c · after 5% AH cut"), show(panel()))
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v8.2 dead after an earlier session: the form's stale recipe never brings back numbers on the empty page", function()
	W.Goonberg(); W.Boot()
	W.OpenProfessions(); W.SelectRecipe(7892)
	truthy(has(panel(), "Cost to craft: 27s 30c"), show(panel()))
	W.CloseProfessions()
	W.dead = true; W.OpenProfessionsFailed()
	eq(ProfessionsFrame.CraftingPage.SchematicForm:GetRecipeInfo().recipeID, 7892, "stub: stale recipe kept")
	eq(W.PanelText(), nil, "no numbers while nothing loaded")
	W.TickUpdates(2)
	eq(W.NoticeText(), "You can't use professions while dead. Resurrect, then open it again.")
	eq(W.PanelText(), nil)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v8.2 a failed open while alive (combat, interrupted): generic message; a loaded profession never gets one", function()
	W.Goonberg(); W.Boot()
	W.OpenProfessionsFailed(); W.TickUpdates(2)
	eq(W.NoticeText(), "This profession didn't open. Try again.")
	W.CloseProfessions()
	-- loaded but no recipe selected (e.g. a gathering profession): no message
	W.OpenProfessions(); W.TickUpdates(2); W.TickUpdates(2)
	eq(W.NoticeText(), nil)
	ForeverScribe.Slash("craftprices off"); W.CloseProfessions(); W.OpenProfessionsFailed(); W.TickUpdates(2)
	eq(W.NoticeText(), nil, "off means off")
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v8.2 do-not-touch: no writes and only getters on Blizzard's profession frames (open, select, fail, close)", function()
	W.Goonberg(); W.Boot()
	W.OpenProfessions(); W.SelectRecipe(7892, 1); W.SelectRecipe(3915, 8, 2); W.TickUpdates(1)
	W.descExtra = 40; W.SelectRecipe(7892, 8); W.descExtra = 80; W.SelectRecipe(7892, 8)
	W.CloseProfessions()
	W.dead = true; W.OpenProfessionsFailed(); W.TickUpdates(2); W.dead = false; W.TickUpdates(1)
	W.CloseProfessions()
	ForeverScribe.Slash("craftprices off"); ForeverScribe.Slash("craftprices on")
	truthy(#W.blizz.calls > 0, "the contract is being recorded")
	eq(#W.blizz.writes, 0, "writes: " .. table.concat(W.blizz.writes, ", "))
	local ok = { IsShown = true, GetRecipeInfo = true, GetBottom = true, GetTop = true, GetFrameStrata = true, GetFrameLevel = true }
	for _, c in ipairs(W.blizz.calls) do truthy(ok[c:match(":(.*)$")], "called " .. c) end
	-- and no hooks of any kind in the source
	local src = io.open(ROOT .. "addon/ForeverScribe/Craft.lua"):read("*a"):gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "hooksecurefunc", "RegisterCallback", "HookScript", "EventRegistry", "SetParent" }) do
		truthy(not src:find(bad, 1, true), "Craft.lua uses " .. bad)
	end
end)

test("v11 without Goonberg Terminal: nothing drawn, no message, no errors; the window opened before login is watched late", function()
	W.Boot()
	eq(openAt(7892)[1], nil)
	eq(W.NoticeText(), nil, "no placeholder or message")
	eq(FS().errors or 0, 0, tostring(FS().lastError))
	ForeverScribe.Slash("craftprices on")
	truthy(lastChat():find("Goonberg Terminal", 1, true), lastChat())
	-- the global without the addon loaded (or the addon without its global) is not enough
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	W.Goonberg({ loaded = false }); W.Boot()
	eq(openAt(7892)[1], nil, "global present, addon not loaded")
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	W.Goonberg({ global = false }); W.Boot()
	eq(openAt(7892)[1], nil, "addon loaded, global missing")
	-- profession UI loaded before ForeverScribe: the watcher still starts on TRADE_SKILL_SHOW
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	W.Goonberg(); W.OpenProfessions(); W.SelectRecipe(7892)
	W.Boot(); W.Fire("TRADE_SKILL_SHOW")
	W.TickUpdates(1)
	truthy(has(panel(), "Profit: +43s 85c · after 5% AH cut"), show(panel()))
	eq(ForeverScribe.Craft.hooked, true)
end)

test("v11 Goonberg errors are \"no price\": a raising Price or ValuePrice drops only its lines, never counts an error", function()
	W.Goonberg(); W.Boot()
	W.gb.fail.Price = true
	local l = openAt(7892) -- every AH price fails; Bolt of Woolen Cloth has no vendor -> no cost
	eq(#l, 1, show(l)); eq(l[1], "Sells for: 74s 90c", show(l))
	W.gb.fail.Price, W.gb.fail.ValuePrice = nil, true
	W.SelectRecipe(3915)
	l = panel(); eq(#l, 1, show(l)); eq(l[1], "Cost to craft: 72c", show(l))
	-- non-numbers, zero, NaN and secret values are no price either
	W.gb.fail.ValuePrice = nil
	W.gb.value[4344] = "lots"; W.SelectRecipe(7892); W.SelectRecipe(3915)
	eq(#panel(), 1, show(panel()))
	W.gb.value[4344] = 0/0; W.SelectRecipe(7892); W.SelectRecipe(3915); eq(#panel(), 1, show(panel()))
	W.gb.value[4344] = W.Secret(100); W.SelectRecipe(7892); W.SelectRecipe(3915); eq(#panel(), 1, show(panel()))
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v11 prices follow Goonberg while the recipe stays selected (re-read every 5 s, not every frame)", function()
	W.Goonberg(); W.Boot()
	openAt(3915)
	local calls = W.gb.calls
	W.TickUpdates(0.3); W.TickUpdates(0.3)
	eq(W.gb.calls, calls, "no Goonberg calls while nothing changed")
	W.gb.value[4344] = 200
	W.Advance(2); truthy(has(panel(), "Sells for: 1s"), "still the old price 2 s later: " .. show(panel()))
	W.Advance(4); truthy(has(panel(), "Sells for: 2s"), show(panel()))
end)

test("v11 a vendor price your characters saw wins over the shipped list and Goonberg", function()
	W.Goonberg(); W.Boot()
	C().vendors = { capturedAt = 1, npcs = { [1234] = { items = {
		{ itemID = 2320, price = 18, stack = 2 }, -- 9c each: cheaper than the list's 10c
		{ itemID = 2996, price = 1, stack = 1, limited = 3 }, -- limited stock never counts
	} } } }
	local l = openAt(3915)
	truthy(has(l, "Cost to craft: 71c"), show(l)) -- 62 (Goonberg) + 9 (seen)
end)

test("v11 craftdebug says whether Goonberg is loaded and which reagents have a price", function()
	W.Goonberg(); W.Boot()
	openAt(253886)
	local n = #W.chat
	ForeverScribe.Slash("craftdebug")
	local out = table.concat(W.chat, "\n", n + 1)
	truthy(out:find("goonberg loaded=true global=true usable=true cut=5%", 1, true), out)
	truthy(out:find("reagents priced 2/3", 1, true) and out:find("2455 x2=no price", 1, true), out)
	truthy(out:find("2321 x2=100c vendor", 1, true) and out:find("2996 x8=62c AH", 1, true), out)
	dofile(ROOT .. "tests/lua/wow_stub.lua"); W.Reset(); W.ROOT = ROOT
	W.Boot(); n = #W.chat
	ForeverScribe.Slash("craftprices debug")
	out = table.concat(W.chat, "\n", n + 1)
	truthy(out:find("goonberg loaded=false global=false usable=false", 1, true), out)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v8 Craft.lua never crafts, buys, sells, casts or touches the Create buttons", function()
	local fh = assert(io.open(ROOT .. "addon/ForeverScribe/Craft.lua")); local src = fh:read("*a"); fh:close()
	local code = src:gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "CraftRecipe", "CraftSalvage", "RecraftRecipe", "CreateButton", "CreateAllButton",
		"CreateMultipleInputBox", "BuyMerchantItem", "PostItem", "PostCommodity", "PlaceBid", "ReloadUI", "SetScript(\"OnClick",
		"CastSpell", "CastProfessionSpell", "SelectBookPage", "RunMacro", "SendChatMessage", "UseContainerItem",
		"GameTooltip", ":Show()", ":Hide()" }) do
		truthy(not code:find(bad, 1, true), "Craft.lua uses " .. bad)
	end
	truthy(not code:find("SchematicForm.Init =", 1, true) and not code:find("form.Init =", 1, true), "never replaces Init")
	truthy(not code:find("K.OnInit", 1, true) and not code:find("K.OnListEnter", 1, true), "dead code removed")
end)

test("v8 secret values in the schematic or recipe info degrade silently", function()
	W.Goonberg(); W.Boot()
	W.trade.recipes[6413] = { name = W.Secret("Herb Baked Egg"), learned = true, output = W.Secret(6888), qty = 1,
		reagents = { { itemID = W.Secret(6889), qty = 1 } } }
	W.OpenProfessions()
	W.internal(function() ProfessionsFrame.CraftingPage.SchematicForm:Init({ recipeID = W.Secret(6413) }) end)
	eq(W.PanelText(), nil)
	W.SelectRecipe(6413)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)


-- v0.7 Polestar guide reader --------------------------------------------------
local function pol() return C().snapshot.polestar end

test("guide: Polestar loaded -> current guide, step N/M, open goals and travel target kept for the agent", function()
	W.FakePolestarGuide() -- an OptionalDep: loaded before ForeverScribe
	W.polestar.liveTarget = { map = 1436, x = 0.565, y = 0.329, title = "Gryan Stoutmantle", kind = "turnin",
		next = { map = 1436, x = 0.5, y = 0.4, title = "Fly to Sentinel Hill", kind = "taxi" } }
	W.Boot(); W.Advance(5)
	local p = pol()
	truthy(p, "captured after login"); eq(p.v, 1); eq(p.version, "0.4.0.1")
	eq(p.active, 1); eq(p.tabs[1].id, "forever/alliance/02-westfall"); eq(p.tabs[1].title, "Westfall")
	eq(p.tabs[1].number, 11); eq(p.tabs[1].total, 70); eq(p.tabs[1].step, 12); eq(p.tabs[1].done, 10)
	eq(p.step.title, "Sentinel Hill"); eq(#p.step.goals, 2, "a goal that is not for this character is left out")
	eq(p.step.goals[1].text, "Hand in The People's Militia", "colour codes stripped")
	eq(p.step.goals[2].cur, 3); eq(p.step.goals[2].max, 15)
	eq(p.target.map, 1436); eq(p.target.x, 56.5); eq(p.target.title, "Gryan Stoutmantle"); eq(p.target.next.kind, "taxi")
	truthy(table.concat(W.polestar.calls, ","):find("GetStepView:true", 1, true), "the shared read-only view")
	-- a step change: Polestar's message, read once after it settles
	W.polestar.tabs[1].stepIndex, W.polestar.tabs[1].stepNumber = 13, 12
	W.polestar.views[13] = { index = 13, title = "The Jangolode Mine", goals = { { t = "collect", text = "Collect 10 Ore", status = "open" } } }
	W.PolestarFire("TABS_CHANGED", W.polestar.tabs, 1); W.PolestarFire("STEP_CHANGED", 13)
	W.Advance(3)
	eq(pol().step.title, "The Jangolode Mine"); eq(pol().tabs[1].number, 12)
	ForeverScribe.Slash("guide")
	truthy(lastChat():find("Westfall step 12/70", 1, true), lastChat())
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("guide: without Polestar (or another API version) nothing is read and nothing breaks", function()
	W.Boot(); W.Advance(12)
	eq(pol(), nil)
	ForeverScribe.Slash("guide"); truthy(lastChat():find("Polestar isn't loaded", 1, true), lastChat())
	W.FakePolestarGuide(); Polestar.API.version = 2
	eq(ForeverScribe.Guide.Capture(), nil, "unknown API version not read")
	Polestar.API.version = 1; Polestar.Engine.GetStepView = function() error("changed shape") end
	local p = ForeverScribe.Guide.Capture()
	truthy(p and p.tabs[1].title == "Westfall" and p.step == nil, "a failing call only leaves its part out")
	W.polestar.tabs = {}
	Polestar.Engine.GetGuide = function() return nil end
	Polestar.Engine.GetLiveStep = function() return nil end
	truthy(ForeverScribe.Guide.Capture().none, "no guide open")
end)

test("guide: secret values from Polestar are dropped, never stored", function()
	W.Boot(); W.FakePolestarGuide()
	W.polestar.views[12].title = W.Secret("Secret step")
	W.polestar.tabs[1].title = W.Secret("Secret guide")
	local p = ForeverScribe.Guide.Capture()
	eq(p.step.title, nil); eq(p.tabs[1].title, nil); eq(p.tabs[1].id, "forever/alliance/02-westfall")
end)

test("guide: source only reads Polestar (no SetGuide, ticks, skips or arrow calls)", function()
	local f = assert(io.open(W.ROOT .. "addon/ForeverScribe/Guide.lua")); local src = f:read("*a"); f:close()
	local code = src:gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "SetGuide", "ReplaceSteps", "ToggleGoal", "SkipGoal", "SkipStep", "Navigate", "Cancel", "Dismiss",
		"RegisterGuide", "PinQuest", "hooksecurefunc", "ReloadUI", "SendChatMessage" }) do
		truthy(not code:find(bad, 1, true), "Guide.lua must not call " .. bad)
	end
end)

test("route + Polestar: each stop goes to Polestar's arrow; its guide taking the arrow is said once, never fought", function()
	local d = slotDir(); W.slotDir = d
	writeSlots(d, routeLua("rp", STOPS))
	W.Boot(); W.FakePolestar()
	W.zone.mapID, W.zone.x, W.zone.y = 1453, 0.10, 0.10
	ForeverScribe.Slash("go")
	eq(W.polestar.target.owner, "ForeverScribe"); near(W.polestar.target.x, 0.528)
	truthy(W.polestar.target.title:find("Errands 1/3: Shaina Fuller", 1, true), W.polestar.target.title)
	eq(W.superTracked, false, "one arrow: Polestar's")
	W.zone.x, W.zone.y = 0.5285, 0.4485; W.Advance(1.5)
	near(W.polestar.target.x, 0.60, "stop 2 handed to Polestar")
	W.polestar.target = { owner = nil, map = 1436, x = 0.5, y = 0.5, title = "Polestar step" } -- its guide moved on
	local before = #W.chat
	W.Advance(3)
	eq(#W.chat - before, 1, "said once"); truthy(lastChat():find("Polestar's arrow moved on", 1, true), lastChat())
	eq(W.polestar.target.title, "Polestar step", "never taken back on its own")
	ForeverScribe.Slash("go")
	eq(W.polestar.target.owner, "ForeverScribe", "/fs go points it back")
end)

---------------------------------------------------------------------------
-- v0.10 options panel, minimap compartment, tidy addon list (tests/lua/wow_stub_settings.lua)
---------------------------------------------------------------------------
local function setting(var) return W.settings.settings[var] end
local function kinds()
	local out = {}
	for _, i in ipairs(W.SettingsRows()) do
		out[#out + 1] = i.kind == "header" and ("# " .. i.data.name) or (i.data.setting and i.data.setting.name) or i.data.name or i.kind
	end
	return out
end

test("options: without the Settings API there is no panel; /scribe prints status, nothing errors", function()
	W.Boot()
	eq(Settings, nil)
	eq(ForeverScribe.Options.Register(), false)
	ForeverScribe.Slash("")
	truthy(table.concat(W.chat, "\n"):find("v0.12.0", 1, true), "status line instead of a panel")
	ForeverScribe_OnAddonCompartmentClick("ForeverScribe", "LeftButton")
	ForeverScribe_OnAddonCompartmentEnter("ForeverScribe", UIParent)
	ForeverScribe_OnAddonCompartmentLeave("ForeverScribe", UIParent)
	ForeverScribe.Slash("craftprices off") -- Refresh with no panel
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("options: a broken Settings API is caught, not raised", function()
	W.FakeSettings()
	Settings.RegisterProxySetting = function() error("boom") end
	W.Boot()
	eq(ForeverScribe.Options.Register(), false)
	truthy(tostring(ForeverScribe.lastError):find("options panel", 1, true), tostring(ForeverScribe.lastError))
	ForeverScribe.Slash("")
	truthy(lastChat():find("Data reaches your agent", 1, true), "falls back to status")
end)

test("options: registers one AddOns category with the toggles, dropdowns and status rows", function()
	local S = W.FakeSettings()
	W.Boot()
	eq(#S.categories, 1); eq(S.categories[1].name, "ForeverScribe")
	eq(#S.addOnCategories, 1, "listed under AddOns"); eq(S.addOnCategories[1], S.categories[1])
	local rows = table.concat(kinds(), " | ")
	eq(rows, "# Goonberg | Craft profit | Agent AH prices | # General | Reload reminder | "
		.. "Waypoint arrow | Minimap button | # Status | ForeverScribeStatusLineTemplate | ", "panel rows, in order (the button row has no label)")
	-- short text: labels and dropdown choices fit without "…"; each tooltip is one short line
	for _, i in ipairs(W.SettingsRows()) do
		local label = i.data.setting and i.data.setting.name or i.data.name or ""
		truthy(#label <= 22, "label too long: " .. label)
		if i.data.tooltip then truthy(#i.data.tooltip <= 60 and not i.data.tooltip:find("\n"), "tooltip too long: " .. i.data.tooltip) end
		if i.kind == "dropdown" then
			for _, o in ipairs(i.data.options()) do truthy(#o.label <= 8, "dropdown choice too long: " .. o.label) end
		end
	end
	eq(S.settings.FOREVERSCRIBE_NPCTARGET, nil, "NPC targeting stays a slash command"); eq(S.settings.FOREVERSCRIBE_PLAYED, nil)
	for var, s in pairs(S.settings) do truthy(var:match("^FOREVERSCRIBE_"), var); eq(type(s.default), s.varType, var .. " default type") end
	eq(S.settings.FOREVERSCRIBE_TOOLTIP, nil, "the AH tooltip switches are gone (0.11)"); eq(S.settings.FOREVERSCRIBE_TOOLTIP_SHIFT, nil)
	-- the reminder dropdown: off / 15 / 30 / 60
	local remindInit
	for _, i in ipairs(W.SettingsRows()) do if i.data.setting == setting("FOREVERSCRIBE_REMIND") then remindInit = i end end
	local opts = remindInit.data.options()
	eq(#opts, 4); eq(opts[1].value, 0); eq(opts[1].label, "Off"); eq(opts[4].value, 60); eq(opts[3].label, "30 min")
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("options: panel and slash commands write the same settings both ways", function()
	local S = W.FakeSettings()
	W.Boot()
	local db = ForeverScribeDB.settings
	-- panel -> slash state
	setting("FOREVERSCRIBE_CRAFTPRICES"):SetValue(false); eq(db.craftprices, "off"); eq(ForeverScribe.Craft.Enabled(), false)
	setting("FOREVERSCRIBE_REMIND"):SetValue(30); eq(ForeverScribe.ReminderMinutes(), 30)
	setting("FOREVERSCRIBE_REMIND"):SetValue(0); eq(ForeverScribe.ReminderMinutes(), 0)
	setting("FOREVERSCRIBE_WAYADDON"):SetValue("native"); eq(db.wayAddon, "native")
	setting("FOREVERSCRIBE_WAYADDON"):SetValue("auto"); eq(db.wayAddon, nil)
	setting("FOREVERSCRIBE_MINIMAP"):SetValue(false); eq(db.minimap, false); eq(ForeverScribeMinimapButton:IsShown(), false)
	setting("FOREVERSCRIBE_MINIMAP"):SetValue(true); eq(db.minimap, nil); eq(ForeverScribeMinimapButton:IsShown(), true)
	-- slash -> what the panel reads
	ForeverScribe.Slash("craftprices on"); eq(setting("FOREVERSCRIBE_CRAFTPRICES"):GetValue(), true)
	ForeverScribe.Slash("remind 45"); eq(setting("FOREVERSCRIBE_REMIND"):GetValue(), 45)
	local remindInit
	for _, i in ipairs(W.SettingsRows()) do if i.data.setting == setting("FOREVERSCRIBE_REMIND") then remindInit = i end end
	local labels = {}
	for _, o in ipairs(remindInit.data.options()) do labels[#labels + 1] = o.label end
	eq(table.concat(labels, ","), "Off,15 min,30 min,45 min,60 min", "a slash value outside the list still shows")
	ForeverScribe.Slash("way addon native"); eq(setting("FOREVERSCRIBE_WAYADDON"):GetValue(), "native")
	ForeverScribe.Slash("minimap off"); eq(setting("FOREVERSCRIBE_MINIMAP"):GetValue(), false)
	ForeverScribe.Slash("minimap"); eq(setting("FOREVERSCRIBE_MINIMAP"):GetValue(), true, "no argument toggles")
	ForeverScribe.Slash("npcs target off"); eq(db.npcTarget, false); ForeverScribe.Slash("npcs target on"); eq(db.npcTarget, nil)
	ForeverScribe.Slash("played off"); eq(db.played, false)
	-- an open panel is told to redraw after a slash command; a closed one is not
	eq(S.notified.FOREVERSCRIBE_CRAFTPRICES, nil, "panel closed: no redraw")
	S.panelShown = true
	ForeverScribe.Slash("craftprices off")
	truthy((S.notified.FOREVERSCRIBE_CRAFTPRICES or 0) >= 1, "open panel redrawn")
	-- the setting survives /reload
	W.Relog(true)
	eq(ForeverScribeDB.settings.craftprices, "off"); eq(ForeverScribeDB.settings.remind, 45)
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("options: /scribe opens the panel; /scribe help lists commands; combat says later", function()
	local S = W.FakeSettings()
	W.Boot()
	local n = #W.chat
	ForeverScribe.Slash("")
	eq(#S.opened, 1); eq(S.opened[1], S.categories[1]:GetID(), "opened on our page")
	eq(#W.chat, n, "no chat spam when the panel opens")
	ForeverScribe.Slash("help")
	truthy(not lastChat():find("tooltip", 1, true) and lastChat():find("craftprices on|off|debug", 1, true), lastChat())
	ForeverScribe.Slash("status")
	truthy(table.concat(W.chat, "\n"):find("v0.12.0", 1, true))
	W.combat = true
	ForeverScribe.Slash("")
	eq(#S.opened, 1, "not opened in combat")
	truthy(lastChat():find("after combat", 1, true), lastChat())
	eq(W.reloads, 0, "nothing reloads")
end)

test("options: one short status line (version, last save); no price age any more", function()
	W.FakeSettings()
	W.Boot()
	eq(table.concat(W.RenderStatusRows(), "|"), "v0.12.0 · saved just now")
	W.time = W.time + 20 * 60
	local rows = W.RenderStatusRows()
	eq(#rows, 1, table.concat(rows, "|"))
	eq(rows[1], "v0.12.0 · saved 20 min ago")
	W.time = W.time + 3 * 3600
	eq(W.RenderStatusRows()[1], "v0.12.0 · saved 3 h ago")
	-- the save button reloads only when clicked
	local button
	for _, i in ipairs(W.SettingsRows()) do if i.kind == "button" then button = i end end
	truthy(button, "save button"); eq(button.data.text, "Save (/reload)"); eq(button.data.name, ""); eq(W.reloads, 0)
	button.data.click(); eq(W.reloads, 1, "the player's click runs /reload")
end)

test("compartment: TOC points at real globals; click opens the panel, hover shows a tooltip", function()
	local S = W.FakeSettings()
	W.Boot()
	for _, field in ipairs({ "AddonCompartmentFunc", "AddonCompartmentFuncOnEnter", "AddonCompartmentFuncOnLeave" }) do
		local fn = W.TocField("ForeverScribe", field)
		truthy(fn and type(_G[fn]) == "function", field .. " -> " .. tostring(fn))
	end
	_G[W.TocField("ForeverScribe", "AddonCompartmentFunc")]("ForeverScribe", "LeftButton")
	eq(#S.opened, 1); eq(S.opened[1], S.categories[1]:GetID())
	_G[W.TocField("ForeverScribe", "AddonCompartmentFuncOnEnter")]("ForeverScribe", UIParent)
	local seen = {}
	for _, l in ipairs(GameTooltip.lines or {}) do seen[#seen + 1] = tostring(l.left) end
	local text = table.concat(seen, "\n")
	truthy(text:find("ForeverScribe", 1, true) and text:find("Click: options", 1, true), text)
	truthy(text:find("v0.12.0 · saved", 1, true), text)
	_G[W.TocField("ForeverScribe", "AddonCompartmentFuncOnLeave")]("ForeverScribe", UIParent)
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("addon list: every shipped addon has an icon and a readable title grouped under ForeverScribe", function()
	local icon = W.TocField("ForeverScribe", "IconTexture")
	eq(icon, "Interface\\ICONS\\INV_Scroll_04")
	for _, n in ipairs({ "ForeverScribe_Route01", "ForeverScribe_Route02", "ForeverScribe_Route03", "ForeverScribe_Live" }) do
		eq(W.TocField(n, "IconTexture"), icon, n .. " icon")
		eq(W.TocField(n, "Group"), "ForeverScribe", n .. " group")
		truthy(W.TocField(n, "Title"):find("^ForeverScribe · "), n .. " title " .. W.TocField(n, "Title"))
		eq(W.TocField(n, "Version") ~= nil, true)
	end
	for i = 1, 3 do eq(W.TocField(string.format("ForeverScribe_Route%02d", i), "Title"), "ForeverScribe · Agent waypoints " .. i .. " of 3") end
	for _, n in ipairs({ "ForeverScribe", "ForeverScribe_Route01", "ForeverScribe_Live" }) do
		truthy(#W.TocField(n, "Notes") <= 130, n .. " notes stay short")
	end
	eq(W.TocField("ForeverScribe", "Version"), "0.12.0"); eq(ForeverScribe and ForeverScribe.VERSION or "0.12.0", "0.12.0")
	local toc = assert(io.open(ROOT .. "addon/ForeverScribe/ForeverScribe.toc")):read("*a")
	truthy(toc:find("\nOptions.lua\n", 1, true) and toc:find("\nOptions.xml\n", 1, true), "Options files listed")
	truthy(toc:find("\nMinimap.lua\n", 1, true), "Minimap.lua listed")
end)

test("minimap button: shown by default on the minimap edge; drag moves it and the angle survives /reload", function()
	local S = W.FakeSettings()
	W.Boot()
	local b = ForeverScribeMinimapButton
	truthy(b and b.shown, "button created and shown")
	eq(b.kind, "Button")
	local p = b.points[#b.points]
	eq(p[1], "CENTER"); eq(p[2], Minimap); eq(p[3], "CENTER")
	local r = math.sqrt(p[4] ^ 2 + p[5] ^ 2)
	truthy(math.abs(r - 75) < 0.01, "on the edge of a 140 px minimap: " .. r)
	eq(ForeverScribe.Minimap.Angle(), ForeverScribe.Minimap.DEFAULT_ANGLE)
	-- drag to the top of the minimap
	W.DragMinimapButton(900, 900)
	eq(ForeverScribeDB.settings.minimapAngle, 90)
	p = b.points[#b.points]
	truthy(math.abs(p[4]) < 0.01 and math.abs(p[5] - 75) < 0.01, "moved to the top: " .. p[4] .. "," .. p[5])
	eq(b.scripts.OnUpdate, nil, "drag stops updating")
	-- UI scale: cursor pixels are divided by the minimap's effective scale
	Minimap.scale = 2
	W.DragMinimapButton(1800 + 100, 1200)
	eq(ForeverScribeDB.settings.minimapAngle, 0)
	-- left-click opens the options; hover shows the status line
	b.scripts.OnClick(b, "LeftButton")
	eq(#S.opened, 1); eq(S.opened[1], S.categories[1]:GetID())
	b.scripts.OnEnter(b)
	local seen = {}
	for _, l in ipairs(GameTooltip.lines or {}) do seen[#seen + 1] = tostring(l.left) end
	local text = table.concat(seen, "\n")
	truthy(text:find("ForeverScribe", 1, true) and text:find("v0.12.0 · saved just now", 1, true) and text:find("Drag: move", 1, true), text)
	b.scripts.OnLeave(b)
	-- survives /reload; /scribe minimap off hides it and that survives too
	W.Relog(true)
	eq(ForeverScribe.Minimap.Angle(), 0)
	truthy(ForeverScribeMinimapButton.shown)
	ForeverScribe.Slash("minimap off")
	eq(ForeverScribeMinimapButton.shown, false); eq(ForeverScribeDB.settings.minimap, false)
	truthy(lastChat():find("minimap button off", 1, true), lastChat())
	W.Relog(true)
	eq(ForeverScribe.Minimap.button, nil, "hidden: not even created after /reload")
	ForeverScribe.Slash("minimap on")
	truthy(ForeverScribe.Minimap.button and ForeverScribe.Minimap.button.shown, "back on")
	eq(W.reloads, 0); eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("minimap button: offsets for round and square minimaps; no Minimap frame is harmless", function()
	local M
	W.Boot(); M = ForeverScribe.Minimap
	local x, y = M.Offset(0, 140, 140, "ROUND"); truthy(math.abs(x - 75) < 1e-9 and math.abs(y) < 1e-9)
	x, y = M.Offset(45, 140, 140, "ROUND"); truthy(math.abs(x - 75 * math.sqrt(0.5)) < 1e-9)
	x, y = M.Offset(45, 140, 140, "SQUARE"); truthy(math.abs(x - 75) < 1e-9 and math.abs(y - 75) < 1e-9, "square corner")
	eq(M.AngleTo(0, 0, -1, 0), 180); eq(M.AngleTo(0, 0, 0, -1), 270)
	ForeverScribeDB.settings.minimapAngle = "junk"; eq(M.Angle(), M.DEFAULT_ANGLE)
	ForeverScribeDB.settings.minimapAngle = 450; eq(M.Angle(), 90)
	-- a client without the Minimap frame: no button, no error
	W.Reset(); Minimap = nil
	W.Boot()
	eq(ForeverScribe.Minimap.button, nil)
	ForeverScribe.Slash("minimap on")
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("addon list: captured at login and again at logout, so a session that ends within seconds saves the current list", function()
	W.addonList[1].version = "0.12.0"
	W.Boot()
	local a = C().addons
	truthy(a and a.list and a.list[1].version == "0.12.0", "addon list stored at login, before any delayed scan")
	ForeverScribeDB.chars[ForeverScribe.charKey].addons = { list = { { name = "Stale", version = "0.9.0" } }, capturedAt = 1 }
	-- logout (or /reload) refreshes it before the game writes the file, even with no time for the delayed scan
	W.Fire("PLAYER_LEAVING_WORLD"); W.Fire("PLAYER_LOGOUT")
	local names = {}
	for _, e in ipairs(C().addons.list) do names[#names + 1] = e.name end
	truthy(not table.concat(names, ","):find("Stale", 1, true), "stale list replaced at logout: " .. table.concat(names, ","))
	eq(ForeverScribe.errors or 0, 0, tostring(ForeverScribe.lastError))
end)

test("minimap source: no protected calls, no Blizzard frame changed (only our own button is parented to Minimap)", function()
	local src = assert(io.open(ROOT .. "addon/ForeverScribe/Minimap.lua")):read("*a"):gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "SetCVar", "RunScript", "loadstring", "ReloadUI", "hooksecurefunc", "Minimap:Set", "Minimap.Set",
		"Minimap:Hook", "Minimap:SetScript", "MinimapCluster", "SetParent", "SecureHandler" }) do
		truthy(not src:find(bad, 1, true), "Minimap.lua uses " .. bad)
	end
end)

test("options source: no protected calls; ReloadUI only inside the button's click handler", function()
	local src = assert(io.open(ROOT .. "addon/ForeverScribe/Options.lua")):read("*a"):gsub("%-%-[^\n]*", "")
	for _, bad in ipairs({ "SetCVar", "RunScript", "loadstring", "SendChatMessage", "hooksecurefunc", "SettingsPanel:Open",
		"SettingsPanel.Open", "CastSpell", "BuyMerchantItem", "PlaceBid", "C_SettingsUtil" }) do
		truthy(not src:find(bad, 1, true), "Options.lua uses " .. bad)
	end
	local _, n = src:gsub("ReloadUI%(%)", "")
	eq(n, 1, "one ReloadUI() call")
	truthy(src:find("function%(%)%s*ReloadUI%(%)%s*end"), "it is the click callback")
end)


---------------------------------------------------------------------------
-- 0.11: WoWState parity (tests/lua/wow_stub_sheet.lua): full character sheet, debuffs, pet, bag slots
---------------------------------------------------------------------------
test("v11 stats: attack power / armor / defense parts, both weapons, ranged, ratings, regen, speed, current HP", function()
	W.defMod = 3; W.Boot()
	local st = C().snapshot.stats
	eq(st.attackPower, 34, "0.2 total kept"); eq(st.attackPowerParts.base, 30); eq(st.attackPowerParts.pos, 6); eq(st.attackPowerParts.neg, -2)
	eq(st.melee.mhMin, 20); eq(st.melee.mhMax, 31); eq(st.melee.ohMin, 9); eq(st.melee.ohMax, 14); eq(st.melee.ohSpeed, 1.8)
	eq(st.melee.mhSpeed, 2.9); eq(st.meleeDamage[1], 20, "0.2 shape kept")
	eq(st.ranged.speed, 2.6); eq(st.ranged.max, 19); eq(st.rangedHit, 1)
	eq(st.armorParts.base, 210); eq(st.armorParts.effective, 230); eq(st.armorParts.bonus, 20)
	eq(st.resistParts.frost.total, 10); eq(st.resistParts.frost.bonus, 10)
	eq(st.defense, 118); eq(st.defenseParts.base, 115); eq(st.defenseParts.mod, 3)
	eq(st.primary.int.pos, 8); eq(st.primary.int.neg, 0)
	eq(st.ratings.hitMelee.rating, 12); eq(st.ratings.hitMelee.bonus, 0.8); eq(st.ratings.critSpell.rating, 14)
	eq(st.ratings.critMelee, nil, "zero ratings are left out")
	eq(st.healthNow, 512); eq(st.powerNow, 700); eq(st.powerToken, "MANA")
	eq(st.healthRegen.out, 0.6); eq(st.powerRegen.base, 2.4)
	eq(st.speed.run, 7); eq(st.speed.swim, 4.72)
	eq(st.itemLevel, 17.9); eq(st.itemLevelAll, 18.4)
	eq(st.expertise.mh, 0); eq(st.blockValue, 0)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v11 buffs and debuffs: stacks, time left, debuff type; secret auras stop quietly; combat defers the scan", function()
	W.debuffs = { { spellId = 6788, name = "Weakened Soul", applications = 0, expirationTime = W.clock + 12, duration = 15, dispelName = "Magic" },
		{ spellId = 11977, name = "Rend", applications = 3, expirationTime = W.clock + 9, duration = 21 } }
	W.Boot()
	local s = C().snapshot
	eq(#s.buffs, 1); eq(s.buffs[1].n, "Arcane Intellect"); truthy(s.buffs[1].rem >= 1400, tostring(s.buffs[1].rem))
	eq(#s.debuffs, 2); eq(s.debuffs[1].type, "Magic"); eq(s.debuffs[2].st, 3); eq(s.debuffs[1].self, nil)
	truthy(s.aurasAt and s.aurasAt >= W.time - 60, "aura read time stored")
	-- in combat: no scan until combat ends
	W.combat = true; W.debuffs = {}
	W.Fire("UNIT_AURA", "player"); W.Advance(4)
	eq(#C().snapshot.debuffs, 2, "not rescanned in combat")
	W.combat = false; W.Fire("PLAYER_REGEN_ENABLED"); W.Advance(3)
	eq(#C().snapshot.debuffs, 0, "caught up after combat")
	-- Forever raising on secret auras: raw pcall, no addon error, the last good lists are kept
	W.debuffs = { { spellId = 11977, name = "Rend", applications = 2, expirationTime = W.clock + 9, duration = 21 } }
	W.Fire("UNIT_AURA", "player"); W.Advance(4)
	eq(#C().snapshot.debuffs, 1)
	local at = C().snapshot.aurasAt
	W.auraSecret = true; W.time = W.time + 50
	W.Fire("UNIT_AURA", "player"); W.Advance(4)
	eq(#C().snapshot.debuffs, 1, "kept"); eq(#C().snapshot.buffs, 1, "kept"); eq(C().snapshot.aurasAt, at)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v11 stats: rescanned on UNIT_STATS (debounced), deferred in combat, kept through a teardown read", function()
	W.Boot()
	local t0 = C().snapshot.stats.capturedAt
	W.time = W.time + 100
	W.Fire("UNIT_STATS", "player"); W.Fire("UNIT_STATS", "player"); W.Fire("UNIT_STATS", "target")
	W.Advance(4)
	truthy(C().snapshot.stats.capturedAt > t0, "rescanned")
	local t1 = C().snapshot.stats.capturedAt
	W.combat = true; W.time = W.time + 100; W.Fire("UNIT_ATTACK_POWER", "player"); W.Advance(4)
	eq(C().snapshot.stats.capturedAt, t1, "not during combat")
	W.combat = false; W.Fire("PLAYER_REGEN_ENABLED"); W.Advance(3)
	truthy(C().snapshot.stats.capturedAt > t1, "after combat")
	-- logout teardown: everything reads empty; nothing is replaced
	W.teardown = true; W.Fire("PLAYER_LEAVING_WORLD"); W.Fire("UNIT_STATS", "player"); W.Advance(4)
	eq(C().snapshot.stats.healthNow, 512); eq(C().snapshot.bags.containers["1"].name, "Small Silk Pack")
end)

test("v11 pet: level, family, xp, happiness, loyalty, training points, diet, AP; kept (inactive) when dismissed", function()
	W.pet = { name = "Fluffy", family = "Cat", level = 22, health = 420, healthNow = 400, power = 100, powerMax = 100,
		xp = 1200, xpMax = 5000, happiness = 3, loyalty = "Loyalty Level 3", stats = { 30, 40, 35, 10, 12 } }
	W.Boot()
	local p = C().snapshot.pet
	eq(p.name, "Fluffy"); eq(p.family, "Cat"); eq(p.level, 22); eq(p.health, 420); eq(p.xp, 1200); eq(p.xpMax, 5000)
	eq(p.happiness, 3); eq(p.loyalty, "Loyalty Level 3"); eq(p.trainingPoints.total, 120); eq(p.trainingPoints.used, 45)
	eq(p.diet[1], "Meat"); eq(p.attackPower, 100); eq(p.armor, 310); eq(p.primary.agi, 40); eq(p.active, true)
	eq(p.damage[2], 19); eq(p.attackSpeed, 2)
	-- dismissed: the last pet stays, marked not active
	W.pet = nil; W.Fire("UNIT_PET", "player"); W.Advance(3)
	eq(C().snapshot.pet.name, "Fluffy"); eq(C().snapshot.pet.active, false); truthy(C().snapshot.pet.inactiveSince)
	-- summoned again
	W.pet = { name = "Fluffy", family = "Cat", level = 23, health = 430, powerMax = 100, xp = 0, xpMax = 5200, happiness = 2 }
	W.Fire("UNIT_PET", "player"); W.Advance(3)
	eq(C().snapshot.pet.active, true); eq(C().snapshot.pet.level, 23)
	eq(FS().errors or 0, 0, tostring(FS().lastError))
end)

test("v11 no pet ever: nothing stored", function()
	W.Boot()
	eq(C().snapshot.pet, nil)
end)

test("v11 equipped bags: which bag sits in each slot and how big it is; per-item durability stays on the gear", function()
	W.Boot()
	local c = C().snapshot.bags.containers
	eq(c["1"].itemID, 4245); eq(c["1"].name, "Small Silk Pack"); eq(c["1"].slots, W.bagSize[1])
	eq(c["3"].name, "Small Blue Pouch"); eq(c["4"], nil, "empty slot")
	eq(c["0"], nil, "the backpack isn't a bag slot")
	eq(C().snapshot.equipment.wrist.dur, 30); eq(C().snapshot.equipment.wrist.durMax, 35)
	eq(C().snapshot.durability.min, 86)
end)

if FIXTURES then
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.Boot(); W.Advance(30)
	W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24)
	W.loot = { { itemID = 2589, count = 5 } }; W.Fire("LOOT_OPENED"); W.bags[0][2].count = 12; W.Fire("BAG_UPDATE_DELAYED"); W.Fire("LOOT_CLOSED"); W.Advance(1)
	W.skills[4].rank = 81; W.Fire("SKILL_LINES_CHANGED"); W.Advance(1)
	W.Fire("QUEST_TURNED_IN", 307, 1450, 1500); table.remove(W.quests, 2); W.completed[307] = true; W.Fire("QUEST_REMOVED", 307); W.Advance(5)
	W.WriteSV(FIXTURES .. "/sv_v1.lua") -- first /reload
	W.Relog(true)
	W.zone.zone, W.zone.subzone, W.zone.mapID = "Dun Morogh", "Kharanos", 1426; W.Fire("ZONE_CHANGED_NEW_AREA")
	W.bags[1][1] = { itemID = 6268, count = 1 }; W.equip[9] = 3647; W.Fire("PLAYER_EQUIPMENT_CHANGED", 9, true); W.Fire("BAG_UPDATE_DELAYED"); W.Advance(1)
	W.Advance(30) -- v0.2 baseline scans after the reload
	W.factions[3].currentStanding, W.factions[3].reaction = 3100, 5
	W.factions[3].currentReactionThreshold, W.factions[3].nextReactionThreshold = 3000, 9000
	W.Fire("UPDATE_FACTION"); W.Advance(3)
	W.areas[147] = "Kharanos" -- now in Dun Morogh: only the current zone is rescanned
	table.insert(W.explored[1426], { file = 7101, rect = { 0, 100, 0, 100 }, area = 147 }); W.Fire("MAP_EXPLORATION_UPDATED"); W.Advance(2)
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); W.Advance(2); W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
	-- second character (the Warlock) on the same account
	W.Relog(false, { beforeBoot = function()
		W.player.name, W.player.class, W.player.level = "Coilbyte", "WARLOCK", 20
		W.skills = { { name = "Professions", isHeader = true }, { name = "Mining", skillID = 186, rank = 140, maxRank = 150 }, { name = "Engineering", skillID = 202, rank = 150, maxRank = 150 } }
	end })
	W.skills[2].rank = 141; W.Fire("SKILL_LINES_CHANGED"); W.Advance(1)
	W.WriteSV(FIXTURES .. "/sv_v2.lua")
	-- v0.3 fixture: one character that saw the mailbox flag, the AH, a vendor and the cold tier
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.Boot(); W.Advance(30)
	W.owned = { { auctionID = 77, itemKey = { itemID = 2589 }, itemLink = W.Link(2589), status = 0, quantity = 20, timeLeftSeconds = 40000, buyoutAmount = 9000 } }
	W.Fire("AUCTION_HOUSE_SHOW"); W.Advance(3); W.Fire("AUCTION_HOUSE_CLOSED")
	W.merchant = { guid = "Creature-0-1-0-1-256735-0000ABCD", name = "Mivin Shadowweave", items = {
		{ id = 253964, name = "Pattern: Silky Gown", price = 0, cost = { { currencyID = 3402, name = "Merchant's Favor", qty = 30 } }, known = true },
		{ id = 2320, name = "Coarse Thread", price = 10 } } }
	W.Fire("MERCHANT_SHOW"); W.Advance(1); W.Fire("MERCHANT_CLOSED")
	W.time = W.time + 600
	W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Linen Cloth", 77)
	W.newMail = true; W.mailSenders = { "Stormwind Auction House" }; W.Fire("UPDATE_PENDING_MAIL"); W.Advance(2)
	W.invoices[1] = { type = "seller", item = "Linen Cloth", buyer = "Someone", bid = 0, buyout = 9000, deposit = 60, fee = 450, count = 20 }
	W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 17); W.Advance(2)
	W.WriteSV(FIXTURES .. "/sv_v3.lua")
	-- v0.5 fixture: NPC sightings (one agrees with Wowhead, one is far off it, one Wowhead has no position for)
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.Boot(); W.Advance(30)
	local function meet(ev, guid, name, sub, zone, map, x, y)
		W.zone.zone, W.zone.subzone, W.zone.mapID, W.zone.x, W.zone.y = zone, "", map, x, y
		W.units.npc = { guid = guid, name = name, sub = sub }
		W.Fire(ev); W.units.npc = nil; W.Advance(60)
	end
	meet("GOSSIP_SHOW", "Creature-0-1-0-1-2327-00000001", "Shaina Fuller", "First Aid Trainer", "Stormwind City", 1453, 0.5262, 0.4491)
	meet("TRAINER_SHOW", "Creature-0-1-0-1-2327-00000001", "Shaina Fuller", "First Aid Trainer", "Stormwind City", 1453, 0.5266, 0.4489)
	meet("GOSSIP_SHOW", "Creature-0-1-0-1-5150-00000001", "Nissa Firestone", "First Aid Trainer", "Ironforge", 1455, 0.5010, 0.5020)
	meet("MERCHANT_SHOW", "Creature-0-1-0-1-990001-00000001", "Quartermaster Vell", "Supplies", "Elwynn Forest", 1429, 0.4400, 0.6600)
	W.WriteSV(FIXTURES .. "/sv_v5.lua")
	-- v0.7 fixture: the same character with Polestar loaded (what Guide.lua keeps for the agent)
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.FakePolestarGuide()
	W.polestar.liveTarget = { map = 1436, x = 0.565, y = 0.329, title = "Gryan Stoutmantle", kind = "turnin",
		next = { map = 1436, x = 0.5, y = 0.4, title = "Fly to Sentinel Hill", kind = "taxi" } }
	W.Boot(); W.Advance(30)
	W.WriteSV(FIXTURES .. "/sv_v7.lua")
	-- v0.11 fixture: a character with a pet out, a debuff and the full character sheet (WoWState parity)
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.pet = { name = "Fluffy", family = "Cat", level = 22, health = 420, healthNow = 400, power = 100, powerMax = 100,
		xp = 1200, xpMax = 5000, happiness = 3, loyalty = "Loyalty Level 3", stats = { 30, 40, 35, 10, 12 } }
	W.debuffs = { { spellId = 11977, name = "Rend", applications = 3, expirationTime = W.clock + 60, duration = 90 } }
	W.auras[2] = { spellId = 1243, name = "Power Word: Fortitude", applications = 0, expirationTime = W.clock + 1700, duration = 1800 }
	W.auras[3] = { spellId = 2645, name = "Ghost Wolf", applications = 0, expirationTime = 0, duration = 0 } -- no timer
	W.Boot(); W.Advance(30)
	W.WriteSV(FIXTURES .. "/sv_v11.lua")
	-- v0.12 fixture: two Forever characters with the same first name (mage + rogue, GUIDs, surnames, empty realm),
	-- an older pre-0.12 record holding both, and a Goonberg price export
	-- (sv_v12_merged_1/2: what a pre-0.12 addon saved after a mage session, then a rogue session, under one ":Pixelpop")
	dofile(ROOT .. "tests/lua/wow_stub.lua")
	W.Reset(); W.ROOT = ROOT
	W.player.realm = ""
	local mageDone, rogueDone = { [33] = true, [783] = true, [7] = true }, { [33] = true, [9001] = true }
	ForeverScribeCharDB = { key = ":Pixelpop" } -- the key pre-0.12 versions made from an empty realm name
	W.Boot(); W.player.level = 24; W.Fire("PLAYER_LEVEL_UP", 24); W.Advance(5)
	local HDR = "-- synthetic fixture from the Forever-Test simulator (Forever's realm name reads empty)\n"
	local function writeV12(name)
		local f = assert(io.open(FIXTURES .. "/" .. name, "w")); f:write(HDR .. W.SerializeSV("ForeverScribeDB", ForeverScribeDB)); f:close()
	end
	writeV12("sv_v12_merged_1.lua")
	W.Relog(false, { beforeBoot = function() W.player.class, W.player.level, W.completed = "ROGUE", 9, rogueDone end })
	W.Advance(5)
	writeV12("sv_v12_merged_2.lua")
	goonMarket(5)
	W.Relog(false, { beforeBoot = function()
		foreverChar({ guid = GUID_MAGE, surname = "Sparkwick", class = "MAGE", level = 25 }); W.completed = mageDone
	end })
	ForeverScribe.Slash("goonberg on"); W.Advance(70)
	W.Relog(false, { beforeBoot = function()
		foreverChar({ guid = GUID_ROGUE, surname = "Quickstep", class = "ROGUE", level = 10 }); W.completed = rogueDone
	end })
	W.Advance(5)
	writeV12("sv_v12.lua")
	print("\nfixtures written to " .. FIXTURES)
end

print(string.format("\n%d passed, %d failed", passed, #failed))
for _, f in ipairs(failed) do print("FAIL " .. f) end
os.exit(#failed == 0 and 0 or 1)
