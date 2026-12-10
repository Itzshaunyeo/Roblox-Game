-- Cards (ModuleScript)
-- Every card in Glitch Dungeon is DATA. To add a card, copy an entry below and change it.
-- No new code is needed as long as it only uses the effect ops listed here.
--
-- Fields:
--   name         text shown on the card
--   type         "Attack" | "Skill" | "Power"
--   rarity       "Starter" | "Common" | "Uncommon" | "Rare"
--   cost         RAM it costs to play (0 or more)
--   target       "Enemy" (you pick an enemy) | "Self" | "None"
--   exhaust      true = removed for the rest of the fight after playing (Powers always are)
--   effects      list of effect ops, resolved top to bottom (see below)
--   description  optional; if left out, the text is written from the effects automatically
--   upgrade      the improved version (for rest-site upgrades later). Same fields, only
--                the ones that change.
--   locked       true = not in the reward pool until unlocked by winning a run (meta-progression)
--   mutations    the glitch forms this card can turn into (glitch system, built later).
--                Each one only lists the fields that change, like upgrade does.
--                The combat engine already knows how to read a mutated card.
--
-- Effect ops (handled in ServerScriptService.Server.Combat.Effects):
--   { op = "Damage", amount = 6 }                 hit the card's target (add hits = 2 to repeat)
--   { op = "Block", amount = 5 }                  gain Block (goes away at the start of your turn)
--   { op = "ApplyStatus", status = "Exposed", amount = 2 }          to the card's target
--   { op = "ApplyStatus", status = "Overclock", amount = 1, to = "Self" }
--   { op = "Draw", amount = 1 }
--   { op = "GainRam", amount = 1 }
--   { op = "LoseHp", amount = 3 }                 the player pays HP (for cursed cards)
--   { op = "Heal", amount = 4 }

