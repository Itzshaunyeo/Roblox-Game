-- Combat rules tests. Run from the repo root:  lune run tests/combat.spec.luau
-- (Lune: https://lune-org.github.io/docs — a standalone Luau runtime, not needed to play the game.)

local Harness = require("./harness")

local defs = Harness.defs()
local CombatEngine = Harness.require(Harness.Server.Combat.CombatEngine)
local Rng = Harness.require(Harness.Server.Combat.Rng)

local GlitchSystem = Harness.require(Harness.Server.Combat.GlitchSystem)
local GlitchConfig = Harness.require(Harness.Shared.Config.Glitch)

local function glitchFight(seed, deck)
	local engine = CombatEngine.new(defs, { seed = seed, deck = deck, enemyIds = { "pixel_pest" } })
	GlitchSystem.attach(engine, GlitchConfig)
	engine:start()
	return engine
end

local passed, failed = 0, 0
local function test(name: string, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  PASS  " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end

local function eq(actual, expected, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

local function newFight(seed: number?, deck: { string }?)
	local engine = CombatEngine.new(defs, {
		seed = seed or 1,
		deck = deck or defs.rules.StarterDeck,
		enemyIds = { "pixel_pest" },
	})
	engine:start()
	return engine
end

local function findInHand(engine, cardId: string)
	for _, card in engine.hand do
		if card.cardId == cardId then
			return card
		end
	end
	return nil
end

-- Card ids that are in every zone, sorted: proves no card was lost or copied.
local function zoneSignature(engine): string
	local uids = engine:allCardUids()
	table.sort(uids)
	return table.concat(uids, ",")
end

print("Combat engine")

test("a fight starts with 5 cards, 3 RAM and an intent", function()
	local engine = newFight()
	eq(#engine.hand, 5, "hand")
	eq(#engine.drawPile, 5, "draw pile")
	eq(engine.player.ram, 3, "ram")
	eq(engine.phase, "PlayerTurn", "phase")
	eq(engine.enemies[1].intent.kind, "Attack", "first intent (Chomp)")
	eq(engine.enemies[1].intent.damage, 7, "intent damage")
end)

test("Bit Strike deals 6 and costs 1 RAM", function()
	local engine = newFight(1, { "bit_strike", "bit_strike", "bit_strike", "bit_strike", "bit_strike" })
	local enemy = engine.enemies[1]
	local hpBefore = enemy.hp
	local ok = engine:playCard(engine.hand[1].uid, enemy.uid)
	assert(ok, "play failed")
	eq(enemy.hp, hpBefore - 6, "enemy hp")
	eq(engine.player.ram, 2, "ram")
	eq(#engine.discardPile, 1, "discard")
end)

test("a refused play changes nothing", function()
	local engine = newFight(1, { "packet_burst", "packet_burst", "packet_burst", "packet_burst", "packet_burst" })
	assert(engine:playCard(engine.hand[1].uid, 1))
	local before = Harness.serialize(engine:snapshot())
	local ok, reason = engine:playCard(engine.hand[1].uid, 1) -- costs 2, only 1 RAM left
	eq(ok, false, "ok")
	eq(reason, "not_enough_ram", "reason")
	eq(Harness.serialize(engine:snapshot()), before, "state")
	local ok2, reason2 = engine:playCard(9999, 1)
	eq(ok2, false)
	eq(reason2, "card_not_in_hand")
	engine.player.ram = 3
	local ok3, reason3 = engine:playCard(engine.hand[1].uid, 42)
	eq(ok3, false)
	eq(reason3, "bad_target")
end)

test("Block absorbs damage and clears at the start of your turn", function()
	local engine = newFight(1, { "firewall", "firewall", "firewall", "firewall", "firewall" })
	for _ = 1, 3 do
		assert(engine:playCard(engine.hand[1].uid))
	end
	eq(engine.player.block, 15, "block")
	local hp = engine.player.hp
	engine:endTurn() -- Chomp for 7 into 15 block
	eq(engine.player.hp, hp, "hp unchanged")
	eq(engine.player.block, 0, "block cleared at turn start")
end)

test("Exposed makes the target take 50% more and wears off", function()
	local engine = newFight(1, { "packet_burst", "bit_strike", "bit_strike", "bit_strike", "bit_strike" })
	local enemy = engine.enemies[1]
	assert(engine:playCard(findInHand(engine, "packet_burst").uid, enemy.uid))
	eq(enemy.statuses.Exposed, 2, "exposed stacks")
	local hp = enemy.hp
	assert(engine:playCard(findInHand(engine, "bit_strike").uid, enemy.uid))
	eq(enemy.hp, hp - 9, "6 * 1.5")
	engine:endTurn()
	eq(enemy.statuses.Exposed, 1, "decays at end of enemy turn")
end)

test("Virus ticks at the start of the enemy turn and goes down", function()
	local engine = newFight(1, { "malware_drip", "firewall", "firewall", "firewall", "firewall" })
	local enemy = engine.enemies[1]
	assert(engine:playCard(findInHand(engine, "malware_drip").uid, enemy.uid))
	local hp = enemy.hp
	engine:endTurn()
	eq(enemy.hp, hp - 5, "virus damage")
	eq(enemy.statuses.Virus, 4, "virus decays")
end)

test("Overclock adds damage and the intent shows it", function()
	local engine = newFight(1)
	local enemy = engine.enemies[1]
	engine:applyStatus(enemy, "Overclock", 2)
	engine:refreshIntents()
	eq(enemy.intent.damage, 9, "7 + 2")
end)

test("drawing reshuffles the discard pile when the draw pile runs out", function()
	local engine = newFight(3)
	engine:endTurn()
	eq(#engine.hand, 5, "turn 2 hand")
	eq(#engine.drawPile, 0, "draw pile used up")
	engine:endTurn()
	eq(#engine.hand, 5, "turn 3 hand after reshuffle")
	eq(#engine.drawPile + #engine.discardPile + #engine.hand, 10, "deck size")
end)

test("hand limit: extra draws go to the discard pile", function()
	local deck = table.create(15, "ping")
	local engine = newFight(1, deck)
	engine:drawCards(10)
	eq(#engine.hand, 10, "hand capped")
	eq(#engine.discardPile, 5, "burned")
end)

test("a glitched card uses its mutation data (Scrambled Bit Strike hits 3x3)", function()
	local engine = CombatEngine.new(defs, {
		seed = 1,
		deck = { { cardId = "bit_strike", mutation = "Scrambled" } },
		enemyIds = { "pixel_pest" },
	})
	engine:start()
	local enemy = engine.enemies[1]
	local hp = enemy.hp
	assert(engine:playCard(engine.hand[1].uid, enemy.uid))
	eq(enemy.hp, hp - 9, "3 hits of 3")
	eq(engine:snapshot().hand[1], nil)
end)

test("CardPlayed hook fires so the glitch system can plug in", function()
	local engine = newFight(1)
	local seen = nil
	engine:on("CardPlayed", function(_, payload)
		seen = payload.card.id
		payload.instance.mutation = "Overclocked"
	end)
	local card = engine.hand[1]
	assert(engine:playCard(card.uid, 1))
	eq(seen, card.cardId, "hook payload")
	eq(card.mutation, "Overclocked", "instance mutated for the rest of the run")
end)

test("killing the enemy wins; losing all HP loses", function()
	local engine = newFight(1)
	local enemy = engine.enemies[1]
	enemy.hp = 1
	assert(engine:playCard(findInHand(engine, "bit_strike").uid, enemy.uid))
	eq(engine.phase, "Won", "won")
	local ok, reason = engine:endTurn()
	eq(ok, false)
	eq(reason, "not_your_turn")

	local engine2 = newFight(1)
	engine2.player.hp = 1
	engine2:endTurn()
	eq(engine2.phase, "Lost", "lost")
end)

test("the enemy never uses the same move 3 turns in a row", function()
	for seed = 1, 200 do
		local engine = newFight(seed)
		engine.player.hp = 100000
		for _ = 1, 30 do
			engine:endTurn()
		end
		local history = engine.enemies[1].history
		for i = 3, #history do
			assert(not (history[i] == history[i - 1] and history[i] == history[i - 2]), "3 in a row at seed " .. seed)
		end
	end
end)

test("same seed + same actions = same fight (replays and saves)", function()
	local function play(seed)
		local engine = newFight(seed)
		local log = {}
		for _ = 1, 12 do
			while not engine:isOver() and engine.phase == "PlayerTurn" do
				local played = false
				for _, card in engine.hand do
					if engine:playCard(card.uid, 1) then
						played = true
						break
					end
				end
				if not played then
					break
				end
			end
			if engine:isOver() then
				break
			end
			engine:endTurn()
			table.insert(log, Harness.serialize(engine:snapshot()))
		end
		return table.concat(log, "|")
	end
	eq(play(77), play(77), "replay")
	assert(play(77) ~= play(78), "different seeds should differ")
end)

test("10,000 random actions: every card stays in exactly one zone", function()
	local actions = 0
	local seed = 1
	while actions < 10000 do
		local allCards = {}
		for id in defs.cards do
			table.insert(allCards, id)
		end
		table.sort(allCards)
		local engine = glitchFight(seed, allCards) -- every card, with glitching on
		local expected = zoneSignature(engine)
		local rng = Rng.new(seed * 7)
		while not engine:isOver() and actions < 10000 do
			actions += 1
			if #engine.hand == 0 or rng:nextInteger(1, 6) == 1 then
				engine:endTurn()
			else
				local card = engine.hand[rng:nextInteger(1, #engine.hand)]
				engine:playCard(card.uid, rng:nextInteger(0, 2)) -- includes bad targets on purpose
			end
			eq(zoneSignature(engine), expected, "zones after action " .. actions)
			assert(engine.player.ram >= 0, "negative RAM")
			eq(#engine.limbo, 0, "limbo empty")
		end
		seed += 1
	end
end)

test("card text shows the real damage (Exposed enemy: Bit Strike says 9)", function()
	local engine = newFight(1, { "bit_strike", "bit_strike", "bit_strike", "bit_strike", "bit_strike" })
	engine:applyStatus(engine.enemies[1], "Exposed", 1)
	local snap = engine:snapshot()
	eq(snap.hand[1].description, "Deal 9 damage.", "description")
end)

test("the snapshot never reveals the draw pile order", function()
	local snap = newFight(1):snapshot()
	eq(snap.drawPile, nil, "drawPile")
	eq(type(snap.drawCount), "number", "drawCount")
end)

test("every card has rules text and valid ops, statuses and costs", function()
	local Effects = defs.effects
	for id, _ in defs.cards do
		for _, form in { { false, nil }, { true, nil }, { false, "Overclocked" }, { false, "Scrambled" }, { false, "Corrupted" } } do
			local card = defs.resolver.resolve(defs.cards, id, form[1], form[2])
			assert(card.cost >= 0, id .. " cost")
			assert(#defs.resolver.describe(card, defs.statuses) > 0, id .. " has no text")
			for _, effect in card.effects do
				assert(Effects.ops[effect.op], id .. " unknown op " .. tostring(effect.op))
				if effect.op == "ApplyStatus" then
					assert(defs.statuses[effect.status], id .. " unknown status " .. tostring(effect.status))
				end
			end
		end
	end
	for id, enemy in defs.enemies do
		for moveId, move in enemy.moves do
			for _, effect in move.effects do
				assert(Effects.ops[effect.op], id .. "." .. moveId .. " unknown op")
			end
		end
		for moveId in enemy.ai.weights or {} do
			assert(enemy.moves[moveId], id .. " weight for missing move " .. moveId)
		end
		for _, moveId in enemy.ai.pattern or {} do
			assert(enemy.moves[moveId], id .. " pattern has missing move " .. moveId)
		end
		assert(enemy.ai.weights or enemy.ai.pattern, id .. " has no AI")
	end
end)

print("Glitch mutations")

test("about 20% of plays glitch, split about 45/35/20", function()
	local counts = { Overclocked = 0, Scrambled = 0, Corrupted = 0 }
	local plays = 0
	for seed = 1, 4000 do
		local engine = glitchFight(seed, { "firewall", "firewall", "firewall", "firewall", "firewall" })
		engine.player.ram = 99
		local card = engine.hand[1]
		assert(engine:playCard(card.uid))
		plays += 1
		if card.mutation then
			counts[card.mutation] += 1
		end
	end
	local total = counts.Overclocked + counts.Scrambled + counts.Corrupted
	local rate = total / plays
	assert(rate > 0.17 and rate < 0.23, "glitch rate " .. rate)
	assert(math.abs(counts.Overclocked / total - 0.45) < 0.05, "overclocked share")
	assert(math.abs(counts.Corrupted / total - 0.20) < 0.05, "corrupted share")
	print(string.format("        rate %.1f%%: Overclocked %d, Scrambled %d, Corrupted %d", rate * 100, counts.Overclocked, counts.Scrambled, counts.Corrupted))
end)

test("a glitched card keeps its form and patched cards never glitch", function()
	for seed = 1, 300 do
		local engine = glitchFight(seed, {
			{ cardId = "firewall", mutation = "Scrambled" }, { cardId = "firewall", patched = true },
			{ cardId = "firewall", patched = true }, { cardId = "firewall", patched = true }, { cardId = "firewall", patched = true },
		})
		engine.player.ram = 99
		for _, card in table.clone(engine.hand) do
			assert(engine:playCard(card.uid))
			if card.patched then
				eq(card.mutation, nil, "patched card glitched")
			else
				eq(card.mutation, "Scrambled", "form changed")
			end
		end
	end
end)

test("the card that wins the fight can still glitch before CombatEnd hooks run", function()
	local found = false
	for seed = 1, 200 do
		local engine = glitchFight(seed, { "bit_strike", "bit_strike", "bit_strike", "bit_strike", "bit_strike" })
		local seenAtEnd = nil
		engine:on("CombatEnd", function()
			seenAtEnd = engine.discardPile[#engine.discardPile].mutation
		end)
		engine.enemies[1].hp = 1
		local card = engine.hand[1]
		assert(engine:playCard(card.uid, 1))
		eq(engine.phase, "Won")
		eq(seenAtEnd, card.mutation, "hook saw the final form")
		if card.mutation then
			found = true
		end
	end
	assert(found, "no seed glitched the winning card")
end)

test("powers: Auto Firewall gives Block and Self-Repair heals every turn", function()
	local engine = newFight(1, { "auto_firewall", "self_repair", "firewall", "firewall", "firewall" })
	engine.player.hp = 50
	engine.player.ram = 99
	assert(engine:playCard(findInHand(engine, "auto_firewall").uid))
	assert(engine:playCard(findInHand(engine, "self_repair").uid))
	eq(#engine.exhaustPile, 2, "powers exhaust")
	engine.enemies[1].nextMove = "hunker"
	engine:refreshIntents()
	engine:endTurn()
	eq(engine.player.block, 4, "auto firewall block")
	eq(engine.player.hp, 52, "self-repair heal")
end)

print("RNG")

test("shuffle is uniform (chi-square over 24,000 shuffles of 4 cards)", function()
	local rng = Rng.new(12345)
	local counts = {}
	for _ = 1, 24000 do
		local deck = { "a", "b", "c", "d" }
		rng:shuffle(deck)
		local key = table.concat(deck)
		counts[key] = (counts[key] or 0) + 1
	end
	local orders, chi = 0, 0
	for _, count in counts do
		orders += 1
		chi += (count - 1000) ^ 2 / 1000
	end
	eq(orders, 24, "all 24 orders seen")
	assert(chi < 41.6, "biased shuffle, chi-square = " .. chi)
end)

test("nextInteger covers both ends", function()
	local rng = Rng.new(5)
	local seen = {}
	for _ = 1, 1000 do
		seen[rng:nextInteger(1, 3)] = true
	end
	assert(seen[1] and seen[2] and seen[3] and not seen[0] and not seen[4], "range")
end)

print("Balance (greedy bot)")

-- A simple greedy player: block when the hit is big, otherwise attack; plays powers first.
local function botFight(seed: number, deck, enemyId: string, relics: { string }?)
	local engine = CombatEngine.new(defs, { seed = seed, deck = deck, enemyIds = { enemyId } })
	if relics then
		Harness.require(Harness.Server.Combat.RelicSystem).attach(engine, relics, Harness.require(Harness.Shared.Config.Relics))
	end
	engine:start()
	local startHp = engine.player.hp
	while not engine:isOver() and engine.turn <= 60 do
		local enemy = engine.enemies[1]
		local incoming = (enemy.intent and enemy.intent.damage or 0) * (enemy.intent and enemy.intent.hits or 1)
		local progress = true
		while progress and engine.phase == "PlayerTurn" do
			progress = false
			local best, bestScore = nil, -math.huge
			for _, inst in engine.hand do
				local card = engine:resolveCard(inst)
				if card.cost <= engine.player.ram and not card.unplayable then
					local score = 0
					for _, e in card.effects do
						if e.op == "Damage" then
							score += e.amount * (e.hits or 1)
						elseif e.op == "Block" then
							score += if incoming > engine.player.block then math.min(e.amount, incoming - engine.player.block) * 1.2 else 0
						elseif e.op == "ApplyStatus" then
							score += 5
						elseif e.op == "Draw" or e.op == "GainRam" then
							score += 4
						end
					end
					if card.type == "Power" then
						score += 20
					end
					score = score / math.max(card.cost, 0.5)
					if score > bestScore then
						best, bestScore = inst, score
					end
				end
			end
			if best and engine:playCard(best.uid, enemy.uid) then
				progress = true
			end
		end
		if engine:isOver() then
			break
		end
		engine:endTurn()
	end
	return engine.phase == "Won", engine.turn, startHp - engine.player.hp
end

local function balance(label: string, deck, enemyId: string, fights: number)
	local wins, turns, hpLost = 0, 0, 0
	for seed = 1, fights do
		local won, t, lost = botFight(seed, deck, enemyId)
		wins += if won then 1 else 0
		turns += t
		hpLost += lost
	end
	print(string.format("        %-28s win %3d%%  avg %4.1f turns  avg HP lost %4.1f", label, wins / fights * 100, turns / fights, hpLost / fights))
	return wins / fights
end

test("starter deck beats every normal enemy most of the time", function()
	for _, enemyId in { "pixel_pest", "spike_shell", "ghost_kart", "glitch_slime", "unscripted_npc" } do
		local rate = balance("starter vs " .. enemyId, defs.rules.StarterDeck, enemyId, 300)
		assert(rate > 0.9, enemyId .. " too hard for the starter deck")
	end
end)

test("elites and The Crash need a better deck (report only)", function()
	local midDeck = table.clone(defs.rules.StarterDeck)
	for _, id in { "buffer_overflow", "defrag", "auto_firewall", "syntax_error", "double_tap" } do
		table.insert(midDeck, id)
	end
	for _, enemyId in { "the_antivirus", "speedrunner", "the_crash" } do
		balance("starter vs " .. enemyId, defs.rules.StarterDeck, enemyId, 200)
		balance("mid-run deck vs " .. enemyId, midDeck, enemyId, 200)
	end
end)

test("relics fire: shield.cfg gives 5 Block on turn 1, Debug Console draws 7", function()
	local RelicSystem = Harness.require(Harness.Server.Combat.RelicSystem)
	local Relics = Harness.require(Harness.Shared.Config.Relics)
	local engine = CombatEngine.new(defs, { seed = 1, deck = defs.rules.StarterDeck, enemyIds = { "pixel_pest" } })
	RelicSystem.attach(engine, { "shield_cfg", "debug_console", "wallhack" }, Relics)
	engine:start()
	eq(engine.player.block, 5, "shield.cfg")
	eq(#engine.hand, 7, "debug console")
	eq(engine.enemies[1].statuses.Exposed, 1, "wallhack")
end)

test("The Antivirus deletes a card and the card count stays consistent", function()
	local engine = newFight(1)
	engine.player.hp = 9999
	local before = #engine:allCardUids()
	local deleted = 0
	for _ = 1, 12 do
		engine:endTurn()
	end
	local e2 = CombatEngine.new(defs, { seed = 2, deck = defs.rules.StarterDeck, enemyIds = { "the_antivirus" } })
	e2:start()
	e2.player.hp = 9999
	for _ = 1, 6 do
		e2:endTurn()
	end
	deleted = #e2.deletedPile
	assert(deleted >= 1, "no card deleted")
	eq(#e2:allCardUids(), before, "cards in all zones")
end)

print(`\n{passed} passed, {failed} failed`)
if failed > 0 then
	local process = require("@lune/process")
	process.exit(1)
end
