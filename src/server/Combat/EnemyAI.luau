-- EnemyAI (ModuleScript)
-- Picks each enemy's next move (its intent). Weighted random with two simple rules, which is
-- the right size of AI for a turn-based card game (game-ai skill: pick the simplest model
-- that gives readable behaviour):
--   1. Turn 1 uses ai.firstMove if the enemy has one.
--   2. A move is never used more than ai.maxRepeat turns in a row.
-- Bosses with phases can later swap in their own picker by adding ai.pattern or ai.script.

local EnemyAI = {}

function EnemyAI.chooseMove(enemyDef, history: { string }, rng): string
	local ai = enemyDef.ai
	if #history == 0 and ai.firstMove then
		return ai.firstMove
	end

	local weights = table.clone(ai.weights)
	local maxRepeat = ai.maxRepeat or 2
	local last = history[#history]
	if last and #history >= maxRepeat then
		local allSame = true
		for i = #history - maxRepeat + 1, #history do
			if history[i] ~= last then
				allSame = false
				break
			end
		end
		if allSame then
			weights[last] = 0
		end
	end

	return rng:weightedPick(weights) or last or next(enemyDef.moves)
end

return EnemyAI
