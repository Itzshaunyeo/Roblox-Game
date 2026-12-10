-- RelicSystem (ModuleScript)
-- Wires the player's relics (cheat codes) into a fight through the engine's hooks.
-- Run-level relic rules (max HP, heal or gold after a win) are applied by RunState instead.

local RelicSystem = {}

function RelicSystem.attach(engine, relicIds: { string }, relicDefs)
	for _, relicId in relicIds do
		local relic = relicDefs[relicId]
		for _, rule in (relic and relic.combat) or {} do
			engine:on(rule.on, function(_, payload)
				if rule.turn and payload.turn ~= rule.turn then
					return
				end
				engine:pushEvent({ type = "Relic", relicId = relicId, name = relic.name })
				if rule.to == "AllEnemies" then
					for _, enemy in engine:aliveEnemies() do
						engine.defs.effects.resolve(engine, rule.effects, { source = engine.player, target = enemy })
					end
				else
					engine.defs.effects.resolve(engine, rule.effects, { source = engine.player, target = engine.player })
				end
			end)
		end
	end
end

return RelicSystem
