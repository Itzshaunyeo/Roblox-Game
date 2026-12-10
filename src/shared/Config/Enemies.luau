-- Enemies (ModuleScript)
-- Each enemy is data: HP, a list of moves, and simple AI rules for picking the next move.
-- The move it picks is its INTENT, shown to the player one turn ahead.
--
--   name, zone        display name and the broken level it lives in
--   hp = { min, max } starting HP is rolled in this range
--   moves             [moveId] = {
--                        name   shown when it acts
--                        intent "Attack" | "Defend" | "Buff" | "Debuff" | "AttackDebuff"
--                        effects same effect ops as cards. Damage hits the player,
--                                ApplyStatus goes on the player unless to = "Self".
--                     }
--   ai = {
--     firstMove    move used on turn 1 (optional)
--     weights      [moveId] = chance weight for every other turn
--     maxRepeat    never use the same move more than this many turns in a row
--     pattern      OR a fixed list of moves used in order, looping (bosses: readable, learnable)
--   }
--   kind              "Normal" | "Elite" | "Boss"
--
-- Enemy-only op: { op = "DeleteCard", amount = 1 } removes a random card in your draw pile from
-- your deck for the rest of the run (The Antivirus).

local Enemies = {
	-- NORMAL ENEMIES ------------------------------------------------------------------------
	pixel_pest = {
		name = "Pixel Pest",
		zone = "Platformer Ruins",
		kind = "Normal",
		hp = { 44, 48 },
		moves = {
			chomp = { name = "Chomp", intent = "Attack", effects = { { op = "Damage", amount = 7 } } },
			hunker = { name = "Hunker Down", intent = "Defend", effects = { { op = "Block", amount = 6 } } },
			power_up = {
				name = "1-UP Fever",
				intent = "Buff",
				effects = { { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
			},
			sticky_bite = {
				name = "Sticky Bite",
				intent = "AttackDebuff",
				effects = { { op = "Damage", amount = 5 }, { op = "ApplyStatus", status = "Lagged", amount = 1 } },
			},
		},
		ai = { firstMove = "chomp", weights = { chomp = 40, hunker = 20, power_up = 15, sticky_bite = 25 }, maxRepeat = 2 },
	},
	spike_shell = {
		name = "Spike Shell",
		zone = "Platformer Ruins",
		kind = "Normal",
		hp = { 50, 54 },
		moves = {
			roll = { name = "Shell Roll", intent = "Attack", effects = { { op = "Damage", amount = 9 } } },
			bounce = { name = "Bounce Bounce", intent = "Attack", effects = { { op = "Damage", amount = 4, hits = 2 } } },
			spikes = {
				name = "Spikes Up",
				intent = "Defend",
				effects = { { op = "Block", amount = 10 }, { op = "ApplyStatus", status = "Overclock", amount = 1, to = "Self" } },
			},
		},
		ai = { firstMove = "spikes", weights = { roll = 40, bounce = 35, spikes = 25 }, maxRepeat = 2 },
	},
	ghost_kart = {
		name = "Ghost Kart",
		zone = "Broken Racer",
		kind = "Normal",
		hp = { 38, 42 },
		moves = {
			ram = { name = "Ram", intent = "Attack", effects = { { op = "Damage", amount = 11 } } },
			drift = {
				name = "Drift",
				intent = "Defend",
				effects = { { op = "Block", amount = 6 }, { op = "ApplyStatus", status = "Overclock", amount = 1, to = "Self" } },
			},
			oil_slick = {
				name = "Oil Slick",
				intent = "AttackDebuff",
				effects = { { op = "Damage", amount = 4 }, { op = "ApplyStatus", status = "Lagged", amount = 2 } },
			},
		},
		ai = { firstMove = "oil_slick", weights = { ram = 45, drift = 25, oil_slick = 30 }, maxRepeat = 2 },
	},
	glitch_slime = {
		name = "Glitch Slime",
		zone = "Lost RPG",
		kind = "Normal",
		hp = { 58, 62 },
		moves = {
			gloop = { name = "Gloop", intent = "Attack", effects = { { op = "Damage", amount = 10 } } },
			absorb = {
				name = "Absorb",
				intent = "Attack",
				effects = { { op = "Damage", amount = 6 }, { op = "Heal", amount = 4 } },
			},
			spit = {
				name = "Corrupt Spit",
				intent = "Debuff",
				effects = { { op = "ApplyStatus", status = "Virus", amount = 3 } },
			},
		},
		ai = { firstMove = "spit", weights = { gloop = 40, absorb = 35, spit = 25 }, maxRepeat = 2 },
	},
	unscripted_npc = {
		name = "Unscripted NPC",
		zone = "Lost RPG",
		kind = "Normal",
		hp = { 46, 50 },
		moves = {
			repeat_line = { name = "Repeat Dialogue", intent = "Attack", effects = { { op = "Damage", amount = 5, hits = 2 } } },
			quest_fail = {
				name = "Quest Failed",
				intent = "Debuff",
				effects = { { op = "ApplyStatus", status = "Exposed", amount = 2 } },
			},
			shove = { name = "Shove", intent = "Attack", effects = { { op = "Damage", amount = 12 } } },
		},
		ai = { firstMove = "quest_fail", weights = { repeat_line = 40, quest_fail = 20, shove = 40 }, maxRepeat = 2 },
	},

	-- ELITES ----------------------------------------------------------------------------------
	the_antivirus = {
		name = "The Antivirus",
		zone = "Everywhere",
		kind = "Elite",
		hp = { 82, 86 },
		moves = {
			scan = {
				name = "Full Scan",
				intent = "AttackDebuff",
				effects = { { op = "Damage", amount = 11 }, { op = "ApplyStatus", status = "Exposed", amount = 1 } },
			},
			delete = {
				name = "Delete Threat",
				intent = "Delete",
				effects = { { op = "Damage", amount = 9 }, { op = "DeleteCard", amount = 1 } },
			},
			quarantine = {
				name = "Quarantine",
				intent = "Defend",
				effects = { { op = "Block", amount = 14 }, { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
			},
		},
		ai = { pattern = { "scan", "delete", "quarantine", "scan", "scan", "delete" } },
	},
	speedrunner = {
		name = "Speedrunner",
		zone = "Broken Racer",
		kind = "Elite",
		hp = { 72, 76 },
		moves = {
			frame_skip = { name = "Frame Skip", intent = "Attack", effects = { { op = "Damage", amount = 3, hits = 4 } } },
			any_percent = {
				name = "Any% Route",
				intent = "Buff",
				effects = { { op = "ApplyStatus", status = "Overclock", amount = 3, to = "Self" } },
			},
			clip = { name = "Clip Through", intent = "Attack", effects = { { op = "Damage", amount = 15 } } },
		},
		ai = { firstMove = "any_percent", weights = { frame_skip = 45, any_percent = 15, clip = 40 }, maxRepeat = 2 },
	},

	-- BOSS ------------------------------------------------------------------------------------
	the_crash = {
		name = "The Crash",
		zone = "Kernel",
		kind = "Boss",
		hp = { 120, 120 },
		moves = {
			memory_leak = {
				name = "Memory Leak",
				intent = "Debuff",
				effects = {
					{ op = "ApplyStatus", status = "Virus", amount = 4 },
					{ op = "ApplyStatus", status = "Lagged", amount = 2 },
				},
			},
			blue_screen = { name = "Blue Screen", intent = "Attack", effects = { { op = "Damage", amount = 16 } } },
			reboot = {
				name = "Reboot",
				intent = "Defend",
				effects = { { op = "Block", amount = 15 }, { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
			},
			fatal_error = { name = "Fatal Error", intent = "Attack", effects = { { op = "Damage", amount = 5, hits = 3 } } },
		},
		ai = { pattern = { "memory_leak", "blue_screen", "reboot", "fatal_error", "blue_screen" } },
	},
}

for id, enemy in Enemies do
	enemy.id = id
end

return Enemies
