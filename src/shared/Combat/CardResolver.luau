-- CardResolver (ModuleScript)
-- Turns a card id (+ upgraded flag + glitch mutation) into the final card data, and writes
-- the card's rules text from its effects. Used by the server (to play cards) and can be used
-- by the client (for collection screens later). Pure Luau: requires nothing.

local CardResolver = {}

-- Copy base, then let every field in override replace it (effects lists are replaced whole).
local function overlay(base: { [string]: any }, override: { [string]: any }?): { [string]: any }
	local result = table.clone(base)
	if override then
		for key, value in override do
			result[key] = value
		end
	end
	return result
end

-- cards: the Cards config. upgraded: boolean. mutation: "Overclocked" | "Scrambled" | "Corrupted" | nil
-- Order: base -> upgrade -> mutation. A mutation is the card's glitched form, so it wins.
function CardResolver.resolve(cards, cardId: string, upgraded: boolean?, mutation: string?)
	local base = cards[cardId]
	if not base then
		return nil
	end
	local card = table.clone(base) -- never change the config table itself
	if upgraded and base.upgrade then
		card = overlay(card, base.upgrade)
	end
	if mutation and base.mutations and base.mutations[mutation] then
		card = overlay(card, base.mutations[mutation])
	end
	card.upgraded = upgraded == true
	card.mutation = mutation
	card.upgrade = nil
	card.mutations = nil
	return card
end

local function describeEffect(effect, statuses, damageFor): string
	local op = effect.op
	if op == "Damage" then
		-- damageFor (optional) turns the printed number into the real one after Overclock,
		-- Lagged, Exposed and so on, so the card always tells the truth in a fight.
		local amount = if damageFor then damageFor(effect.amount) else effect.amount
		if effect.hits and effect.hits > 1 then
			return `Deal {amount} damage {effect.hits} times.`
		end
		return `Deal {amount} damage.`
	elseif op == "Block" then
		return `Gain {effect.amount} Block.`
	elseif op == "ApplyStatus" then
		local status = statuses[effect.status]
		local statusName = if status then status.name else effect.status
		if effect.to == "Self" then
			return `Gain {effect.amount} {statusName}.`
		end
		return `Apply {effect.amount} {statusName}.`
	elseif op == "Draw" then
		return if effect.amount == 1 then "Draw 1 card." else `Draw {effect.amount} cards.`
	elseif op == "GainRam" then
		return `Gain {effect.amount} RAM.`
	elseif op == "Heal" then
		return `Heal {effect.amount} HP.`
	elseif op == "LoseHp" then
		return `Lose {effect.amount} HP.`
	end
	return ""
end

-- Rules text for a resolved card.
function CardResolver.describe(card, statuses, damageFor: ((number) -> number)?): string
	if card.description then
		return card.description
	end
	local parts = {}
	for _, effect in card.effects do
		local text = describeEffect(effect, statuses, damageFor)
		if text ~= "" then
			table.insert(parts, text)
		end
	end
	if card.exhaust or card.type == "Power" then
		table.insert(parts, "Exhaust.")
	end
	return table.concat(parts, " ")
end

-- Keywords used on a card, for hover tooltips.
function CardResolver.keywords(card): { string }
	local found, seen = {}, {}
	for _, effect in card.effects do
		if effect.op == "ApplyStatus" and not seen[effect.status] then
			seen[effect.status] = true
			table.insert(found, effect.status)
		elseif effect.op == "Block" and not seen.Block then
			seen.Block = true
			table.insert(found, "Block")
		end
	end
	if (card.exhaust or card.type == "Power") and not seen.Exhaust then
		table.insert(found, "Exhaust")
	end
	if card.mutation then
		table.insert(found, card.mutation)
	end
	return found
end

return CardResolver
