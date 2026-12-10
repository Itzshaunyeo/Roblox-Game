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
--   }

local Enemies = {
	pixel_pest = {
		name = "Pixel Pest",
		zone = "Platformer Ruins",
		hp = { 44, 48 },
		moves = {
			chomp = {
				name = "Chomp",
				intent = "Attack",
				effects = { { op = "Damage", amount = 7 } },
			},
			hunker = {
				name = "Hunker Down",
				intent = "Defend",
				effects = { { op = "Block", amount = 6 } },
			},
			power_up = {
				name = "1-UP Fever",
				intent = "Buff",
				effects = { { op = "ApplyStatus", status = "Overclock", amount = 2, to = "Self" } },
			},
			sticky_bite = {
				name = "Sticky Bite",
				intent = "AttackDebuff",
				effects = {
					{ op = "Damage", amount = 5 },
					{ op = "ApplyStatus", status = "Lagged", amount = 1 },
				},
			},
		},
		ai = {
			firstMove = "chomp",
			weights = { chomp = 40, hunker = 20, power_up = 15, sticky_bite = 25 },
			maxRepeat = 2,
		},
	},
}

for id, enemy in Enemies do
	enemy.id = id
end

return Enemies
