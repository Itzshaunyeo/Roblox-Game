-- CombatEngine (ModuleScript)
-- The rules of ONE fight. Pure logic: no Instances, no remotes, no UI. That makes it easy
-- to test, and impossible for a client to change, because it only ever runs on the server.
--
-- Card zones (card-game skill): every card instance has a unique uid and is in exactly one
-- of drawPile, hand, limbo (being played), discardPile, exhaustPile.
--
-- Turn order:
--   Player turn start: Block -> 0, Virus ticks, RAM refills, draw 5
--   Player plays cards, then presses End Turn: hand is discarded, player's timed statuses tick down
--   Each enemy: Block -> 0, Virus ticks, does its intent, its timed statuses tick down
--   Enemies pick their next intent, and a new player turn starts
--
-- Hooks for later systems (glitch mutations, relics, statuses with triggers):
--   engine:on("CombatStart" | "PlayerTurnStart" | "CardPlayed" | "PlayerTurnEnd"
--             | "EnemyTurnEnd" | "CombatEnd", function(engine, payload) ... end)
--   "CardPlayed" gets { instance = cardInstance, card = resolvedCard }. The glitch system will
--   listen here and set instance.mutation, which CardResolver already understands.

local Rng = require(script.Parent.Rng)
local Effects = require(script.Parent.Effects)
local EnemyAI = require(script.Parent.EnemyAI)

local CombatEngine = {}
CombatEngine.__index = CombatEngine

export type CardInstance = { uid: number, cardId: string, upgraded: boolean?, mutation: string? }

local PLAYER_UID = 0

--[[
	defs = { cards, enemies, statuses, rules, resolver }   (the config modules + CardResolver)
	options = {
		seed: number,
		deck: { CardInstance-like tables or card id strings },
		enemyIds: { string },
		playerHp: number?, playerMaxHp: number?,
	}
]]
function CombatEngine.new(defs, options)
	local self = setmetatable({}, CombatEngine)
	self.defs = defs
	self.rules = defs.rules
	self.deckRng = Rng.new(options.seed)
	self.aiRng = Rng.new(options.seed * 31 + 7)
	self.glitchRng = Rng.new(options.seed * 17 + 3)
	self.hooks = {}
	self.events = {}
	self.effectsThisAction = 0
	self.turn = 0
	self.phase = "Setup" -- Setup | PlayerTurn | EnemyTurn | Won | Lost
	self.nextCardUid = 1

	local maxHp = options.playerMaxHp or self.rules.PlayerMaxHp
	self.player = {
		uid = PLAYER_UID,
		isPlayer = true,
		name = self.rules.PlayerName,
		hp = options.playerHp or maxHp,
		maxHp = maxHp,
		block = 0,
		statuses = {},
		ram = 0,
		maxRam = self.rules.MaxRam,
	}

	self.enemies = {}
	for index, enemyId in options.enemyIds do
		local enemyDef = defs.enemies[enemyId]
		assert(enemyDef, `unknown enemy id {enemyId}`)
		local hp = self.aiRng:nextInteger(enemyDef.hp[1], enemyDef.hp[2])
		table.insert(self.enemies, {
			uid = index,
			isPlayer = false,
			enemyId = enemyId,
			name = enemyDef.name,
			hp = hp,
			maxHp = hp,
			block = 0,
			statuses = {},
			history = {},
			nextMove = nil,
		})
	end

	self.drawPile, self.hand, self.limbo, self.discardPile, self.exhaustPile = {}, {}, {}, {}, {}
	self.deletedPile = {} -- cards The Antivirus deleted: gone for the rest of the run
	for _, entry in options.deck do
		local instance = if type(entry) == "string" then { cardId = entry } else table.clone(entry)
		assert(defs.cards[instance.cardId], `unknown card id {instance.cardId}`)
		instance.uid = self.nextCardUid
		self.nextCardUid += 1
		table.insert(self.drawPile, instance)
	end
	self.deckRng:shuffle(self.drawPile)

	return self
end

-- HOOKS ------------------------------------------------------------------------------------

