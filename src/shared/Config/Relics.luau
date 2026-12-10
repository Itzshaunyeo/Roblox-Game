-- Relics (ModuleScript)
-- Relics are CHEAT CODES: passive items that bend the rules for the rest of the run.
-- Like cards, they are data. Two kinds of rule:
--
--   combat = { { on = <hook>, turn = <number?>, to = "Self" | "AllEnemies", effects = { ops } } }
--       hooks: "CombatStart" (before turn 1) | "PlayerTurnStart" (after you draw; add turn = 1
--       for "first turn only") . Effects use the same ops as cards.
--   run = { onPickup = { maxHp = 10, heal = 10, gold = 50 }, afterWin = { heal = 6, gold = 15 } }
--       changes to the run itself (HP, max HP, gold).
--
--   rarity  "Common" | "Uncommon" | "Rare" (shop price and drop odds)

local Relics = {
	shield_cfg = {
		name = "shield.cfg",
		rarity = "Common",
		description = "Start each fight with 5 Block.",
		combat = { { on = "CombatStart", to = "Self", effects = { { op = "Block", amount = 5 } } } },
	},
	turbo_button = {
		name = "Turbo Button",
		rarity = "Uncommon",
		description = "Gain 1 extra RAM on your first turn of each fight.",
		combat = { { on = "PlayerTurnStart", turn = 1, to = "Self", effects = { { op = "GainRam", amount = 1 } } } },
	},
	debug_console = {
		name = "Debug Console",
		rarity = "Common",
		description = "Draw 2 extra cards on your first turn of each fight.",
		combat = { { on = "PlayerTurnStart", turn = 1, to = "Self", effects = { { op = "Draw", amount = 2 } } } },
	},
	health_pack_code = {
		name = "Health Pack Code",
		rarity = "Common",
		description = "Heal 6 HP after every fight you win.",
		run = { afterWin = { heal = 6 } },
	},
	money_glitch = {
		name = "Money Glitch",
		rarity = "Common",
		description = "Get 15 extra gold after every fight you win.",
		run = { afterWin = { gold = 15 } },
	},
	wallhack = {
		name = "Wallhack",
		rarity = "Uncommon",
		description = "Enemies start each fight with 1 Exposed.",
		combat = { { on = "CombatStart", to = "AllEnemies", effects = { { op = "ApplyStatus", status = "Exposed", amount = 1 } } } },
	},
	infinite_ammo = {
		name = "Infinite Ammo",
		rarity = "Rare",
		description = "Start each fight with 1 Overclock.",
		combat = { { on = "CombatStart", to = "Self", effects = { { op = "ApplyStatus", status = "Overclock", amount = 1, to = "Self" } } } },
	},
	max_hp_cheat = {
		name = "+10 Max HP Cheat",
		rarity = "Uncommon",
		description = "Raise your max HP by 10 (and heal 10) when you pick this up.",
		run = { onPickup = { maxHp = 10, heal = 10 } },
	},
}

for id, relic in Relics do
	relic.id = id
end

return Relics
