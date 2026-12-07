-- v0.11 additions to the simulated client: the rest of the character sheet, debuffs, the player's pet and the bag
-- slots (WoWState parity). Shapes from Forever's API docs (UnitDocumentation.lua: UnitDamage, UnitRangedDamage,
-- UnitAttackSpeed, UnitArmor, UnitDefenseSkill, GetUnitSpeed, UnitCreatureFamily; PlayerScriptDocumentation.lua:
-- GetExpertise, GetArmorPenetration, GetShieldBlock, GetRangedHaste, GetRangedHitModifier, GetHaste, GetHealthRegen,
-- GetPowerRegen, GetCombatRating(Bonus); PetInfoDocumentation.lua: C_PetInfo.*; ContainerDocumentation.lua:
-- C_Container.ContainerIDToInventoryID / GetBagName; UnitAuraDocumentation.lua: C_UnitAuras.GetAuraDataByIndex with a
-- filter) and Forever's paper doll (Camelot/PaperDollFrame.lua: GetPetExperience, CR_* constants).
-- Synthetic character only (Forever-Test realm).

local W = _G.W
local baseReset = W.Reset
local function td() return W.teardown end

function W.Reset()
	baseReset()
	W.debuffs = {}
	W.auraSecret = false -- true: C_UnitAuras raises like Forever does when auras are secret while tainted
	W.pet = nil -- { name, family, level, health, ... } when the player has a pet out
	W.ratings = { [6] = { 12, 0.8 }, [9] = { 0, 0 }, [11] = { 14, 0.64 } } -- CR index -> { rating, bonus %}
	W.bagItems = { [1] = 4245, [2] = 4245, [3] = 828 } -- bag slot -> the bag's itemID (slot 4 empty)
	W.items[4245] = { name = "Small Silk Pack", quality = 1, sell = 750, class = 1 }
	W.items[828] = { name = "Small Blue Pouch", quality = 1, sell = 50, class = 1 }
	W.combat = false
end

-- Character sheet, the parts 0.2 didn't read
function UnitHealth(u) if td() then return 0 end if u == "pet" then return W.pet and W.pet.healthNow or 0 end return 512 end
function UnitPower(u) if u == "pet" then return W.pet and W.pet.power or 0 end return 700 end
function UnitStat(u, i)
	if u == "pet" then local p = W.pet and W.pet.stats; return p and p[i], p and p[i], 0, 0 end
	local s = ({ { 20, 22 }, { 25, 25 }, { 38, 40 }, { 70, 78 }, { 60, 62 } })[i]
	return s[1], s[2], s[2] - s[1], 0
end
function UnitDamage(u)
	if u == "pet" then return W.pet and 14, W.pet and 19 end
	return 20, 31, 9, 14, 2, 0, 1
end
function UnitAttackSpeed(u) if u == "pet" then return W.pet and 2.0 end return 2.9, 1.8 end
function UnitRangedDamage() return 2.6, 11, 19, 0, 0, 1 end
function UnitAttackPower(u) if u == "pet" then return W.pet and 88 or 0, 12, 0 end return 30, 6, -2 end
function UnitArmor(u) if u == "pet" then return 300, 310, 310, 10 end return 210, 230, 230, 20 end
function GetRangedHaste() return 0 end
function GetRangedHitModifier() return 1 end
function GetHaste() return 0 end
function GetExpertise() return 0, 0, 0 end
function GetArmorPenetration() return 0 end
function GetShieldBlock() return 0 end
function GetHealthRegen() return 0.6, 0 end
function GetPowerRegen() return 2.4, 0.4 end
function GetCombatRating(i) local r = W.ratings[i]; return r and r[1] or 0 end
function GetCombatRatingBonus(i) local r = W.ratings[i]; return r and r[2] or 0 end
function GetUnitSpeed() return 0, 7, 7, 4.72 end
function UnitDefenseSkill() return 115, W.defMod or 0 end
function GetAverageItemLevel() return 18.4, 17.9, 17.9 end
CR_HIT_MELEE, CR_CRIT_MELEE, CR_CRIT_SPELL = 6, 9, 11

-- Auras: helpful from W.auras, harmful from W.debuffs
C_UnitAuras = { GetAuraDataByIndex = function(_, i, filter)
	if W.auraSecret then error("Auras cannot be accessed when secret while tainted") end
	if td() then return nil end
	if filter == "HARMFUL" then return W.debuffs[i] end
	return W.auras[i]
end }

-- The pet
local existsBase = UnitExists
function UnitExists(u)
	if u == "pet" then return W.pet ~= nil and not td() end
	return existsBase(u)
end
local nameBase = UnitName
function UnitName(u) if u == "pet" then return W.pet and W.pet.name end return nameBase(u) end
local levelBase = UnitLevel
function UnitLevel(u) if u == "pet" then return W.pet and W.pet.level end return levelBase(u) end
local hpBase = UnitHealthMax
function UnitHealthMax(u) if u == "pet" then return W.pet and W.pet.health or 0 end return hpBase(u) end
local powerMaxBase = UnitPowerMax
function UnitPowerMax(u, ...) if u == "pet" then return W.pet and W.pet.powerMax or 0 end return powerMaxBase(u, ...) end
local powerTypeBase = UnitPowerType
function UnitPowerType(u) if u == "pet" then return 2, "FOCUS" end return powerTypeBase(u) end
function UnitCreatureFamily(u) if u == "pet" and W.pet then return W.pet.family, 2 end end
function UnitCreatureType(u) if u == "pet" and W.pet then return "Beast", 1 end end
function GetPetExperience() if W.pet then return W.pet.xp, W.pet.xpMax end return 0, 0 end
C_PetInfo = {
	GetPetHappiness = function() if W.pet then return W.pet.happiness, 125, 2 end end,
	GetPetLoyalty = function() return W.pet and W.pet.loyalty end,
	GetPetTrainingPoints = function() if W.pet then return 120, 45 end return 0, 0 end,
	GetPetFoodTypes = function() return W.pet and { "Meat", "Fish" } end,
}

-- Bag slots: bag 1..4 sit in inventory slots 20..23
C_Container.ContainerIDToInventoryID = function(bag) if bag >= 1 and bag <= 4 then return 19 + bag end end
C_Container.GetBagName = function(bag) local id = W.bagItems[bag]; return id and W.items[id] and W.items[id].name end
local invLinkBase = GetInventoryItemLink
function GetInventoryItemLink(u, slot)
	if slot and slot >= 20 and slot <= 23 then
		if td() then return nil end
		local id = W.bagItems[slot - 19]
		return id and W.Link(id) or nil
	end
	return invLinkBase(u, slot)
end

return W
