-- Effects (ModuleScript)
-- The ONE place where effect ops do something. Cards, enemy moves, and later relics and
-- glitch mutations all describe what they do as a list of ops; this module runs that list.
--
-- To add a new kind of effect (for example "Heal"), add one function to Effects.ops.
-- Every card that lists { op = "Heal", amount = 5 } then works with no other code.
--
-- ctx = {
--   source = the fighter doing it (player or enemy)
--   target = the fighter it is aimed at (the card's chosen enemy, or the player for enemy moves)
-- }

local Effects = {}

Effects.ops = {
	Damage = function(engine, effect, ctx)
		local hits = effect.hits or 1
		for _ = 1, hits do
			if engine:isOver() or not ctx.target or ctx.target.hp <= 0 then
				return
			end
			engine:dealDamage(ctx.source, ctx.target, effect.amount)
		end
	end,

	Block = function(engine, effect, ctx)
		engine:gainBlock(ctx.source, effect.amount)
	end,

	ApplyStatus = function(engine, effect, ctx)
		local who = if effect.to == "Self" then ctx.source else ctx.target
		if who and who.hp > 0 then
			engine:applyStatus(who, effect.status, effect.amount)
		end
	end,

	Draw = function(engine, effect, ctx)
		if ctx.source.isPlayer then
			engine:drawCards(effect.amount)
		end
	end,

	GainRam = function(engine, effect, ctx)
		if ctx.source.isPlayer then
			engine.player.ram += effect.amount
		end
	end,

	Heal = function(engine, effect, ctx)
		engine:heal(ctx.source, effect.amount)
	end,

	-- Enemy-only: permanently delete a random card in the player's draw pile from the run.
	DeleteCard = function(engine, effect, ctx)
		for _ = 1, effect.amount or 1 do
			engine:deleteRandomCard()
		end
	end,

	LoseHp = function(engine, effect, ctx)
		engine:loseHp(ctx.source, effect.amount)
	end,
}

-- Run a list of effects in order. Stops early if the fight ends.
function Effects.resolve(engine, effects, ctx)
	for _, effect in effects do
		if engine:isOver() then
			return
		end
		engine.effectsThisAction += 1
		if engine.effectsThisAction > engine.rules.MaxEffectsPerAction then
			warn("[Combat] effect cap reached; stopping to avoid a loop", effect.op)
			return
		end
		local handler = Effects.ops[effect.op]
		if handler then
			handler(engine, effect, ctx)
		else
			warn("[Combat] unknown effect op:", effect.op)
		end
	end
end

return Effects