function CombatEngine:on(name: string, callback)
	self.hooks[name] = self.hooks[name] or {}
	table.insert(self.hooks[name], callback)
end

function CombatEngine:emit(name: string, payload)
	for _, callback in self.hooks[name] or {} do
		callback(self, payload)
	end
end

-- Events are a log the client uses for animations (damage numbers, shake, card draw).
function CombatEngine:pushEvent(event)
	table.insert(self.events, event)
end

function CombatEngine:takeEvents()
	local events = self.events
	self.events = {}
	return events
end

-- QUERIES ----------------------------------------------------------------------------------

function CombatEngine:isOver(): boolean
	return self.phase == "Won" or self.phase == "Lost"
end

function CombatEngine:getEnemy(uid)
	for _, enemy in self.enemies do
		if enemy.uid == uid then
			return enemy
		end
	end
	return nil
end

function CombatEngine:aliveEnemies()
	local alive = {}
	for _, enemy in self.enemies do
		if enemy.hp > 0 then
			table.insert(alive, enemy)
		end
	end
	return alive
end

function CombatEngine:resolveCard(instance: CardInstance)
	return self.defs.resolver.resolve(self.defs.cards, instance.cardId, instance.upgraded, instance.mutation)
end

-- DAMAGE, BLOCK, STATUSES ------------------------------------------------------------------

-- Damage after the attacker's and defender's statuses, before Block.
function CombatEngine:calculateDamage(source, target, baseAmount: number): number
	local amount = baseAmount
	local statuses = self.defs.statuses
	if source then
		for statusId, stacks in source.statuses do
			local def = statuses[statusId]
			if def and def.outgoingFlat then
				amount += stacks
			end
		end
		for statusId in source.statuses do
			local def = statuses[statusId]
			if def and def.outgoingMult then
				amount *= def.outgoingMult
			end
		end
	end
	for statusId in target.statuses do
		local def = statuses[statusId]
		if def and def.incomingMult then
			amount *= def.incomingMult
		end
	end
	return math.max(0, math.floor(amount))
end

function CombatEngine:dealDamage(source, target, baseAmount: number)
	local amount = self:calculateDamage(source, target, baseAmount)
	local blocked = math.min(target.block, amount)
	target.block -= blocked
	local hpLoss = amount - blocked
	target.hp = math.max(0, target.hp - hpLoss)
	self:pushEvent({ type = "Damage", target = target.uid, amount = hpLoss, blocked = blocked })
	self:checkEnd()
end

-- Lose HP directly (ignores Block): Virus, cursed cards.
function CombatEngine:loseHp(target, amount: number)
	target.hp = math.max(0, target.hp - amount)
	self:pushEvent({ type = "Damage", target = target.uid, amount = amount, blocked = 0 })
	self:checkEnd()
end

function CombatEngine:heal(target, amount: number)
	local healed = math.min(amount, target.maxHp - target.hp)
	if healed > 0 then
		target.hp += healed
		self:pushEvent({ type = "Heal", target = target.uid, amount = healed })
	end
end

function CombatEngine:gainBlock(target, amount: number)
	target.block += amount
	self:pushEvent({ type = "Block", target = target.uid, amount = amount })
end

function CombatEngine:applyStatus(target, statusId: string, amount: number)
	if not self.defs.statuses[statusId] then
		warn("[Combat] unknown status:", statusId)
		return
	end
	target.statuses[statusId] = (target.statuses[statusId] or 0) + amount
	if target.statuses[statusId] <= 0 then
		target.statuses[statusId] = nil
	end
	self:pushEvent({ type = "Status", target = target.uid, status = statusId, amount = amount })
end

