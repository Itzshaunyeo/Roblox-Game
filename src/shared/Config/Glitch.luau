-- Glitch (ModuleScript)
-- The core Glitch Dungeon mechanic. Each time you play a card, it may glitch into one of the
-- mutated forms listed under that card's `mutations` in Cards. The new form stays for the
-- rest of the run. A Patched card (done at save points) never glitches again.
--
-- Only forms the card actually lists can be rolled; the weights of the others are ignored.

local Glitch = {
	ChancePerPlay = 0.2, -- 20% chance each time a card that can still glitch is played

	Weights = {
		Overclocked = 45, -- good
		Scrambled = 35, -- weird
		Corrupted = 20, -- cursed
	},

	-- Tooltip text for each form.
	Descriptions = {
		Overclocked = "Overclocked: this card glitched into a stronger form for the rest of the run.",
		Scrambled = "Scrambled: this card glitched into a strange new form for the rest of the run.",
		Corrupted = "Corrupted: this card glitched into a cursed form for the rest of the run. Patch it at a save point.",
		Patched = "Patched: locked in its current form. It will not glitch again.",
	},
}

return Glitch
