-- Statuses (ModuleScript)
-- Buffs and debuffs, as data. The combat engine reads these fields; it has no code that
-- names a specific status. To add one, add an entry using the fields below.
--
--   name          shown in the UI and tooltips
--   kind          "Buff" | "Debuff"
--   description   tooltip text; {amount} is replaced with the current stacks
--   decay         when stacks go down by 1:
--                   "TurnEnd"  at the end of the owner's turn (a duration, like "2 turns")
--                   "AfterTick" right after its start-of-turn tick
--                   "Never"    stays all fight
--   outgoingFlat  true  = adds its stacks to every hit the owner deals
--   outgoingMult  number = multiplies damage the owner deals (0.75 = 25% less)
--   incomingMult  number = multiplies damage the owner takes (1.5 = 50% more)
--   tickDamage    true  = owner loses HP equal to stacks at the start of its turn (ignores Block)
--
-- Block is not a status: it is a number on each fighter and clears at the start of its turn.

local Statuses = {
	Overclock = {
		name = "Overclock",
		kind = "Buff",
		description = "Deals {amount} more damage with every hit.",
		decay = "Never",
		outgoingFlat = true,
	},
	Lagged = {
		name = "Lagged",
		kind = "Debuff",
		description = "Deals 25% less damage. {amount} turn(s) left.",
		decay = "TurnEnd",
		outgoingMult = 0.75,
	},
	Exposed = {
		name = "Exposed",
		kind = "Debuff",
		description = "Takes 50% more damage. {amount} turn(s) left.",
		decay = "TurnEnd",
		incomingMult = 1.5,
	},
	Virus = {
		name = "Virus",
		kind = "Debuff",
		description = "Loses {amount} HP at the start of its turn, then Virus goes down by 1.",
		decay = "AfterTick",
		tickDamage = true,
	},
}

for id, status in Statuses do
	status.id = id
end

return Statuses