-- Start of a fighter's turn: Block clears, then tick statuses like Virus.
function CombatEngine:startOfTurn(fighter, keepBlock: boolean?)
	if not keepBlock then
		fighter.block = 0
	end
	local statuses = self.defs.statuses
	for _, statusId in self:sortedStatusIds(fighter) do
		local def = statuses[statusId]
		local stacks = fighter.statuses[statusId]
		if def.tickDamage and stacks and stacks > 0 then
			self:loseHp(fighter, stacks)
			if def.decay == "AfterTick" then
				self:decayStatus(fighter, statusId)
			end
			if self:isOver() then
				return
			end
		end
		if def.onTurnStart and stacks and stacks > 0 then
			-- Powers like Auto Firewall: run the status's effects, with amount = "stacks"
			-- meaning "as many as this status has".
			local effects = {}
			for _, effect in def.onTurnStart do
				local copy = table.clone(effect)
				if copy.amount == "stacks" then
					copy.amount = stacks
				end
				table.insert(effects, copy)
			end
			self.defs.effects.resolve(self, effects, { source = fighter, target = fighter })
			if self:isOver() then
				return
			end
		end
	end
end

-- End of a fighter's turn: timed statuses go down by 1.
function CombatEngine:endOfTurn(fighter)
	for _, statusId in self:sortedStatusIds(fighter) do
		if self.defs.statuses[statusId].decay == "TurnEnd" then
			self:decayStatus(fighter, statusId)
		end
	end
end

function CombatEngine:decayStatus(fighter, statusId: string)
	local stacks = (fighter.statuses[statusId] or 0) - 1
	fighter.statuses[statusId] = if stacks > 0 then stacks else nil
end

-- Status ids in a fixed order, so results never depend on table order.
function CombatEngine:sortedStatusIds(fighter): { string }
	local ids = {}
	for statusId in fighter.statuses do
		table.insert(ids, statusId)
	end
	table.sort(ids)
	return ids
end

-- CARDS ------------------------------------------------------------------------------------

