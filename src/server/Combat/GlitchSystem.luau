-- GlitchSystem (ModuleScript)
-- Plugs the glitch mutation mechanic into a fight through the engine's "CardPlayed" hook.
-- It changes only the played card instance's `mutation` field; CardResolver turns that into
-- the card's mutated data. Rolls use the engine's own glitch random stream, so a saved
-- run replays the same glitches.

local GlitchSystem = {}

-- Which of the card's listed forms can it become right now? (none if already glitched or patched)
function GlitchSystem.possibleForms(cardDef, instance, weights): { [string]: number }
	local forms = {}
	if instance.mutation or instance.patched or not cardDef.mutations then
		return forms
	end
	for form, weight in weights do
		if cardDef.mutations[form] then
			forms[form] = weight
		end
	end
	return forms
end

function GlitchSystem.attach(engine, glitchConfig)
	engine:on("CardPlayed", function(_, payload)
		local instance = payload.instance
		local cardDef = engine.defs.cards[instance.cardId]
		local forms = GlitchSystem.possibleForms(cardDef, instance, glitchConfig.Weights)
		if next(forms) == nil then
			return
		end
		if engine.glitchRng:nextNumber() >= glitchConfig.ChancePerPlay then
			return
		end
		local form = engine.glitchRng:weightedPick(forms)
		if not form then
			return
		end
		instance.mutation = form
		engine:pushEvent({ type = "Glitch", uid = instance.uid, cardId = instance.cardId, name = cardDef.name, mutation = form })
	end)
end

-- Save points: lock a run-deck entry in its current form.
function GlitchSystem.patch(entry)
	entry.patched = true
end

return GlitchSystem
