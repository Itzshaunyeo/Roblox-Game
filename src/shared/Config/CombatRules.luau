-- CombatRules (ModuleScript)
-- The fixed numbers of a fight. Change them here, not in code.

local CombatRules = {
	MaxRam = 3, -- RAM (energy) you get back at the start of each turn
	DrawPerTurn = 5, -- cards drawn at the start of each turn
	HandLimit = 10, -- a card drawn past this goes straight to the discard pile

	PlayerName = "Byte",
	PlayerMaxHp = 70,

	-- Byte's starter deck: card ids from Cards, repeated as many times as you want copies.
	StarterDeck = {
		"bit_strike", "bit_strike", "bit_strike", "bit_strike", "bit_strike",
		"firewall", "firewall", "firewall", "firewall",
		"packet_burst",
	},

	-- The test fight started from the "Start fight" button (until the map exists).
	TestEncounter = { "pixel_pest" },

	MaxEffectsPerAction = 100, -- safety cap so a future trigger loop can never freeze the server
}

return CombatRules