local Cards = {
	-- STARTER DECK -------------------------------------------------------------------------
	bit_strike = {
		name = "Bit Strike",
		type = "Attack",
		rarity = "Starter",
		cost = 1,
		target = "Enemy",
		effects = { { op = "Damage", amount = 6 } },
		upgrade = { effects = { { op = "Damage", amount = 9 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 9 } } },
			Scrambled = { effects = { { op = "Damage", amount = 3, hits = 3 } } },
			Corrupted = { effects = { { op = "Damage", amount = 6 }, { op = "LoseHp", amount = 1 } } },
		},
	},
	firewall = {
		name = "Firewall",
		type = "Skill",
		rarity = "Starter",
		cost = 1,
		target = "Self",
		effects = { { op = "Block", amount = 5 } },
		upgrade = { effects = { { op = "Block", amount = 8 } } },
		mutations = {
			Overclocked = { effects = { { op = "Block", amount = 8 } } },
			Scrambled = { cost = 0, effects = { { op = "Block", amount = 3 } } },
			Corrupted = { cost = 2, effects = { { op = "Block", amount = 5 } } },
		},
	},
	packet_burst = {
		name = "Packet Burst",
		type = "Attack",
		rarity = "Starter",
		cost = 2,
		target = "Enemy",
		effects = {
			{ op = "Damage", amount = 8 },
			{ op = "ApplyStatus", status = "Exposed", amount = 2 },
		},
		upgrade = {
			effects = {
				{ op = "Damage", amount = 10 },
				{ op = "ApplyStatus", status = "Exposed", amount = 3 },
			},
		},
		mutations = {
			Overclocked = { cost = 1 },
			Scrambled = {
				effects = {
					{ op = "Damage", amount = 8 },
					{ op = "ApplyStatus", status = "Lagged", amount = 2 },
				},
			},
			Corrupted = {
				effects = {
					{ op = "Damage", amount = 8 },
					{ op = "ApplyStatus", status = "Exposed", amount = 2, to = "Self" },
				},
			},
		},
	},

	-- EXTRA CARDS (rewards later; handy for testing the effect system now) ----------------
	ping = {
		name = "Ping",
		type = "Attack",
		rarity = "Common",
		cost = 0,
		target = "Enemy",
		effects = { { op = "Damage", amount = 3 }, { op = "Draw", amount = 1 } },
		upgrade = { effects = { { op = "Damage", amount = 5 }, { op = "Draw", amount = 1 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 3 }, { op = "Draw", amount = 2 } } },
			Scrambled = { effects = { { op = "Damage", amount = 1, hits = 3 }, { op = "Draw", amount = 1 } } },
			Corrupted = { effects = { { op = "Damage", amount = 3 } } },
		},
	},
	malware_drip = {
		name = "Malware Drip",
		type = "Skill",
		rarity = "Common",
		cost = 1,
		target = "Enemy",
		effects = { { op = "ApplyStatus", status = "Virus", amount = 5 } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Virus", amount = 7 } } },
		mutations = {
			Overclocked = { effects = { { op = "ApplyStatus", status = "Virus", amount = 7 } } },
			Scrambled = { cost = 0, effects = { { op = "ApplyStatus", status = "Virus", amount = 3 } } },
			Corrupted = { effects = { { op = "ApplyStatus", status = "Virus", amount = 5 }, { op = "LoseHp", amount = 2 } } },
		},
	},
	cache_dump = {
		name = "Cache Dump",
		type = "Skill",
		rarity = "Common",
		cost = 1,
		target = "None",
		exhaust = true,
		effects = { { op = "Draw", amount = 2 }, { op = "GainRam", amount = 1 } },
		upgrade = { cost = 0 },
		mutations = {
			Overclocked = { effects = { { op = "Draw", amount = 3 }, { op = "GainRam", amount = 1 } } },
			Scrambled = { exhaust = false, effects = { { op = "Draw", amount = 1 }, { op = "GainRam", amount = 1 } } },
			Corrupted = { effects = { { op = "Draw", amount = 2 } } },
		},
	},
	lag_spike = {
		name = "Lag Spike",
		type = "Skill",
		rarity = "Common",
		cost = 1,
		target = "Enemy",
		effects = {
			{ op = "Block", amount = 4 },
			{ op = "ApplyStatus", status = "Lagged", amount = 2 },
		},
		upgrade = {
			effects = {
				{ op = "Block", amount = 6 },
				{ op = "ApplyStatus", status = "Lagged", amount = 2 },
			},
		},
		mutations = {
			Overclocked = { effects = { { op = "Block", amount = 6 }, { op = "ApplyStatus", status = "Lagged", amount = 2 } } },
			Scrambled = { effects = { { op = "Block", amount = 4 }, { op = "ApplyStatus", status = "Exposed", amount = 2 } } },
			Corrupted = { effects = { { op = "ApplyStatus", status = "Lagged", amount = 2 } } },
		},
	},
	overclock_core = {
		name = "Overclock Core",
		type = "Power",
		rarity = "Uncommon",
		cost = 1,
		target = "Self",
		effects = { { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Overclock", amount = 3, to = "Self" } } },
		mutations = {
			Overclocked = { effects = { { op = "ApplyStatus", status = "Overclock", amount = 3, to = "Self" } } },
			Scrambled = { cost = 0, effects = { { op = "ApplyStatus", status = "Overclock", amount = 1, to = "Self" } } },
			Corrupted = {
				effects = {
					{ op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" },
					{ op = "ApplyStatus", status = "Lagged", amount = 1, to = "Self" },
				},
			},
		},
	},

	-- ATTACKS ---------------------------------------------------------------------------------
	double_tap = {
		name = "Double Tap",
		type = "Attack",
		rarity = "Common",
		cost = 1,
		target = "Enemy",
		effects = { { op = "Damage", amount = 4, hits = 2 } },
		upgrade = { effects = { { op = "Damage", amount = 6, hits = 2 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 4, hits = 3 } } },
			Scrambled = { effects = { { op = "Damage", amount = 2, hits = 4 } } },
			Corrupted = { effects = { { op = "Damage", amount = 4, hits = 2 }, { op = "LoseHp", amount = 2 } } },
		},
	},
	syntax_error = {
		name = "Syntax Error",
		type = "Attack",
		rarity = "Common",
		cost = 1,
		target = "Enemy",
		effects = { { op = "Damage", amount = 6 }, { op = "ApplyStatus", status = "Lagged", amount = 1 } },
		upgrade = { effects = { { op = "Damage", amount = 8 }, { op = "ApplyStatus", status = "Lagged", amount = 2 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 8 }, { op = "ApplyStatus", status = "Lagged", amount = 2 } } },
			Scrambled = { effects = { { op = "Damage", amount = 6 }, { op = "ApplyStatus", status = "Exposed", amount = 1 } } },
			Corrupted = { effects = { { op = "Damage", amount = 6 }, { op = "ApplyStatus", status = "Lagged", amount = 1, to = "Self" } } },
		},
	},
	buffer_overflow = {
		name = "Buffer Overflow",
		type = "Attack",
		rarity = "Common",
		cost = 2,
		target = "Enemy",
		effects = { { op = "Damage", amount = 14 } },
		upgrade = { effects = { { op = "Damage", amount = 18 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 18 } } },
			Scrambled = { cost = 1, effects = { { op = "Damage", amount = 9 } } },
			Corrupted = { effects = { { op = "Damage", amount = 14 }, { op = "LoseHp", amount = 3 } } },
		},
	},
	null_pointer = {
		name = "Null Pointer",
		type = "Attack",
		rarity = "Uncommon",
		cost = 1,
		target = "Enemy",
		exhaust = true,
		effects = { { op = "Damage", amount = 13 } },
		upgrade = { effects = { { op = "Damage", amount = 17 } } },
		mutations = {
			Overclocked = { exhaust = false },
			Scrambled = { cost = 0, effects = { { op = "Damage", amount = 8 } } },
			Corrupted = { effects = { { op = "Damage", amount = 13 }, { op = "LoseHp", amount = 4 } } },
		},
	},
	ddos = {
		name = "DDoS",
		type = "Attack",
		rarity = "Rare",
		cost = 2,
		target = "Enemy",
		locked = true,
		effects = { { op = "Damage", amount = 3, hits = 5 } },
		upgrade = { effects = { { op = "Damage", amount = 4, hits = 5 } } },
		mutations = {
			Overclocked = { effects = { { op = "Damage", amount = 3, hits = 7 } } },
			Scrambled = { effects = { { op = "Damage", amount = 7, hits = 2 } } },
			Corrupted = { cost = 3 },
		},
	},
	kernel_panic = {
		name = "Kernel Panic",
		type = "Attack",
		rarity = "Rare",
		cost = 3,
		target = "Enemy",
		locked = true,
		effects = { { op = "Damage", amount = 24 }, { op = "ApplyStatus", status = "Exposed", amount = 2 } },
		upgrade = { effects = { { op = "Damage", amount = 30 }, { op = "ApplyStatus", status = "Exposed", amount = 2 } } },
		mutations = {
			Overclocked = { cost = 2 },
			Scrambled = { effects = { { op = "Damage", amount = 12, hits = 2 } } },
			Corrupted = { effects = { { op = "Damage", amount = 24 }, { op = "LoseHp", amount = 6 } } },
		},
	},

	-- SKILLS ----------------------------------------------------------------------------------
	defrag = {
		name = "Defrag",
		type = "Skill",
		rarity = "Common",
		cost = 2,
		target = "Self",
		effects = { { op = "Block", amount = 12 } },
		upgrade = { effects = { { op = "Block", amount = 16 } } },
		mutations = {
			Overclocked = { effects = { { op = "Block", amount = 16 } } },
			Scrambled = { cost = 1, effects = { { op = "Block", amount = 7 } } },
			Corrupted = { effects = { { op = "Block", amount = 12 }, { op = "LoseHp", amount = 2 } } },
		},
	},
	undo = {
		name = "Undo",
		type = "Skill",
		rarity = "Common",
		cost = 1,
		target = "Self",
		effects = { { op = "Block", amount = 6 }, { op = "Draw", amount = 1 } },
		upgrade = { effects = { { op = "Block", amount = 9 }, { op = "Draw", amount = 1 } } },
		mutations = {
			Overclocked = { effects = { { op = "Block", amount = 6 }, { op = "Draw", amount = 2 } } },
			Scrambled = { effects = { { op = "Block", amount = 3 }, { op = "GainRam", amount = 1 } } },
			Corrupted = { effects = { { op = "Block", amount = 6 } } },
		},
	},
	quarantine = {
		name = "Quarantine",
		type = "Skill",
		rarity = "Uncommon",
		cost = 1,
		target = "Enemy",
		exhaust = true,
		effects = {
			{ op = "ApplyStatus", status = "Lagged", amount = 2 },
			{ op = "ApplyStatus", status = "Exposed", amount = 2 },
		},
		upgrade = { cost = 0 },
		mutations = {
			Overclocked = { exhaust = false },
			Scrambled = { effects = { { op = "ApplyStatus", status = "Virus", amount = 6 } } },
			Corrupted = {
				effects = {
					{ op = "ApplyStatus", status = "Lagged", amount = 2 },
					{ op = "ApplyStatus", status = "Exposed", amount = 1, to = "Self" },
				},
			},
		},
	},
	trojan_horse = {
		name = "Trojan Horse",
		type = "Skill",
		rarity = "Uncommon",
		cost = 2,
		target = "Enemy",
		effects = { { op = "ApplyStatus", status = "Virus", amount = 10 } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Virus", amount = 14 } } },
		mutations = {
			Overclocked = { cost = 1 },
			Scrambled = { effects = { { op = "ApplyStatus", status = "Virus", amount = 5 }, { op = "Draw", amount = 2 } } },
			Corrupted = { effects = { { op = "ApplyStatus", status = "Virus", amount = 10 }, { op = "ApplyStatus", status = "Virus", amount = 2, to = "Self" } } },
		},
	},
	overvolt = {
		name = "Overvolt",
		type = "Skill",
		rarity = "Rare",
		cost = 0,
		target = "None",
		exhaust = true,
		locked = true,
		effects = { { op = "GainRam", amount = 2 }, { op = "LoseHp", amount = 3 } },
		upgrade = { effects = { { op = "GainRam", amount = 3 }, { op = "LoseHp", amount = 3 } } },
		mutations = {
			Overclocked = { effects = { { op = "GainRam", amount = 2 } } },
			Scrambled = { effects = { { op = "GainRam", amount = 1 }, { op = "Draw", amount = 2 } } },
			Corrupted = { effects = { { op = "GainRam", amount = 2 }, { op = "LoseHp", amount = 7 } } },
		},
	},

	-- POWERS (always Exhaust; they add a status that works every turn) ----------------------
	auto_firewall = {
		name = "Auto Firewall",
		type = "Power",
		rarity = "Uncommon",
		cost = 2,
		target = "Self",
		effects = { { op = "ApplyStatus", status = "AutoFirewall", amount = 4, to = "Self" } },
		upgrade = { effects = { { op = "ApplyStatus", status = "AutoFirewall", amount = 6, to = "Self" } } },
		mutations = {
			Overclocked = { cost = 1 },
			Scrambled = { effects = { { op = "ApplyStatus", status = "Regen", amount = 2, to = "Self" } } },
			Corrupted = { cost = 3 },
		},
	},
	hyperthreading = {
		name = "Hyperthreading",
		type = "Power",
		rarity = "Rare",
		cost = 3,
		target = "Self",
		locked = true,
		effects = { { op = "ApplyStatus", status = "Hyperthread", amount = 1, to = "Self" } },
		upgrade = { cost = 2 },
		mutations = {
			Overclocked = { cost = 2 },
			Scrambled = { effects = { { op = "ApplyStatus", status = "Hyperthread", amount = 2, to = "Self" }, { op = "ApplyStatus", status = "Lagged", amount = 3, to = "Self" } } },
			Corrupted = { effects = { { op = "ApplyStatus", status = "Hyperthread", amount = 1, to = "Self" }, { op = "LoseHp", amount = 8 } } },
		},
	},
	self_repair = {
		name = "Self-Repair",
		type = "Power",
		rarity = "Uncommon",
		cost = 1,
		target = "Self",
		effects = { { op = "ApplyStatus", status = "Regen", amount = 2, to = "Self" } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Regen", amount = 3, to = "Self" } } },
		mutations = {
			Overclocked = { effects = { { op = "ApplyStatus", status = "Regen", amount = 3, to = "Self" } } },
			Scrambled = { effects = { { op = "ApplyStatus", status = "AutoFirewall", amount = 3, to = "Self" } } },
			Corrupted = { cost = 2 },
		},
	},
}

-- Fill in the id on every card so code can always ask card.id.
for id, card in Cards do
	card.id = id
end

return Cards
