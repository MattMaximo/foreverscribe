-- synthetic fixture from the Forever-Test simulator (Forever's realm name reads empty)

ForeverScribeDB = {
	["addonVersion"] = "0.12.0",
	["chars"] = {
		[":Pixelpop"] = {
			["achievements"] = {
				["categories"] = {
					[15579] = {
						["done"] = 1,
						["n"] = 2,
						["name"] = "Mage Challenges",
						["parent"] = -1,
					},
					[15600] = {
						["done"] = 0,
						["n"] = 1,
						["name"] = "Exploration",
						["parent"] = -1,
					},
				},
				["earned"] = 1,
				["earnedAccount"] = 2,
				["list"] = {
					[50001] = {
						["c"] = 15579,
						["d"] = "2026-11-12",
						["done"] = true,
						["lp"] = 5,
						["n"] = "Frost Adept",
					},
					[50002] = {
						["c"] = 15579,
						["lp"] = 10,
						["n"] = "Polymorph Master",
						["q"] = "1/2",
						["todo"] = {
							"Polymorph a humanoid", -- [1]
						},
					},
					[50003] = {
						["account"] = true,
						["c"] = 15600,
						["d"] = "2026-10-01",
						["n"] = "Explore Loch Modan",
						["p"] = 5,
					},
				},
				["points"] = 15,
				["scannedAt"] = 1763250035,
				["total"] = 3,
			},
			["actionbars"] = {
				["capturedAt"] = 1763250003,
				["slots"] = {
					{
						["id"] = 133,
						["name"] = "Fireball",
						["type"] = "spell",
					}, -- [1]
					{
						["id"] = 2589,
						["name"] = "Linen Cloth",
						["type"] = "item",
					}, -- [2]
					{
						["id"] = 121,
						["name"] = "Sheep",
						["type"] = "macro",
					}, -- [3]
				},
			},
			["addons"] = {
				["capturedAt"] = 1763250000,
				["count"] = 3,
				["list"] = {
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "ForeverScribe",
						["title"] = "ForeverScribe",
						["version"] = "0.3.0",
					}, -- [1]
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "Polestar",
						["title"] = "Polestar",
						["version"] = "1.4.2",
					}, -- [2]
					{
						["loadable"] = false,
						["loaded"] = false,
						["name"] = "OldThing",
						["reason"] = "DISABLED",
						["title"] = "Old Thing",
					}, -- [3]
				},
			},
			["bindings"] = {
				["capturedAt"] = 1763250003,
				["list"] = {
					{
						["action"] = "MOVEFORWARD",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "W",
						["key2"] = "UP",
					}, -- [1]
					{
						["action"] = "JUMP",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "SPACE",
					}, -- [2]
				},
			},
			["collections"] = {
				["mounts"] = {
					[11] = {
						["n"] = "Black Ram",
						["s"] = 6896,
					},
				},
				["numMounts"] = 1,
				["numPets"] = 1,
				["numToys"] = 1,
				["pets"] = {
					{
						["l"] = 1,
						["n"] = "Mechanical Squirrel",
						["s"] = 40,
					}, -- [1]
				},
				["scannedAt"] = 1763250023,
				["toys"] = {
					[1973] = "Orb of Deception",
				},
			},
			["currencies"] = {
				["list"] = {
					{
						["group"] = "Player vs. Player",
						["id"] = 1901,
						["max"] = 75000,
						["name"] = "Honor Points",
						["qty"] = 150,
					}, -- [1]
					{
						["group"] = "Legacy",
						["id"] = 4300,
						["name"] = "Legacy Marks",
						["qty"] = 3,
					}, -- [2]
				},
				["scannedAt"] = 1763250023,
			},
			["equipSlots"] = {
				[9] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:9|h[Pioneer Bracers]|h|r",
			},
			["equipmentSets"] = {
				["scannedAt"] = 1763250003,
				["sets"] = {
				},
			},
			["events"] = {
				{
					["confidence"] = "high",
					["ctx"] = {
						["lvl"] = 23,
						["map"] = 1432,
						["zone"] = "Loch Modan",
					},
					["id"] = "1763250000-51ba-1:1",
					["payload"] = {
						["level"] = 23,
						["money"] = 123456,
						["version"] = "0.12.0",
						["zone"] = "Loch Modan",
					},
					["schema"] = 1,
					["source"] = "addon",
					["t"] = 1763250000,
					["type"] = "SESSION_START",
				}, -- [1]
				{
					["confidence"] = "high",
					["ctx"] = {
						["lvl"] = 23,
						["map"] = 1432,
						["zone"] = "Loch Modan",
					},
					["id"] = "1763250000-51ba-1:2",
					["payload"] = {
						["from"] = 23,
						["level"] = 24,
					},
					["schema"] = 1,
					["source"] = "event",
					["t"] = 1763250010,
					["type"] = "LEVEL_UP",
				}, -- [2]
				{
					["confidence"] = "high",
					["ctx"] = {
						["lvl"] = 9,
						["map"] = 1432,
						["zone"] = "Loch Modan",
					},
					["id"] = "1763250020-a117-2:1",
					["payload"] = {
						["level"] = 9,
						["money"] = 123456,
						["version"] = "0.12.0",
						["zone"] = "Loch Modan",
					},
					["schema"] = 1,
					["source"] = "addon",
					["t"] = 1763250020,
					["type"] = "SESSION_START",
				}, -- [3]
			},
			["explored"] = {
				["scannedAt"] = 1763250028,
				["zones"] = {
					[1426] = {
						["at"] = 1763250028,
						["continent"] = "Eastern Kingdoms",
						["n"] = 0,
						["name"] = "Dun Morogh",
					},
					[1432] = {
						["areas"] = {
							"Thelsamar", -- [1]
							"Silver Stream Mine", -- [2]
						},
						["at"] = 1763250028,
						["continent"] = "Eastern Kingdoms",
						["n"] = 2,
						["name"] = "Loch Modan",
					},
				},
				["zonesScanned"] = 2,
				["zonesWithExploration"] = 1,
			},
			["key"] = ":Pixelpop",
			["lastSeq"] = 1,
			["legacy"] = {
				["points"] = {
					["currencyID"] = 4225,
					["max"] = 10,
					["maxAvailable"] = 10,
					["spent"] = 3,
					["spentInTree"] = 3,
					["unspent"] = 2,
				},
				["track"] = {
					["earned"] = 120,
					["level"] = 3,
					["maxLevel"] = 20,
					["name"] = "Legacy",
					["threshold"] = 500,
					["unlocked"] = true,
					["week"] = 3,
				},
				["trees"] = {
					{
						["configID"] = 62,
						["currency"] = {
							["currencyID"] = 4225,
							["max"] = 10,
							["maxAvailable"] = 10,
							["spent"] = 3,
							["spentInTree"] = 3,
							["unspent"] = 2,
						},
						["key"] = "adventure",
						["name"] = "Legacy Adventure",
						["points"] = 3,
						["talents"] = {
							{
								["max"] = 1,
								["name"] = "Swift Travels",
								["nodeID"] = 110298,
								["rank"] = 1,
								["spellID"] = 1400001,
								["type"] = 0,
							}, -- [1]
							{
								["canBuy"] = true,
								["max"] = 3,
								["name"] = "Gatherer's Fortune",
								["nodeID"] = 110299,
								["rank"] = 2,
								["spellID"] = 1400002,
								["type"] = 0,
							}, -- [2]
							{
								["canBuy"] = true,
								["max"] = 1,
								["name"] = "Hearty Appetite",
								["nodeID"] = 110300,
								["rank"] = 0,
								["spellID"] = 1400003,
								["type"] = 0,
							}, -- [3]
						},
						["treeID"] = 1188,
					}, -- [1]
				},
				["unlocked"] = true,
			},
			["lockouts"] = {
				["list"] = {
					{
						["bosses"] = "2/6",
						["difficulty"] = "Normal",
						["instanceID"] = 36,
						["locked"] = true,
						["name"] = "The Deadmines",
						["resetAt"] = 1763336424,
						["size"] = 5,
					}, -- [1]
				},
				["scannedAt"] = 1763250024,
			},
			["macros"] = {
				["account"] = {
					"Mount", -- [1]
				},
				["capturedAt"] = 1763250003,
				["character"] = {
					"Sheep", -- [1]
				},
				["numAccount"] = 1,
				["numCharacter"] = 1,
			},
			["mailPending"] = {
				["capturedAt"] = 1763250023,
				["hasNew"] = false,
				["senders"] = {
				},
			},
			["reputation"] = {
				["count"] = 4,
				["factions"] = {
					{
						["group"] = "Alliance",
						["id"] = 72,
						["max"] = 9000,
						["min"] = 3000,
						["name"] = "Stormwind",
						["standing"] = 5,
						["value"] = 4000,
						["watched"] = true,
					}, -- [1]
					{
						["group"] = "Alliance",
						["id"] = 47,
						["max"] = 3000,
						["min"] = 0,
						["name"] = "Ironforge",
						["standing"] = 4,
						["value"] = 2500,
					}, -- [2]
					{
						["group"] = "Alliance",
						["id"] = 54,
						["max"] = 21000,
						["min"] = 9000,
						["name"] = "Gnomeregan",
						["standing"] = 6,
						["value"] = 9500,
					}, -- [3]
					{
						["atWar"] = true,
						["group"] = "Other",
						["id"] = 15,
						["max"] = -6000,
						["min"] = -42000,
						["name"] = "Defias Brotherhood",
						["standing"] = 1,
						["value"] = -42000,
					}, -- [4]
				},
				["scannedAt"] = 1763250023,
				["watched"] = 72,
			},
			["sessions"] = {
				{
					["ended"] = 1763250015,
					["events"] = 2,
					["id"] = "1763250000-51ba-1",
					["last"] = 1763250010,
					["level"] = 23,
					["levelEnd"] = 24,
					["money"] = 123456,
					["moneyEnd"] = 123456,
					["start"] = 1763250000,
					["xp"] = 1200,
					["xpEnd"] = 1200,
				}, -- [1]
				{
					["ended"] = 1763250035,
					["events"] = 1,
					["id"] = "1763250020-a117-2",
					["last"] = 1763250020,
					["level"] = 9,
					["levelEnd"] = 9,
					["money"] = 123456,
					["moneyEnd"] = 123456,
					["start"] = 1763250020,
					["xp"] = 1200,
					["xpEnd"] = 1200,
				}, -- [2]
			},
			["snapshot"] = {
				["addonVersion"] = "0.12.0",
				["aurasAt"] = 1763250023,
				["bags"] = {
					["containers"] = {
						["1"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["2"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["3"] = {
							["itemID"] = 828,
							["name"] = "Small Blue Pouch",
							["slots"] = 0,
						},
					},
					["free"] = 25,
					["items"] = {
						[2589] = {
							["count"] = 7,
							["itemID"] = 2589,
							["link"] = "|cff1eff00|Hitem:2589:0:0:0:0:0:0:0:9|h[Linen Cloth]|h|r",
							["name"] = "Linen Cloth",
							["quality"] = 1,
						},
						[3647] = {
							["count"] = 1,
							["equipLoc"] = "INVTYPE_WRIST",
							["ilvl"] = 26,
							["itemID"] = 3647,
							["link"] = "|cff1eff00|Hitem:3647:0:0:0:0:0:0:0:9|h[Bright Bracers]|h|r",
							["name"] = "Bright Bracers",
							["quality"] = 2,
							["reqLevel"] = 21,
							["stats"] = {
								["ITEM_MOD_INTELLECT_SHORT"] = 5,
								["ITEM_MOD_SPIRIT_SHORT"] = 2,
							},
							["subType"] = "Cloth",
						},
						[6948] = {
							["count"] = 1,
							["itemID"] = 6948,
							["link"] = "|cff1eff00|Hitem:6948:0:0:0:0:0:0:0:9|h[Hearthstone]|h|r",
							["name"] = "Hearthstone",
							["quality"] = 1,
						},
					},
					["slots"] = 28,
				},
				["buffs"] = {
					{
						["dur"] = 1800,
						["n"] = "Arcane Intellect",
						["rem"] = 1482,
						["s"] = 1459,
						["self"] = true,
					}, -- [1]
				},
				["capturedAt"] = 1763250035,
				["debuffs"] = {
				},
				["durability"] = {
					["avg"] = 86,
					["broken"] = 0,
					["capturedAt"] = 1763250023,
					["damaged"] = {
						["wrist"] = 86,
					},
					["items"] = 1,
					["min"] = 86,
				},
				["equipment"] = {
					["wrist"] = {
						["dur"] = 30,
						["durMax"] = 35,
						["equipLoc"] = "INVTYPE_WRIST",
						["ilvl"] = 18,
						["itemID"] = 6268,
						["link"] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:9|h[Pioneer Bracers]|h|r",
						["name"] = "Pioneer Bracers",
						["quality"] = 2,
						["reqLevel"] = 13,
						["slot"] = 9,
						["stats"] = {
							["ITEM_MOD_INTELLECT_SHORT"] = 3,
						},
						["subType"] = "Cloth",
					},
				},
				["guild"] = {
					["name"] = "Muffin Mafia",
					["rank"] = "Member",
					["rankIndex"] = 3,
				},
				["hearth"] = "Thelsamar",
				["identity"] = {
					["class"] = "ROGUE",
					["classID"] = 8,
					["client"] = {
						["build"] = "70532",
						["toc"] = 16001,
						["version"] = "1.60.1",
					},
					["faction"] = "Alliance",
					["guild"] = "Muffin Mafia",
					["identitySecret"] = false,
					["name"] = "Pixelpop",
					["race"] = "Gnome",
					["raceID"] = 7,
					["sex"] = 2,
				},
				["level"] = 9,
				["location"] = {
					["inInstance"] = false,
					["instance"] = {
						["difficulty"] = "",
						["difficultyID"] = 0,
						["instanceID"] = 0,
						["maxPlayers"] = 5,
						["name"] = "Loch Modan",
						["type"] = "none",
					},
					["mapID"] = 1432,
					["mapName"] = "Loch Modan",
					["minimap"] = "Thelsamar",
					["subzone"] = "Thelsamar",
					["x"] = 35.12,
					["y"] = 47.21,
					["zone"] = "Loch Modan",
				},
				["maxLevel"] = 60,
				["mode"] = {
					["experiencePreset"] = "enhanced",
					["gameMode"] = 0,
					["gameModeRecordID"] = 18,
				},
				["money"] = 123456,
				["played"] = {
					["at"] = 1763250028,
					["level"] = 3600,
					["total"] = 360000,
				},
				["pvp"] = {
					["flagged"] = true,
					["honor"] = 150,
					["honorLevel"] = 0,
					["honorMax"] = 0,
					["lifetimeHK"] = 12,
					["lifetimeMaxRank"] = 0,
					["rank"] = {
						["earned"] = 0,
						["level"] = 0,
						["maxLevel"] = 14,
						["threshold"] = 100,
						["week"] = 3,
					},
					["season"] = 1,
					["seasonEndsAt"] = 1764978023,
					["sessionDK"] = 0,
					["sessionHK"] = 1,
					["yesterdayDK"] = 0,
					["yesterdayHK"] = 3,
				},
				["quests"] = {
					{
						["complete"] = false,
						["level"] = 20,
						["obj"] = {
							{
								["done"] = false,
								["have"] = 1,
								["need"] = 4,
								["text"] = "Miners' League Crates",
							}, -- [1]
						},
						["questID"] = 307,
						["title"] = "Filthy Paws",
						["zone"] = "Loch Modan",
					}, -- [1]
				},
				["questsCompleted"] = {
					33, -- [1]
					9001, -- [2]
				},
				["questsCompletedAt"] = 1763250020,
				["rested"] = 500,
				["resting"] = false,
				["session"] = "1763250020-a117-2",
				["skills"] = {
					{
						["group"] = "Professions",
						["max"] = 150,
						["name"] = "Tailoring",
						["rank"] = 75,
						["skillID"] = 197,
					}, -- [1]
					{
						["group"] = "Secondary Skills",
						["max"] = 150,
						["name"] = "First Aid",
						["rank"] = 80,
						["skillID"] = 129,
					}, -- [2]
				},
				["spells"] = {
					[116] = {
						["name"] = "Frostbolt",
						["sub"] = "Rank 3",
						["tab"] = "Mage",
					},
					[133] = {
						["name"] = "Fireball",
						["sub"] = "Rank 4",
						["tab"] = "Mage",
					},
				},
				["stats"] = {
					["armor"] = 230,
					["armorParts"] = {
						["base"] = 210,
						["bonus"] = 20,
						["effective"] = 230,
						["real"] = 230,
					},
					["armorPen"] = 0,
					["attackPower"] = 34,
					["attackPowerParts"] = {
						["base"] = 30,
						["neg"] = -2,
						["pos"] = 6,
					},
					["block"] = 0,
					["blockValue"] = 0,
					["capturedAt"] = 1763250023,
					["defense"] = 115,
					["defenseParts"] = {
						["base"] = 115,
						["mod"] = 0,
					},
					["dodge"] = 3.2,
					["expertise"] = {
						["mh"] = 0,
						["oh"] = 0,
						["ranged"] = 0,
					},
					["haste"] = 0,
					["healing"] = 12,
					["health"] = 640,
					["healthNow"] = 512,
					["healthRegen"] = {
						["combat"] = 0,
						["out"] = 0.6,
					},
					["itemLevel"] = 17.9,
					["itemLevelAll"] = 18.4,
					["manaRegen"] = {
						["base"] = 12,
						["casting"] = 2,
						["per"] = "5s",
					},
					["melee"] = {
						["mhMax"] = 31,
						["mhMin"] = 20,
						["mhSpeed"] = 2.9,
						["neg"] = 0,
						["ohMax"] = 14,
						["ohMin"] = 9,
						["ohSpeed"] = 1.8,
						["pct"] = 1,
						["pos"] = 2,
					},
					["meleeCrit"] = 5.1,
					["meleeDamage"] = {
						20, -- [1]
						31, -- [2]
					},
					["meleeHaste"] = 0,
					["meleeHit"] = 0,
					["meleeSpeed"] = 2.9,
					["parry"] = 0,
					["power"] = 910,
					["powerNow"] = 700,
					["powerRegen"] = {
						["base"] = 2.4,
						["casting"] = 0.4,
					},
					["powerToken"] = "MANA",
					["powerType"] = 0,
					["primary"] = {
						["agi"] = {
							["base"] = 25,
							["buff"] = 0,
							["eff"] = 25,
							["neg"] = 0,
							["pos"] = 0,
						},
						["int"] = {
							["base"] = 70,
							["buff"] = 8,
							["eff"] = 78,
							["neg"] = 0,
							["pos"] = 8,
						},
						["spi"] = {
							["base"] = 60,
							["buff"] = 2,
							["eff"] = 62,
							["neg"] = 0,
							["pos"] = 2,
						},
						["sta"] = {
							["base"] = 38,
							["buff"] = 2,
							["eff"] = 40,
							["neg"] = 0,
							["pos"] = 2,
						},
						["str"] = {
							["base"] = 20,
							["buff"] = 2,
							["eff"] = 22,
							["neg"] = 0,
							["pos"] = 2,
						},
					},
					["ranged"] = {
						["max"] = 19,
						["min"] = 11,
						["neg"] = 0,
						["pct"] = 1,
						["pos"] = 0,
						["speed"] = 2.6,
					},
					["rangedAttackPower"] = 10,
					["rangedAttackPowerParts"] = {
						["base"] = 10,
						["neg"] = 0,
						["pos"] = 0,
					},
					["rangedCrit"] = 5.1,
					["rangedHaste"] = 0,
					["rangedHit"] = 1,
					["ratings"] = {
						["critSpell"] = {
							["bonus"] = 0.64,
							["rating"] = 14,
						},
						["hitMelee"] = {
							["bonus"] = 0.8,
							["rating"] = 12,
						},
					},
					["resist"] = {
						["frost"] = 10,
					},
					["resistParts"] = {
						["frost"] = {
							["base"] = 0,
							["bonus"] = 10,
							["total"] = 10,
						},
					},
					["speed"] = {
						["flight"] = 7,
						["run"] = 7,
						["swim"] = 4.72,
					},
					["spellCrit"] = 4.5,
					["spellHaste"] = 0,
					["spellHit"] = 3,
					["spellPen"] = 0,
					["spellPower"] = {
						["arcane"] = 12,
						["fire"] = 12,
						["frost"] = 28,
						["holy"] = 12,
						["nature"] = 12,
						["shadow"] = 12,
					},
					["spellPowerMax"] = 28,
				},
				["talentPointsUnspent"] = 1,
				["talents"] = {
					["system"] = "classic",
					["trees"] = {
						{
							["name"] = "Arcane",
							["points"] = 2,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 2,
									["name"] = "Arcane Subtlety",
									["rank"] = 2,
									["tier"] = 1,
								}, -- [1]
							},
						}, -- [1]
						{
							["name"] = "Fire",
							["points"] = 5,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 5,
									["name"] = "Improved Fireball",
									["rank"] = 5,
									["tier"] = 1,
								}, -- [1]
								{
									["col"] = 2,
									["max"] = 5,
									["name"] = "Impact",
									["rank"] = 0,
									["tier"] = 1,
								}, -- [2]
							},
						}, -- [2]
					},
					["unspent"] = 1,
				},
				["xp"] = 1200,
				["xpMax"] = 13000,
			},
			["statistics"] = {
				["count"] = 2,
				["scannedAt"] = 1763250035,
				["values"] = {
					[60001] = {
						["c"] = "Character",
						["n"] = "Total deaths",
						["v"] = 12,
					},
					[60003] = {
						["c"] = "Character",
						["n"] = "Creatures killed",
						["v"] = 347,
					},
				},
			},
			["titles"] = {
				["count"] = 1,
				["current"] = 1,
				["currentName"] = "Private %s",
				["known"] = {
					"Private %s", -- [1]
				},
				["scannedAt"] = 1763250023,
			},
		},
		["Player-9999-0000A1B2"] = {
			["achievements"] = {
				["categories"] = {
					[15579] = {
						["done"] = 1,
						["n"] = 2,
						["name"] = "Mage Challenges",
						["parent"] = -1,
					},
					[15600] = {
						["done"] = 0,
						["n"] = 1,
						["name"] = "Exploration",
						["parent"] = -1,
					},
				},
				["earned"] = 1,
				["earnedAccount"] = 2,
				["list"] = {
					[50001] = {
						["c"] = 15579,
						["d"] = "2026-11-12",
						["done"] = true,
						["lp"] = 5,
						["n"] = "Frost Adept",
					},
					[50002] = {
						["c"] = 15579,
						["lp"] = 10,
						["n"] = "Polymorph Master",
						["q"] = "1/2",
						["todo"] = {
							"Polymorph a humanoid", -- [1]
						},
					},
					[50003] = {
						["account"] = true,
						["c"] = 15600,
						["d"] = "2026-10-01",
						["n"] = "Explore Loch Modan",
						["p"] = 5,
					},
				},
				["points"] = 15,
				["scannedAt"] = 1763250082,
				["total"] = 3,
			},
			["actionbars"] = {
				["capturedAt"] = 1763250043,
				["slots"] = {
					{
						["id"] = 133,
						["name"] = "Fireball",
						["type"] = "spell",
					}, -- [1]
					{
						["id"] = 2589,
						["name"] = "Linen Cloth",
						["type"] = "item",
					}, -- [2]
					{
						["id"] = 121,
						["name"] = "Sheep",
						["type"] = "macro",
					}, -- [3]
				},
			},
			["addons"] = {
				["capturedAt"] = 1763250040,
				["count"] = 3,
				["list"] = {
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "ForeverScribe",
						["title"] = "ForeverScribe",
						["version"] = "0.3.0",
					}, -- [1]
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "Polestar",
						["title"] = "Polestar",
						["version"] = "1.4.2",
					}, -- [2]
					{
						["loadable"] = false,
						["loaded"] = false,
						["name"] = "OldThing",
						["reason"] = "DISABLED",
						["title"] = "Old Thing",
					}, -- [3]
				},
			},
			["bindings"] = {
				["capturedAt"] = 1763250043,
				["list"] = {
					{
						["action"] = "MOVEFORWARD",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "W",
						["key2"] = "UP",
					}, -- [1]
					{
						["action"] = "JUMP",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "SPACE",
					}, -- [2]
				},
			},
			["collections"] = {
				["mounts"] = {
					[11] = {
						["n"] = "Black Ram",
						["s"] = 6896,
					},
				},
				["numMounts"] = 1,
				["numPets"] = 1,
				["numToys"] = 1,
				["pets"] = {
					{
						["l"] = 1,
						["n"] = "Mechanical Squirrel",
						["s"] = 40,
					}, -- [1]
				},
				["scannedAt"] = 1763250070,
				["toys"] = {
					[1973] = "Orb of Deception",
				},
			},
			["currencies"] = {
				["list"] = {
					{
						["group"] = "Player vs. Player",
						["id"] = 1901,
						["max"] = 75000,
						["name"] = "Honor Points",
						["qty"] = 150,
					}, -- [1]
					{
						["group"] = "Legacy",
						["id"] = 4300,
						["name"] = "Legacy Marks",
						["qty"] = 3,
					}, -- [2]
				},
				["scannedAt"] = 1763250070,
			},
			["equipSlots"] = {
				[9] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:25|h[Pioneer Bracers]|h|r",
			},
			["equipmentSets"] = {
				["scannedAt"] = 1763250043,
				["sets"] = {
				},
			},
			["events"] = {
				{
					["confidence"] = "high",
					["ctx"] = {
						["lvl"] = 25,
						["map"] = 1432,
						["zone"] = "Loch Modan",
					},
					["id"] = "1763250040-2070-3:1",
					["payload"] = {
						["level"] = 25,
						["money"] = 123456,
						["version"] = "0.12.0",
						["zone"] = "Loch Modan",
					},
					["schema"] = 1,
					["source"] = "addon",
					["t"] = 1763250040,
					["type"] = "SESSION_START",
				}, -- [1]
			},
			["explored"] = {
				["scannedAt"] = 1763250075,
				["zones"] = {
					[1426] = {
						["at"] = 1763250075,
						["continent"] = "Eastern Kingdoms",
						["n"] = 0,
						["name"] = "Dun Morogh",
					},
					[1432] = {
						["areas"] = {
							"Thelsamar", -- [1]
							"Silver Stream Mine", -- [2]
						},
						["at"] = 1763250075,
						["continent"] = "Eastern Kingdoms",
						["n"] = 2,
						["name"] = "Loch Modan",
					},
				},
				["zonesScanned"] = 2,
				["zonesWithExploration"] = 1,
			},
			["key"] = "Player-9999-0000A1B2",
			["lastSeq"] = 1,
			["legacy"] = {
				["points"] = {
					["currencyID"] = 4225,
					["max"] = 10,
					["maxAvailable"] = 10,
					["spent"] = 3,
					["spentInTree"] = 3,
					["unspent"] = 2,
				},
				["track"] = {
					["earned"] = 120,
					["level"] = 3,
					["maxLevel"] = 20,
					["name"] = "Legacy",
					["threshold"] = 500,
					["unlocked"] = true,
					["week"] = 3,
				},
				["trees"] = {
					{
						["configID"] = 62,
						["currency"] = {
							["currencyID"] = 4225,
							["max"] = 10,
							["maxAvailable"] = 10,
							["spent"] = 3,
							["spentInTree"] = 3,
							["unspent"] = 2,
						},
						["key"] = "adventure",
						["name"] = "Legacy Adventure",
						["points"] = 3,
						["talents"] = {
							{
								["max"] = 1,
								["name"] = "Swift Travels",
								["nodeID"] = 110298,
								["rank"] = 1,
								["spellID"] = 1400001,
								["type"] = 0,
							}, -- [1]
							{
								["canBuy"] = true,
								["max"] = 3,
								["name"] = "Gatherer's Fortune",
								["nodeID"] = 110299,
								["rank"] = 2,
								["spellID"] = 1400002,
								["type"] = 0,
							}, -- [2]
							{
								["canBuy"] = true,
								["max"] = 1,
								["name"] = "Hearty Appetite",
								["nodeID"] = 110300,
								["rank"] = 0,
								["spellID"] = 1400003,
								["type"] = 0,
							}, -- [3]
						},
						["treeID"] = 1188,
					}, -- [1]
				},
				["unlocked"] = true,
			},
			["lockouts"] = {
				["list"] = {
					{
						["bosses"] = "2/6",
						["difficulty"] = "Normal",
						["instanceID"] = 36,
						["locked"] = true,
						["name"] = "The Deadmines",
						["resetAt"] = 1763336471,
						["size"] = 5,
					}, -- [1]
				},
				["scannedAt"] = 1763250071,
			},
			["macros"] = {
				["account"] = {
					"Mount", -- [1]
				},
				["capturedAt"] = 1763250043,
				["character"] = {
					"Sheep", -- [1]
				},
				["numAccount"] = 1,
				["numCharacter"] = 1,
			},
			["mailPending"] = {
				["capturedAt"] = 1763250070,
				["hasNew"] = false,
				["senders"] = {
				},
			},
			["questTitles"] = {
				[33] = "Collecting Kelp",
				[783] = "A Threat Within",
			},
			["reputation"] = {
				["count"] = 4,
				["factions"] = {
					{
						["group"] = "Alliance",
						["id"] = 72,
						["max"] = 9000,
						["min"] = 3000,
						["name"] = "Stormwind",
						["standing"] = 5,
						["value"] = 4000,
						["watched"] = true,
					}, -- [1]
					{
						["group"] = "Alliance",
						["id"] = 47,
						["max"] = 3000,
						["min"] = 0,
						["name"] = "Ironforge",
						["standing"] = 4,
						["value"] = 2500,
					}, -- [2]
					{
						["group"] = "Alliance",
						["id"] = 54,
						["max"] = 21000,
						["min"] = 9000,
						["name"] = "Gnomeregan",
						["standing"] = 6,
						["value"] = 9500,
					}, -- [3]
					{
						["atWar"] = true,
						["group"] = "Other",
						["id"] = 15,
						["max"] = -6000,
						["min"] = -42000,
						["name"] = "Defias Brotherhood",
						["standing"] = 1,
						["value"] = -42000,
					}, -- [4]
				},
				["scannedAt"] = 1763250070,
				["watched"] = 72,
			},
			["sessions"] = {
				{
					["ended"] = 1763250120,
					["events"] = 1,
					["id"] = "1763250040-2070-3",
					["last"] = 1763250040,
					["level"] = 25,
					["levelEnd"] = 25,
					["money"] = 123456,
					["moneyEnd"] = 123456,
					["start"] = 1763250040,
					["xp"] = 1200,
					["xpEnd"] = 1200,
				}, -- [1]
			},
			["snapshot"] = {
				["addonVersion"] = "0.12.0",
				["aurasAt"] = 1763250070,
				["bags"] = {
					["containers"] = {
						["1"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["2"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["3"] = {
							["itemID"] = 828,
							["name"] = "Small Blue Pouch",
							["slots"] = 0,
						},
					},
					["free"] = 25,
					["items"] = {
						[2589] = {
							["count"] = 7,
							["itemID"] = 2589,
							["link"] = "|cff1eff00|Hitem:2589:0:0:0:0:0:0:0:25|h[Linen Cloth]|h|r",
							["name"] = "Linen Cloth",
							["quality"] = 1,
						},
						[3647] = {
							["count"] = 1,
							["equipLoc"] = "INVTYPE_WRIST",
							["ilvl"] = 26,
							["itemID"] = 3647,
							["link"] = "|cff1eff00|Hitem:3647:0:0:0:0:0:0:0:25|h[Bright Bracers]|h|r",
							["name"] = "Bright Bracers",
							["quality"] = 2,
							["reqLevel"] = 21,
							["stats"] = {
								["ITEM_MOD_INTELLECT_SHORT"] = 5,
								["ITEM_MOD_SPIRIT_SHORT"] = 2,
							},
							["subType"] = "Cloth",
						},
						[6948] = {
							["count"] = 1,
							["itemID"] = 6948,
							["link"] = "|cff1eff00|Hitem:6948:0:0:0:0:0:0:0:25|h[Hearthstone]|h|r",
							["name"] = "Hearthstone",
							["quality"] = 1,
						},
					},
					["slots"] = 28,
				},
				["buffs"] = {
					{
						["dur"] = 1800,
						["n"] = "Arcane Intellect",
						["rem"] = 1440,
						["s"] = 1459,
						["self"] = true,
					}, -- [1]
				},
				["capturedAt"] = 1763250120,
				["debuffs"] = {
				},
				["durability"] = {
					["avg"] = 86,
					["broken"] = 0,
					["capturedAt"] = 1763250070,
					["damaged"] = {
						["wrist"] = 86,
					},
					["items"] = 1,
					["min"] = 86,
				},
				["equipment"] = {
					["wrist"] = {
						["dur"] = 30,
						["durMax"] = 35,
						["equipLoc"] = "INVTYPE_WRIST",
						["ilvl"] = 18,
						["itemID"] = 6268,
						["link"] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:25|h[Pioneer Bracers]|h|r",
						["name"] = "Pioneer Bracers",
						["quality"] = 2,
						["reqLevel"] = 13,
						["slot"] = 9,
						["stats"] = {
							["ITEM_MOD_INTELLECT_SHORT"] = 3,
						},
						["subType"] = "Cloth",
					},
				},
				["guild"] = {
					["name"] = "Muffin Mafia",
					["rank"] = "Member",
					["rankIndex"] = 3,
				},
				["hearth"] = "Thelsamar",
				["identity"] = {
					["class"] = "MAGE",
					["classID"] = 8,
					["client"] = {
						["build"] = "70532",
						["toc"] = 16001,
						["version"] = "1.60.1",
					},
					["faction"] = "Alliance",
					["guid"] = "Player-9999-0000A1B2",
					["guild"] = "Muffin Mafia",
					["identitySecret"] = false,
					["name"] = "Pixelpop",
					["race"] = "Gnome",
					["raceID"] = 7,
					["realmID"] = 9999,
					["sex"] = 2,
					["surname"] = "Sparkwick",
				},
				["level"] = 25,
				["location"] = {
					["inInstance"] = false,
					["instance"] = {
						["difficulty"] = "",
						["difficultyID"] = 0,
						["instanceID"] = 0,
						["maxPlayers"] = 5,
						["name"] = "Loch Modan",
						["type"] = "none",
					},
					["mapID"] = 1432,
					["mapName"] = "Loch Modan",
					["minimap"] = "Thelsamar",
					["subzone"] = "Thelsamar",
					["x"] = 35.12,
					["y"] = 47.21,
					["zone"] = "Loch Modan",
				},
				["maxLevel"] = 60,
				["mode"] = {
					["experiencePreset"] = "enhanced",
					["gameMode"] = 0,
					["gameModeRecordID"] = 18,
				},
				["money"] = 123456,
				["played"] = {
					["at"] = 1763250048,
					["level"] = 3600,
					["total"] = 360000,
				},
				["pvp"] = {
					["flagged"] = true,
					["honor"] = 150,
					["honorLevel"] = 0,
					["honorMax"] = 0,
					["lifetimeHK"] = 12,
					["lifetimeMaxRank"] = 0,
					["rank"] = {
						["earned"] = 0,
						["level"] = 0,
						["maxLevel"] = 14,
						["threshold"] = 100,
						["week"] = 3,
					},
					["season"] = 1,
					["seasonEndsAt"] = 1764978070,
					["sessionDK"] = 0,
					["sessionHK"] = 1,
					["yesterdayDK"] = 0,
					["yesterdayHK"] = 3,
				},
				["quests"] = {
					{
						["complete"] = false,
						["level"] = 20,
						["obj"] = {
							{
								["done"] = false,
								["have"] = 1,
								["need"] = 4,
								["text"] = "Miners' League Crates",
							}, -- [1]
						},
						["questID"] = 307,
						["title"] = "Filthy Paws",
						["zone"] = "Loch Modan",
					}, -- [1]
				},
				["questsCompleted"] = {
					7, -- [1]
					33, -- [2]
					783, -- [3]
				},
				["questsCompletedAt"] = 1763250040,
				["rested"] = 500,
				["resting"] = false,
				["session"] = "1763250040-2070-3",
				["skills"] = {
					{
						["group"] = "Professions",
						["max"] = 150,
						["name"] = "Tailoring",
						["rank"] = 75,
						["skillID"] = 197,
					}, -- [1]
					{
						["group"] = "Secondary Skills",
						["max"] = 150,
						["name"] = "First Aid",
						["rank"] = 80,
						["skillID"] = 129,
					}, -- [2]
				},
				["spells"] = {
					[116] = {
						["name"] = "Frostbolt",
						["sub"] = "Rank 3",
						["tab"] = "Mage",
					},
					[133] = {
						["name"] = "Fireball",
						["sub"] = "Rank 4",
						["tab"] = "Mage",
					},
				},
				["stats"] = {
					["armor"] = 230,
					["armorParts"] = {
						["base"] = 210,
						["bonus"] = 20,
						["effective"] = 230,
						["real"] = 230,
					},
					["armorPen"] = 0,
					["attackPower"] = 34,
					["attackPowerParts"] = {
						["base"] = 30,
						["neg"] = -2,
						["pos"] = 6,
					},
					["block"] = 0,
					["blockValue"] = 0,
					["capturedAt"] = 1763250070,
					["defense"] = 115,
					["defenseParts"] = {
						["base"] = 115,
						["mod"] = 0,
					},
					["dodge"] = 3.2,
					["expertise"] = {
						["mh"] = 0,
						["oh"] = 0,
						["ranged"] = 0,
					},
					["haste"] = 0,
					["healing"] = 12,
					["health"] = 640,
					["healthNow"] = 512,
					["healthRegen"] = {
						["combat"] = 0,
						["out"] = 0.6,
					},
					["itemLevel"] = 17.9,
					["itemLevelAll"] = 18.4,
					["manaRegen"] = {
						["base"] = 12,
						["casting"] = 2,
						["per"] = "5s",
					},
					["melee"] = {
						["mhMax"] = 31,
						["mhMin"] = 20,
						["mhSpeed"] = 2.9,
						["neg"] = 0,
						["ohMax"] = 14,
						["ohMin"] = 9,
						["ohSpeed"] = 1.8,
						["pct"] = 1,
						["pos"] = 2,
					},
					["meleeCrit"] = 5.1,
					["meleeDamage"] = {
						20, -- [1]
						31, -- [2]
					},
					["meleeHaste"] = 0,
					["meleeHit"] = 0,
					["meleeSpeed"] = 2.9,
					["parry"] = 0,
					["power"] = 910,
					["powerNow"] = 700,
					["powerRegen"] = {
						["base"] = 2.4,
						["casting"] = 0.4,
					},
					["powerToken"] = "MANA",
					["powerType"] = 0,
					["primary"] = {
						["agi"] = {
							["base"] = 25,
							["buff"] = 0,
							["eff"] = 25,
							["neg"] = 0,
							["pos"] = 0,
						},
						["int"] = {
							["base"] = 70,
							["buff"] = 8,
							["eff"] = 78,
							["neg"] = 0,
							["pos"] = 8,
						},
						["spi"] = {
							["base"] = 60,
							["buff"] = 2,
							["eff"] = 62,
							["neg"] = 0,
							["pos"] = 2,
						},
						["sta"] = {
							["base"] = 38,
							["buff"] = 2,
							["eff"] = 40,
							["neg"] = 0,
							["pos"] = 2,
						},
						["str"] = {
							["base"] = 20,
							["buff"] = 2,
							["eff"] = 22,
							["neg"] = 0,
							["pos"] = 2,
						},
					},
					["ranged"] = {
						["max"] = 19,
						["min"] = 11,
						["neg"] = 0,
						["pct"] = 1,
						["pos"] = 0,
						["speed"] = 2.6,
					},
					["rangedAttackPower"] = 10,
					["rangedAttackPowerParts"] = {
						["base"] = 10,
						["neg"] = 0,
						["pos"] = 0,
					},
					["rangedCrit"] = 5.1,
					["rangedHaste"] = 0,
					["rangedHit"] = 1,
					["ratings"] = {
						["critSpell"] = {
							["bonus"] = 0.64,
							["rating"] = 14,
						},
						["hitMelee"] = {
							["bonus"] = 0.8,
							["rating"] = 12,
						},
					},
					["resist"] = {
						["frost"] = 10,
					},
					["resistParts"] = {
						["frost"] = {
							["base"] = 0,
							["bonus"] = 10,
							["total"] = 10,
						},
					},
					["speed"] = {
						["flight"] = 7,
						["run"] = 7,
						["swim"] = 4.72,
					},
					["spellCrit"] = 4.5,
					["spellHaste"] = 0,
					["spellHit"] = 3,
					["spellPen"] = 0,
					["spellPower"] = {
						["arcane"] = 12,
						["fire"] = 12,
						["frost"] = 28,
						["holy"] = 12,
						["nature"] = 12,
						["shadow"] = 12,
					},
					["spellPowerMax"] = 28,
				},
				["talentPointsUnspent"] = 1,
				["talents"] = {
					["system"] = "classic",
					["trees"] = {
						{
							["name"] = "Arcane",
							["points"] = 2,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 2,
									["name"] = "Arcane Subtlety",
									["rank"] = 2,
									["tier"] = 1,
								}, -- [1]
							},
						}, -- [1]
						{
							["name"] = "Fire",
							["points"] = 5,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 5,
									["name"] = "Improved Fireball",
									["rank"] = 5,
									["tier"] = 1,
								}, -- [1]
								{
									["col"] = 2,
									["max"] = 5,
									["name"] = "Impact",
									["rank"] = 0,
									["tier"] = 1,
								}, -- [2]
							},
						}, -- [2]
					},
					["unspent"] = 1,
				},
				["xp"] = 1200,
				["xpMax"] = 13000,
			},
			["statistics"] = {
				["count"] = 2,
				["scannedAt"] = 1763250082,
				["values"] = {
					[60001] = {
						["c"] = "Character",
						["n"] = "Total deaths",
						["v"] = 12,
					},
					[60003] = {
						["c"] = "Character",
						["n"] = "Creatures killed",
						["v"] = 347,
					},
				},
			},
			["titles"] = {
				["count"] = 1,
				["current"] = 1,
				["currentName"] = "Private %s",
				["known"] = {
					"Private %s", -- [1]
				},
				["scannedAt"] = 1763250070,
			},
		},
		["Player-9999-0000C3D4"] = {
			["achievements"] = {
				["categories"] = {
					[15579] = {
						["done"] = 1,
						["n"] = 2,
						["name"] = "Mage Challenges",
						["parent"] = -1,
					},
					[15600] = {
						["done"] = 0,
						["n"] = 1,
						["name"] = "Exploration",
						["parent"] = -1,
					},
				},
				["earned"] = 1,
				["earnedAccount"] = 2,
				["list"] = {
					[50001] = {
						["c"] = 15579,
						["d"] = "2026-11-12",
						["done"] = true,
						["lp"] = 5,
						["n"] = "Frost Adept",
					},
					[50002] = {
						["c"] = 15579,
						["lp"] = 10,
						["n"] = "Polymorph Master",
						["q"] = "1/2",
						["todo"] = {
							"Polymorph a humanoid", -- [1]
						},
					},
					[50003] = {
						["account"] = true,
						["c"] = 15600,
						["d"] = "2026-10-01",
						["n"] = "Explore Loch Modan",
						["p"] = 5,
					},
				},
				["points"] = 15,
				["scannedAt"] = 1763250140,
				["total"] = 3,
			},
			["actionbars"] = {
				["capturedAt"] = 1763250128,
				["slots"] = {
					{
						["id"] = 133,
						["name"] = "Fireball",
						["type"] = "spell",
					}, -- [1]
					{
						["id"] = 2589,
						["name"] = "Linen Cloth",
						["type"] = "item",
					}, -- [2]
					{
						["id"] = 121,
						["name"] = "Sheep",
						["type"] = "macro",
					}, -- [3]
				},
			},
			["addons"] = {
				["capturedAt"] = 1763250125,
				["count"] = 3,
				["list"] = {
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "ForeverScribe",
						["title"] = "ForeverScribe",
						["version"] = "0.3.0",
					}, -- [1]
					{
						["enabled"] = true,
						["loadable"] = true,
						["loaded"] = true,
						["name"] = "Polestar",
						["title"] = "Polestar",
						["version"] = "1.4.2",
					}, -- [2]
					{
						["loadable"] = false,
						["loaded"] = false,
						["name"] = "OldThing",
						["reason"] = "DISABLED",
						["title"] = "Old Thing",
					}, -- [3]
				},
			},
			["bindings"] = {
				["capturedAt"] = 1763250128,
				["list"] = {
					{
						["action"] = "MOVEFORWARD",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "W",
						["key2"] = "UP",
					}, -- [1]
					{
						["action"] = "JUMP",
						["cat"] = "BINDING_HEADER_MOVEMENT",
						["key1"] = "SPACE",
					}, -- [2]
				},
			},
			["collections"] = {
				["mounts"] = {
					[11] = {
						["n"] = "Black Ram",
						["s"] = 6896,
					},
				},
				["numMounts"] = 1,
				["numPets"] = 1,
				["numToys"] = 1,
				["pets"] = {
					{
						["l"] = 1,
						["n"] = "Mechanical Squirrel",
						["s"] = 40,
					}, -- [1]
				},
				["scannedAt"] = 1763250128,
				["toys"] = {
					[1973] = "Orb of Deception",
				},
			},
			["currencies"] = {
				["list"] = {
					{
						["group"] = "Player vs. Player",
						["id"] = 1901,
						["max"] = 75000,
						["name"] = "Honor Points",
						["qty"] = 150,
					}, -- [1]
					{
						["group"] = "Legacy",
						["id"] = 4300,
						["name"] = "Legacy Marks",
						["qty"] = 3,
					}, -- [2]
				},
				["scannedAt"] = 1763250128,
			},
			["equipSlots"] = {
				[9] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:10|h[Pioneer Bracers]|h|r",
			},
			["equipmentSets"] = {
				["scannedAt"] = 1763250128,
				["sets"] = {
				},
			},
			["events"] = {
				{
					["confidence"] = "high",
					["ctx"] = {
						["lvl"] = 10,
						["map"] = 1432,
						["zone"] = "Loch Modan",
					},
					["id"] = "1763250125-a6b8-4:1",
					["payload"] = {
						["level"] = 10,
						["money"] = 123456,
						["version"] = "0.12.0",
						["zone"] = "Loch Modan",
					},
					["schema"] = 1,
					["source"] = "addon",
					["t"] = 1763250125,
					["type"] = "SESSION_START",
				}, -- [1]
			},
			["explored"] = {
				["scannedAt"] = 1763250133,
				["zones"] = {
					[1426] = {
						["at"] = 1763250133,
						["continent"] = "Eastern Kingdoms",
						["n"] = 0,
						["name"] = "Dun Morogh",
					},
					[1432] = {
						["areas"] = {
							"Thelsamar", -- [1]
							"Silver Stream Mine", -- [2]
						},
						["at"] = 1763250133,
						["continent"] = "Eastern Kingdoms",
						["n"] = 2,
						["name"] = "Loch Modan",
					},
				},
				["zonesScanned"] = 2,
				["zonesWithExploration"] = 1,
			},
			["key"] = "Player-9999-0000C3D4",
			["lastSeq"] = 1,
			["legacy"] = {
				["points"] = {
					["currencyID"] = 4225,
					["max"] = 10,
					["maxAvailable"] = 10,
					["spent"] = 3,
					["spentInTree"] = 3,
					["unspent"] = 2,
				},
				["track"] = {
					["earned"] = 120,
					["level"] = 3,
					["maxLevel"] = 20,
					["name"] = "Legacy",
					["threshold"] = 500,
					["unlocked"] = true,
					["week"] = 3,
				},
				["trees"] = {
					{
						["configID"] = 62,
						["currency"] = {
							["currencyID"] = 4225,
							["max"] = 10,
							["maxAvailable"] = 10,
							["spent"] = 3,
							["spentInTree"] = 3,
							["unspent"] = 2,
						},
						["key"] = "adventure",
						["name"] = "Legacy Adventure",
						["points"] = 3,
						["talents"] = {
							{
								["max"] = 1,
								["name"] = "Swift Travels",
								["nodeID"] = 110298,
								["rank"] = 1,
								["spellID"] = 1400001,
								["type"] = 0,
							}, -- [1]
							{
								["canBuy"] = true,
								["max"] = 3,
								["name"] = "Gatherer's Fortune",
								["nodeID"] = 110299,
								["rank"] = 2,
								["spellID"] = 1400002,
								["type"] = 0,
							}, -- [2]
							{
								["canBuy"] = true,
								["max"] = 1,
								["name"] = "Hearty Appetite",
								["nodeID"] = 110300,
								["rank"] = 0,
								["spellID"] = 1400003,
								["type"] = 0,
							}, -- [3]
						},
						["treeID"] = 1188,
					}, -- [1]
				},
				["unlocked"] = true,
			},
			["lockouts"] = {
				["list"] = {
					{
						["bosses"] = "2/6",
						["difficulty"] = "Normal",
						["instanceID"] = 36,
						["locked"] = true,
						["name"] = "The Deadmines",
						["resetAt"] = 1763336529,
						["size"] = 5,
					}, -- [1]
				},
				["scannedAt"] = 1763250129,
			},
			["macros"] = {
				["account"] = {
					"Mount", -- [1]
				},
				["capturedAt"] = 1763250128,
				["character"] = {
					"Sheep", -- [1]
				},
				["numAccount"] = 1,
				["numCharacter"] = 1,
			},
			["mailPending"] = {
				["capturedAt"] = 1763250128,
				["hasNew"] = false,
				["senders"] = {
				},
			},
			["reputation"] = {
				["count"] = 4,
				["factions"] = {
					{
						["group"] = "Alliance",
						["id"] = 72,
						["max"] = 9000,
						["min"] = 3000,
						["name"] = "Stormwind",
						["standing"] = 5,
						["value"] = 4000,
						["watched"] = true,
					}, -- [1]
					{
						["group"] = "Alliance",
						["id"] = 47,
						["max"] = 3000,
						["min"] = 0,
						["name"] = "Ironforge",
						["standing"] = 4,
						["value"] = 2500,
					}, -- [2]
					{
						["group"] = "Alliance",
						["id"] = 54,
						["max"] = 21000,
						["min"] = 9000,
						["name"] = "Gnomeregan",
						["standing"] = 6,
						["value"] = 9500,
					}, -- [3]
					{
						["atWar"] = true,
						["group"] = "Other",
						["id"] = 15,
						["max"] = -6000,
						["min"] = -42000,
						["name"] = "Defias Brotherhood",
						["standing"] = 1,
						["value"] = -42000,
					}, -- [4]
				},
				["scannedAt"] = 1763250128,
				["watched"] = 72,
			},
			["sessions"] = {
				{
					["events"] = 1,
					["id"] = "1763250125-a6b8-4",
					["last"] = 1763250125,
					["level"] = 10,
					["money"] = 123456,
					["start"] = 1763250125,
					["xp"] = 1200,
				}, -- [1]
			},
			["snapshot"] = {
				["addonVersion"] = "0.12.0",
				["aurasAt"] = 1763250128,
				["bags"] = {
					["containers"] = {
						["1"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["2"] = {
							["itemID"] = 4245,
							["name"] = "Small Silk Pack",
							["slots"] = 6,
						},
						["3"] = {
							["itemID"] = 828,
							["name"] = "Small Blue Pouch",
							["slots"] = 0,
						},
					},
					["free"] = 25,
					["items"] = {
						[2589] = {
							["count"] = 7,
							["itemID"] = 2589,
							["link"] = "|cff1eff00|Hitem:2589:0:0:0:0:0:0:0:10|h[Linen Cloth]|h|r",
							["name"] = "Linen Cloth",
							["quality"] = 1,
						},
						[3647] = {
							["count"] = 1,
							["equipLoc"] = "INVTYPE_WRIST",
							["ilvl"] = 26,
							["itemID"] = 3647,
							["link"] = "|cff1eff00|Hitem:3647:0:0:0:0:0:0:0:10|h[Bright Bracers]|h|r",
							["name"] = "Bright Bracers",
							["quality"] = 2,
							["reqLevel"] = 21,
							["stats"] = {
								["ITEM_MOD_INTELLECT_SHORT"] = 5,
								["ITEM_MOD_SPIRIT_SHORT"] = 2,
							},
							["subType"] = "Cloth",
						},
						[6948] = {
							["count"] = 1,
							["itemID"] = 6948,
							["link"] = "|cff1eff00|Hitem:6948:0:0:0:0:0:0:0:10|h[Hearthstone]|h|r",
							["name"] = "Hearthstone",
							["quality"] = 1,
						},
					},
					["slots"] = 28,
				},
				["buffs"] = {
					{
						["dur"] = 1800,
						["n"] = "Arcane Intellect",
						["rem"] = 1387,
						["s"] = 1459,
						["self"] = true,
					}, -- [1]
				},
				["capturedAt"] = 1763250125,
				["debuffs"] = {
				},
				["durability"] = {
					["avg"] = 86,
					["broken"] = 0,
					["capturedAt"] = 1763250128,
					["damaged"] = {
						["wrist"] = 86,
					},
					["items"] = 1,
					["min"] = 86,
				},
				["equipment"] = {
					["wrist"] = {
						["dur"] = 30,
						["durMax"] = 35,
						["equipLoc"] = "INVTYPE_WRIST",
						["ilvl"] = 18,
						["itemID"] = 6268,
						["link"] = "|cff1eff00|Hitem:6268:0:0:0:0:0:0:0:10|h[Pioneer Bracers]|h|r",
						["name"] = "Pioneer Bracers",
						["quality"] = 2,
						["reqLevel"] = 13,
						["slot"] = 9,
						["stats"] = {
							["ITEM_MOD_INTELLECT_SHORT"] = 3,
						},
						["subType"] = "Cloth",
					},
				},
				["guild"] = {
					["name"] = "Muffin Mafia",
					["rank"] = "Member",
					["rankIndex"] = 3,
				},
				["hearth"] = "Thelsamar",
				["identity"] = {
					["class"] = "ROGUE",
					["classID"] = 8,
					["client"] = {
						["build"] = "70532",
						["toc"] = 16001,
						["version"] = "1.60.1",
					},
					["faction"] = "Alliance",
					["guid"] = "Player-9999-0000C3D4",
					["guild"] = "Muffin Mafia",
					["identitySecret"] = false,
					["name"] = "Pixelpop",
					["race"] = "Gnome",
					["raceID"] = 7,
					["realmID"] = 9999,
					["sex"] = 2,
					["surname"] = "Quickstep",
				},
				["level"] = 10,
				["location"] = {
					["inInstance"] = false,
					["instance"] = {
						["difficulty"] = "",
						["difficultyID"] = 0,
						["instanceID"] = 0,
						["maxPlayers"] = 5,
						["name"] = "Loch Modan",
						["type"] = "none",
					},
					["mapID"] = 1432,
					["mapName"] = "Loch Modan",
					["minimap"] = "Thelsamar",
					["subzone"] = "Thelsamar",
					["x"] = 35.12,
					["y"] = 47.21,
					["zone"] = "Loch Modan",
				},
				["maxLevel"] = 60,
				["mode"] = {
					["experiencePreset"] = "enhanced",
					["gameMode"] = 0,
					["gameModeRecordID"] = 18,
				},
				["money"] = 123456,
				["played"] = {
					["at"] = 1763250133,
					["level"] = 3600,
					["total"] = 360000,
				},
				["pvp"] = {
					["flagged"] = true,
					["honor"] = 150,
					["honorLevel"] = 0,
					["honorMax"] = 0,
					["lifetimeHK"] = 12,
					["lifetimeMaxRank"] = 0,
					["rank"] = {
						["earned"] = 0,
						["level"] = 0,
						["maxLevel"] = 14,
						["threshold"] = 100,
						["week"] = 3,
					},
					["season"] = 1,
					["seasonEndsAt"] = 1764978128,
					["sessionDK"] = 0,
					["sessionHK"] = 1,
					["yesterdayDK"] = 0,
					["yesterdayHK"] = 3,
				},
				["quests"] = {
					{
						["complete"] = false,
						["level"] = 20,
						["obj"] = {
							{
								["done"] = false,
								["have"] = 1,
								["need"] = 4,
								["text"] = "Miners' League Crates",
							}, -- [1]
						},
						["questID"] = 307,
						["title"] = "Filthy Paws",
						["zone"] = "Loch Modan",
					}, -- [1]
				},
				["questsCompleted"] = {
					33, -- [1]
					9001, -- [2]
				},
				["questsCompletedAt"] = 1763250125,
				["rested"] = 500,
				["resting"] = false,
				["session"] = "1763250125-a6b8-4",
				["skills"] = {
					{
						["group"] = "Professions",
						["max"] = 150,
						["name"] = "Tailoring",
						["rank"] = 75,
						["skillID"] = 197,
					}, -- [1]
					{
						["group"] = "Secondary Skills",
						["max"] = 150,
						["name"] = "First Aid",
						["rank"] = 80,
						["skillID"] = 129,
					}, -- [2]
				},
				["spells"] = {
					[116] = {
						["name"] = "Frostbolt",
						["sub"] = "Rank 3",
						["tab"] = "Mage",
					},
					[133] = {
						["name"] = "Fireball",
						["sub"] = "Rank 4",
						["tab"] = "Mage",
					},
				},
				["stats"] = {
					["armor"] = 230,
					["armorParts"] = {
						["base"] = 210,
						["bonus"] = 20,
						["effective"] = 230,
						["real"] = 230,
					},
					["armorPen"] = 0,
					["attackPower"] = 34,
					["attackPowerParts"] = {
						["base"] = 30,
						["neg"] = -2,
						["pos"] = 6,
					},
					["block"] = 0,
					["blockValue"] = 0,
					["capturedAt"] = 1763250128,
					["defense"] = 115,
					["defenseParts"] = {
						["base"] = 115,
						["mod"] = 0,
					},
					["dodge"] = 3.2,
					["expertise"] = {
						["mh"] = 0,
						["oh"] = 0,
						["ranged"] = 0,
					},
					["haste"] = 0,
					["healing"] = 12,
					["health"] = 640,
					["healthNow"] = 512,
					["healthRegen"] = {
						["combat"] = 0,
						["out"] = 0.6,
					},
					["itemLevel"] = 17.9,
					["itemLevelAll"] = 18.4,
					["manaRegen"] = {
						["base"] = 12,
						["casting"] = 2,
						["per"] = "5s",
					},
					["melee"] = {
						["mhMax"] = 31,
						["mhMin"] = 20,
						["mhSpeed"] = 2.9,
						["neg"] = 0,
						["ohMax"] = 14,
						["ohMin"] = 9,
						["ohSpeed"] = 1.8,
						["pct"] = 1,
						["pos"] = 2,
					},
					["meleeCrit"] = 5.1,
					["meleeDamage"] = {
						20, -- [1]
						31, -- [2]
					},
					["meleeHaste"] = 0,
					["meleeHit"] = 0,
					["meleeSpeed"] = 2.9,
					["parry"] = 0,
					["power"] = 910,
					["powerNow"] = 700,
					["powerRegen"] = {
						["base"] = 2.4,
						["casting"] = 0.4,
					},
					["powerToken"] = "MANA",
					["powerType"] = 0,
					["primary"] = {
						["agi"] = {
							["base"] = 25,
							["buff"] = 0,
							["eff"] = 25,
							["neg"] = 0,
							["pos"] = 0,
						},
						["int"] = {
							["base"] = 70,
							["buff"] = 8,
							["eff"] = 78,
							["neg"] = 0,
							["pos"] = 8,
						},
						["spi"] = {
							["base"] = 60,
							["buff"] = 2,
							["eff"] = 62,
							["neg"] = 0,
							["pos"] = 2,
						},
						["sta"] = {
							["base"] = 38,
							["buff"] = 2,
							["eff"] = 40,
							["neg"] = 0,
							["pos"] = 2,
						},
						["str"] = {
							["base"] = 20,
							["buff"] = 2,
							["eff"] = 22,
							["neg"] = 0,
							["pos"] = 2,
						},
					},
					["ranged"] = {
						["max"] = 19,
						["min"] = 11,
						["neg"] = 0,
						["pct"] = 1,
						["pos"] = 0,
						["speed"] = 2.6,
					},
					["rangedAttackPower"] = 10,
					["rangedAttackPowerParts"] = {
						["base"] = 10,
						["neg"] = 0,
						["pos"] = 0,
					},
					["rangedCrit"] = 5.1,
					["rangedHaste"] = 0,
					["rangedHit"] = 1,
					["ratings"] = {
						["critSpell"] = {
							["bonus"] = 0.64,
							["rating"] = 14,
						},
						["hitMelee"] = {
							["bonus"] = 0.8,
							["rating"] = 12,
						},
					},
					["resist"] = {
						["frost"] = 10,
					},
					["resistParts"] = {
						["frost"] = {
							["base"] = 0,
							["bonus"] = 10,
							["total"] = 10,
						},
					},
					["speed"] = {
						["flight"] = 7,
						["run"] = 7,
						["swim"] = 4.72,
					},
					["spellCrit"] = 4.5,
					["spellHaste"] = 0,
					["spellHit"] = 3,
					["spellPen"] = 0,
					["spellPower"] = {
						["arcane"] = 12,
						["fire"] = 12,
						["frost"] = 28,
						["holy"] = 12,
						["nature"] = 12,
						["shadow"] = 12,
					},
					["spellPowerMax"] = 28,
				},
				["talentPointsUnspent"] = 1,
				["talents"] = {
					["system"] = "classic",
					["trees"] = {
						{
							["name"] = "Arcane",
							["points"] = 2,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 2,
									["name"] = "Arcane Subtlety",
									["rank"] = 2,
									["tier"] = 1,
								}, -- [1]
							},
						}, -- [1]
						{
							["name"] = "Fire",
							["points"] = 5,
							["talents"] = {
								{
									["col"] = 1,
									["max"] = 5,
									["name"] = "Improved Fireball",
									["rank"] = 5,
									["tier"] = 1,
								}, -- [1]
								{
									["col"] = 2,
									["max"] = 5,
									["name"] = "Impact",
									["rank"] = 0,
									["tier"] = 1,
								}, -- [2]
							},
						}, -- [2]
					},
					["unspent"] = 1,
				},
				["xp"] = 1200,
				["xpMax"] = 13000,
			},
			["statistics"] = {
				["count"] = 2,
				["scannedAt"] = 1763250140,
				["values"] = {
					[60001] = {
						["c"] = "Character",
						["n"] = "Total deaths",
						["v"] = 12,
					},
					[60003] = {
						["c"] = "Character",
						["n"] = "Creatures killed",
						["v"] = 347,
					},
				},
			},
			["titles"] = {
				["count"] = 1,
				["current"] = 1,
				["currentName"] = "Private %s",
				["known"] = {
					"Private %s", -- [1]
				},
				["scannedAt"] = 1763250128,
			},
		},
	},
	["goonberg"] = {
		["markets"] = {
			["US PvP - Alliance"] = {
				["by"] = "Player-9999-0000A1B2",
				["chunks"] = {
					"2589,12,10,300;50001,1001,901,1;50002,1002,902,2;50003,1003,903,3;50004,1004,904,4;50005,1005,905,5;70001,5000,4000,", -- [1]
				},
				["cut"] = 0.05,
				["exportedAt"] = 1763250055,
				["full"] = true,
				["key"] = "US PvP - Alliance",
				["label"] = "US PvP - Alliance",
				["n"] = 7,
				["packAt"] = 1763242855,
				["scanAt"] = 1763246435,
				["sig"] = "US PvP - Alliance:1763242855:1763246435",
				["total"] = 7,
			},
		},
		["v"] = 1,
	},
	["lastChar"] = "Player-9999-0000C3D4",
	["schema"] = 1,
	["sessionCounter"] = 4,
	["settings"] = {
		["goonbergexport"] = "on",
	},
}