function CombatEngine:drawCards(count: number)
	local drawn = 0
	for _ = 1, count do
		if #self.drawPile == 0 then
			if #self.discardPile == 0 then
				break -- nothing left anywhere; just stop drawing
			end
			self.drawPile = self.discardPile
			self.discardPile = {}
			self.deckRng:shuffle(self.drawPile)
			self:pushEvent({ type = "Shuffle", count = #self.drawPile })
		end
		local card = table.remove(self.drawPile)
		if #self.hand >= self.rules.HandLimit then
			table.insert(self.discardPile, card) -- hand full: burned to the discard pile
		else
			table.insert(self.hand, card)
			drawn += 1
		end
	end
	if drawn > 0 then
		self:pushEvent({ type = "Draw", count = drawn })
	end
end

local function removeByUid(list, uid: number)
	for index, card in list do
		if card.uid == uid then
			return table.remove(list, index)
		end
	end
	return nil
end

-- The Antivirus: delete a random card from the draw pile (or discard pile if the draw pile is empty).
function CombatEngine:deleteRandomCard()
	local pile = if #self.drawPile > 0 then self.drawPile else self.discardPile
	if #pile == 0 then
		return
	end
	local card = table.remove(pile, self.aiRng:nextInteger(1, #pile))
	card.deleted = true
	table.insert(self.deletedPile, card)
	local def = self:resolveCard(card)
	self:pushEvent({ type = "Deleted", uid = card.uid, cardId = card.cardId, name = def.name })
end

-- Returns true, or false and a short reason. Nothing changes unless it returns true.
function CombatEngine:playCard(cardUid: number, targetUid: number?): (boolean, string?)
	if self.phase ~= "PlayerTurn" then
		return false, "not_your_turn"
	end

	local instance
	for _, card in self.hand do
		if card.uid == cardUid then
			instance = card
			break
		end
	end
	if not instance then
		return false, "card_not_in_hand"
	end

	local card = self:resolveCard(instance)
	if card.unplayable then
		return false, "unplayable"
	end
	if self.player.ram < card.cost then
		return false, "not_enough_ram"
	end

	local target = nil
	if card.target == "Enemy" then
		if targetUid ~= nil then
			target = self:getEnemy(targetUid)
		else
			local alive = self:aliveEnemies()
			if #alive == 1 then
				target = alive[1] -- only one enemy: aim at it automatically
			end
		end
		if not target or target.hp <= 0 then
			return false, "bad_target"
		end
	end

	-- Everything is valid: commit.
	self.effectsThisAction = 0
	self.player.ram -= card.cost
	removeByUid(self.hand, cardUid)
	table.insert(self.limbo, instance) -- held here while it resolves (so Draw cannot reshuffle it)
	self:pushEvent({ type = "CardPlayed", uid = instance.uid, cardId = instance.cardId })

	self.defs.effects.resolve(self, card.effects, { source = self.player, target = target or self.player })

	-- If the fight ended mid-card, checkEnd already moved it out of limbo.
	if removeByUid(self.limbo, instance.uid) then
		if card.exhaust or card.type == "Power" then
			table.insert(self.exhaustPile, instance)
		else
			table.insert(self.discardPile, instance)
		end
	end

	self:emit("CardPlayed", { instance = instance, card = card })
	self:refreshIntents()
	self:flushEnd()
	return true
end

-- TURNS ------------------------------------------------------------------------------------

function CombatEngine:start()
	assert(self.phase == "Setup", "combat already started")
	self:emit("CombatStart", {})
	for _, enemy in self.enemies do
		self:chooseIntent(enemy)
	end
	self:startPlayerTurn()
	self:flushEnd()
end

function CombatEngine:startPlayerTurn()
	self.turn += 1
	self.phase = "PlayerTurn"
	self.effectsThisAction = 0
	-- Turn 1 keeps Block gained before the fight started (relics like shield.cfg).
	self:startOfTurn(self.player, self.turn == 1)
	if self:isOver() then
		return
	end
	self.player.ram = self.player.maxRam
	self:pushEvent({ type = "TurnStart", turn = self.turn })
	self:emit("PlayerTurnStart", { turn = self.turn })
	self:drawCards(self.rules.DrawPerTurn)
	self:refreshIntents()
end

function CombatEngine:endTurn(): (boolean, string?)
	if self.phase ~= "PlayerTurn" then
		return false, "not_your_turn"
	end
	self:emit("PlayerTurnEnd", { turn = self.turn })
	while #self.hand > 0 do
		table.insert(self.discardPile, table.remove(self.hand))
	end
	self:endOfTurn(self.player)

	self.phase = "EnemyTurn"
	self.effectsThisAction = 0
	for _, enemy in self.enemies do
		if self:isOver() then
			break
		end
		if enemy.hp > 0 then
			self:runEnemyTurn(enemy)
		end
	end
	if self:isOver() then
		self:flushEnd()
		return true
	end
	self:emit("EnemyTurnEnd", { turn = self.turn })
	for _, enemy in self:aliveEnemies() do
		self:chooseIntent(enemy)
	end
	self:startPlayerTurn()
	self:flushEnd()
	return true
end

function CombatEngine:runEnemyTurn(enemy)
	self:startOfTurn(enemy)
	if self:isOver() or enemy.hp <= 0 then
		return
	end
	local move = self.defs.enemies[enemy.enemyId].moves[enemy.nextMove]
	self:pushEvent({ type = "EnemyMove", source = enemy.uid, name = move.name, intent = move.intent })
	self.defs.effects.resolve(self, move.effects, { source = enemy, target = self.player })
	table.insert(enemy.history, enemy.nextMove)
	self:endOfTurn(enemy)
end

-- INTENTS ----------------------------------------------------------------------------------

function CombatEngine:chooseIntent(enemy)
	local enemyDef = self.defs.enemies[enemy.enemyId]
	enemy.nextMove = EnemyAI.chooseMove(enemyDef, enemy.history, self.aiRng)
	self:refreshIntents()
end

-- What each enemy plans to do, with damage already adjusted for current statuses,
-- so the number on screen is the number you will take (before your Block).
function CombatEngine:refreshIntents()
	for _, enemy in self.enemies do
		if enemy.hp > 0 and enemy.nextMove then
			local move = self.defs.enemies[enemy.enemyId].moves[enemy.nextMove]
			local intent = { kind = move.intent, name = move.name }
			for _, effect in move.effects do
				if effect.op == "Damage" then
					intent.damage = self:calculateDamage(enemy, self.player, effect.amount)
					intent.hits = effect.hits or 1
				end
			end
			enemy.intent = intent
		else
			enemy.intent = nil
		end
	end
end

-- WIN / LOSE -------------------------------------------------------------------------------

function CombatEngine:checkEnd()
	if self:isOver() then
		return
	end
	if self.player.hp <= 0 then
		self.phase = "Lost"
	elseif #self:aliveEnemies() == 0 then
		self.phase = "Won"
	else
		return
	end
	-- Discard any cards still being played or in hand so every card is in a pile.
	while #self.limbo > 0 do
		table.insert(self.discardPile, table.remove(self.limbo))
	end
	self:pushEvent({ type = "CombatEnd", result = self.phase })
	self.endPending = true -- the CombatEnd hook runs once the current action has finished
end

-- Run the CombatEnd hook after the action that ended the fight is complete, so hooks that
-- run on the same action (like a glitch roll on the killing card) are already applied.
function CombatEngine:flushEnd()
	if self.endPending then
		self.endPending = false
		self:emit("CombatEnd", { result = self.phase })
	end
end

-- SNAPSHOT FOR THE CLIENT --------------------------------------------------------------------
-- Only what the player is allowed to see: the draw pile ORDER is never sent.

local function fighterView(engine, fighter)
	local statuses = {}
	for _, statusId in engine:sortedStatusIds(fighter) do
		local def = engine.defs.statuses[statusId]
		local amount = fighter.statuses[statusId]
		table.insert(statuses, {
			id = statusId,
			name = def.name,
			kind = def.kind,
			amount = amount,
			description = string.gsub(def.description, "{amount}", tostring(amount)),
		})
	end
	return {
		uid = fighter.uid,
		name = fighter.name,
		hp = fighter.hp,
		maxHp = fighter.maxHp,
		block = fighter.block,
		statuses = statuses,
	}
end

function CombatEngine:snapshot()
	local resolver = self.defs.resolver
	-- Show real damage numbers on cards (against the first living enemy).
	local aimAt = self:aliveEnemies()[1]
	local damageFor = if aimAt
		then function(amount: number): number
			return self:calculateDamage(self.player, aimAt, amount)
		end
		else nil
	local hand = {}
	for _, instance in self.hand do
		local card = self:resolveCard(instance)
		table.insert(hand, {
			uid = instance.uid,
			cardId = instance.cardId,
			name = card.name .. (if card.upgraded then "+" else ""),
			type = card.type,
			rarity = card.rarity,
			cost = card.cost,
			target = card.target,
			mutation = card.mutation,
			description = resolver.describe(card, self.defs.statuses, if card.target == "Enemy" then damageFor else nil),
			keywords = resolver.keywords(card),
			playable = self.phase == "PlayerTurn" and not card.unplayable and card.cost <= self.player.ram,
		})
	end

	local player = fighterView(self, self.player)
	player.ram = self.player.ram
	player.maxRam = self.player.maxRam

	local enemies = {}
	for _, enemy in self.enemies do
		local view = fighterView(self, enemy)
		view.enemyId = enemy.enemyId
		view.intent = enemy.intent
		table.insert(enemies, view)
	end

	return {
		phase = self.phase,
		turn = self.turn,
		player = player,
		enemies = enemies,
		hand = hand,
		drawCount = #self.drawPile,
		deletedCount = #self.deletedPile,
		discardCount = #self.discardPile,
		exhaustCount = #self.exhaustPile,
	}
end

-- Every card instance in every zone.
function CombatEngine:allCardInstances()
	local all = {}
	for _, zone in { self.drawPile, self.hand, self.limbo, self.discardPile, self.exhaustPile, self.deletedPile } do
		for _, card in zone do
			table.insert(all, card)
		end
	end
	return all
end

-- Every card uid in every zone. Used by tests to prove no card is lost or duplicated.
function CombatEngine:allCardUids(): { number }
	local uids = {}
	for _, zone in { self.drawPile, self.hand, self.limbo, self.discardPile, self.exhaustPile, self.deletedPile } do
		for _, card in zone do
			table.insert(uids, card.uid)
		end
	end
	return uids
end

return CombatEngine
