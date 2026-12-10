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
		mutations = {},
	},
	malware_drip = {
		name = "Malware Drip",
		type = "Skill",
		rarity = "Common",
		cost = 1,
		target = "Enemy",
		effects = { { op = "ApplyStatus", status = "Virus", amount = 5 } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Virus", amount = 7 } } },
		mutations = {},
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
		mutations = {},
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
		mutations = {},
	},
	overclock_core = {
		name = "Overclock Core",
		type = "Power",
		rarity = "Uncommon",
		cost = 1,
		target = "Self",
		effects = { { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
		upgrade = { effects = { { op = "ApplyStatus", status = "Overclock", amount = 3, to = "Self" } } },
		mutations = {},
	},
}

-- Fill in the id on every card so code can always ask card.id.
for id, card in Cards do
	card.id = id
end

return Cards
