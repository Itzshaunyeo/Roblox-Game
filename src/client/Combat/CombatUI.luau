-- CombatUI (ModuleScript)
-- Draws the fight and turns taps, clicks and drags into requests. It never decides anything:
-- it shows the snapshot the server sent and asks the server to play cards.
--
-- The whole screen is built in code, so there is nothing to make by hand in StarterGui.
-- Sizes use Scale (a fraction of the screen), so it fits phones, tablets and PCs.
--
-- Controls (mouse and touch work the same way):
--   * Drag a card onto the enemy (attacks) or up out of your hand (skills/powers) to play it.
--   * Or tap a card to pick it up, then tap the enemy (or tap the card again) to play it.
--   * Hover (or pick up) a card to see what its keywords mean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Feel = require(script.Parent.Feel)
local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Statuses = require(ConfigFolder:WaitForChild("Statuses"))
local Glitch = require(ConfigFolder:WaitForChild("Glitch"))

local CombatUI = {}

-- Neon-on-dark glitch palette.
local COLORS = {
	background = Color3.fromRGB(12, 8, 24),
	panel = Color3.fromRGB(24, 18, 44),
	text = Color3.fromRGB(235, 235, 255),
	dim = Color3.fromRGB(140, 130, 170),
	hp = Color3.fromRGB(255, 60, 110),
	block = Color3.fromRGB(70, 200, 255),
	ram = Color3.fromRGB(80, 255, 170),
	gold = Color3.fromRGB(255, 210, 80),
	Attack = Color3.fromRGB(255, 70, 110),
	Skill = Color3.fromRGB(60, 200, 255),
	Power = Color3.fromRGB(190, 110, 255),
	Overclocked = Color3.fromRGB(80, 255, 170),
	Scrambled = Color3.fromRGB(255, 210, 80),
	Corrupted = Color3.fromRGB(255, 80, 80),
}

local INTENT_ICONS = {
	Attack = "⚔",
	AttackDebuff = "⚔✖",
	Defend = "🛡",
	Buff = "▲",
	Debuff = "✖",
}

local KEYWORD_TEXT = {
	Block = "Block: stops that much damage. Goes away at the start of your next turn.",
	Exhaust = "Exhaust: removed for the rest of this fight after you play it.",
}
for id, status in Statuses do
	KEYWORD_TEXT[id] = status.name .. ": " .. string.gsub(status.description, "{amount}", "X")
end
for form, text in Glitch.Descriptions do
	KEYWORD_TEXT[form] = text
end

local ERROR_TEXT = {
	not_enough_ram = "Not enough RAM!",
	not_your_turn = "Wait for your turn.",
	bad_target = "Pick an enemy to target.",
	card_not_in_hand = "That card is gone.",
	unplayable = "That card can't be played.",
	no_combat = "No fight running.",
}

-- SMALL BUILDERS ------------------------------------------------------------------------------

local function make(className: string, props, children: { Instance }?)
	local instance = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	if props.Parent then
		instance.Parent = props.Parent -- parent last
	end
	return instance
end

local function corner(radius: number)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: Color3, thickness: number)
	return make("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function label(props, children: { Instance }?)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Arcade,
		TextColor3 = COLORS.text,
		TextScaled = true,
	}
	for key, value in props do
		defaults[key] = value
	end
	return make("TextLabel", defaults, children)
end

local function bar(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3)
	local back = make("Frame", {
		Name = name,
		Position = position,
		Size = size,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(40, 30, 60),
		Parent = parent,
	}, { corner(4), stroke(Color3.new(0, 0, 0), 2) })
	make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back }, { corner(4) })
	label({ Name = "Text", Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 2, TextStrokeTransparency = 0.3, Parent = back })
	return back
end

-- Run callback when a button is pressed. Reacts on press (mouse down / touch start) instead of
-- only on Activated: in playtests Activated was sometimes skipped right after another button
-- had been clicked, which made End Turn feel dead. Activated is still connected so gamepads work;
-- a short debounce stops a single click from counting twice.
local function onPress(button: GuiButton, callback: () -> ())
	local lastFired = 0
	local function fire()
		if os.clock() - lastFired < 0.3 then
			return
		end
		lastFired = os.clock()
		callback()
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			fire()
		end
	end)
	button.Activated:Connect(fire)
end

-- BUILD THE SCREEN ---------------------------------------------------------------------------

function CombatUI.new(callbacks)
	local self = setmetatable({}, { __index = CombatUI })
	self.callbacks = callbacks -- { playCard(uid, targetUid?), endTurn(), startCombat() }
	self.cards = {} -- [uid] = card GuiObject
	self.snapshot = nil
	self.selectedUid = nil
	self.drag = nil
	self.hoverUid = nil

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", {
		Name = "CombatGui",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = false,
		Parent = playerGui,
	})
	self.gui = gui

	-- Full-screen backdrop behind everything (does not shake).
	make("Frame", { Name = "Backdrop", Size = UDim2.new(1, 0, 1, 100), Position = UDim2.fromOffset(0, -60),
		BackgroundColor3 = COLORS.background, BorderSizePixel = 0, Parent = gui }, {
		make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromRGB(30, 10, 50), COLORS.background),
		}),
	})

	local root = make("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	self.root = root
	Feel.setShakeTarget(root)

	label({ Name = "Title", Text = "GLITCH DUNGEON", Position = UDim2.fromScale(0.02, 0.01), Size = UDim2.fromScale(0.3, 0.05),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.Skill, Parent = root })
	self.turnLabel = label({ Name = "Turn", Text = "", Position = UDim2.fromScale(0.68, 0.01), Size = UDim2.fromScale(0.3, 0.05),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.dim, Parent = root })

	-- ENEMY
	local enemyArea = make("Frame", { Name = "EnemyArea", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.32),
		Size = UDim2.fromScale(0.26, 0.42), BackgroundTransparency = 1, Parent = root })
	self.enemyArea = enemyArea
	self.intentLabel = label({ Name = "Intent", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.7, 0.14), TextColor3 = COLORS.hp, Parent = enemyArea })
	self.enemyButton = make("TextButton", { Name = "EnemySprite", AutoButtonColor = false, Text = "👾", TextScaled = true,
		Font = Enum.Font.Arcade, TextColor3 = COLORS.text, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16),
		Size = UDim2.fromScale(0.5, 0.42), BackgroundColor3 = COLORS.panel, Parent = enemyArea },
		{ corner(10), make("UIAspectRatioConstraint", { AspectRatio = 1 }), stroke(COLORS.Attack, 3) })
	self.enemyStroke = self.enemyButton:FindFirstChildOfClass("UIStroke")
	self.enemyName = label({ Name = "Name", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromScale(1, 0.1), Parent = enemyArea })
	self.enemyHp = bar(enemyArea, "HpBar", UDim2.fromScale(0.5, 0.72), UDim2.fromScale(0.9, 0.09), COLORS.hp)
	self.enemyBlock = label({ Name = "Block", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.82),
		Size = UDim2.fromScale(0.9, 0.08), TextColor3 = COLORS.block, Parent = enemyArea })
	self.enemyStatuses = label({ Name = "Statuses", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.91),
		Size = UDim2.fromScale(1, 0.08), TextColor3 = COLORS.gold, Parent = enemyArea })

	onPress(self.enemyButton, function()
		self:onEnemyTapped()
	end)

	-- PLAYER (Byte)
	local playerArea = make("Frame", { Name = "PlayerArea", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.26, 0.34),
		Size = UDim2.fromScale(0.22, 0.36), BackgroundTransparency = 1, Parent = root })
	self.playerArea = playerArea
	self.playerSprite = make("Frame", { Name = "ByteSprite", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.02),
		Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = COLORS.panel, Parent = playerArea },
		{ corner(10), make("UIAspectRatioConstraint", { AspectRatio = 1 }), stroke(COLORS.ram, 3),
			label({ Text = "🐞", Size = UDim2.fromScale(1, 1) }) })
	label({ Name = "Name", Text = "BYTE", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.11), Parent = playerArea })
	self.playerHp = bar(playerArea, "HpBar", UDim2.fromScale(0.5, 0.63), UDim2.fromScale(0.95, 0.1), COLORS.hp)
	self.playerBlock = label({ Name = "Block", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.75),
		Size = UDim2.fromScale(0.95, 0.1), TextColor3 = COLORS.block, Parent = playerArea })
	self.playerStatuses = label({ Name = "Statuses", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.87),
		Size = UDim2.fromScale(1, 0.1), TextColor3 = COLORS.gold, Parent = playerArea })

	-- RAM orb, piles, end turn
	self.ramOrb = make("Frame", { Name = "RamOrb", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.07, 0.66),
		Size = UDim2.fromScale(0.1, 0.14), BackgroundColor3 = Color3.fromRGB(10, 40, 30), Parent = root },
		{ make("UICorner", { CornerRadius = UDim.new(1, 0) }), make("UIAspectRatioConstraint", { AspectRatio = 1 }), stroke(COLORS.ram, 3) })
	self.ramText = label({ Name = "Value", Text = "3/3", Size = UDim2.fromScale(0.8, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42), TextColor3 = COLORS.ram, Parent = self.ramOrb })
	label({ Name = "Caption", Text = "RAM", Size = UDim2.fromScale(0.6, 0.22), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.75), TextColor3 = COLORS.ram, Parent = self.ramOrb })

	self.drawPile = label({ Name = "DrawPile", Text = "DECK 0", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.07, 0.92),
		Size = UDim2.fromScale(0.11, 0.06), BackgroundTransparency = 0.2, BackgroundColor3 = COLORS.panel, Parent = root }, { corner(6) })
	self.discardPile = label({ Name = "DiscardPile", Text = "USED 0", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.93, 0.92),
		Size = UDim2.fromScale(0.11, 0.06), BackgroundTransparency = 0.2, BackgroundColor3 = COLORS.panel, Parent = root }, { corner(6) })

	self.endTurnButton = make("TextButton", { Name = "EndTurnButton", Text = "END TURN (E)", Font = Enum.Font.Arcade, TextScaled = true,
		TextColor3 = COLORS.background, BackgroundColor3 = COLORS.gold, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.92, 0.66), Size = UDim2.fromScale(0.13, 0.09), Parent = root },
		{ corner(8), make("UIPadding", { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0),
			PaddingTop = UDim.new(0.15, 0), PaddingBottom = UDim.new(0.15, 0) }) })
	local function endTurn()
		if self.snapshot and self.snapshot.phase == "PlayerTurn" then
			self:clearSelection()
			self.callbacks.endTurn()
		end
	end
	onPress(self.endTurnButton, endTurn)
	-- Keyboard shortcut on PC: E ends the turn.
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.E then
			endTurn()
		end
	end)

	self.hint = label({ Name = "Hint", Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromScale(0.5, 0.05), TextColor3 = COLORS.dim, Parent = root })
	self.banner = label({ Name = "Banner", Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.fromScale(0.5, 0.08), TextColor3 = COLORS.gold, TextTransparency = 1, TextStrokeTransparency = 1, Parent = root })

	-- HAND
	self.hand = make("Frame", { Name = "Hand", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.99),
		Size = UDim2.fromScale(0.7, 0.36), BackgroundTransparency = 1, Parent = root })
	-- Re-fan the hand whenever the screen size changes (rotating a phone, resizing the window).
	-- Right after the ScreenGui is created its sizes can still be a default, so also re-fan a
	-- moment after every render (see render()).
	self.hand:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:layoutHand(true)
	end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		task.defer(function()
			self:layoutHand(true)
		end)
	end)

	-- TOOLTIP
	self.tooltip = make("Frame", { Name = "Tooltip", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromScale(0.26, 0.16),
		BackgroundColor3 = Color3.fromRGB(8, 6, 16), BackgroundTransparency = 0.05, ZIndex = 60, Parent = root },
		{ corner(6), stroke(COLORS.dim, 1), make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }) })
	self.tooltipText = label({ Name = "Text", Size = UDim2.fromScale(1, 1), Text = "", Font = Enum.Font.Code, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 61, Parent = self.tooltip },
		{ make("UITextSizeConstraint", { MaxTextSize = 18 }) })

	-- END SCREEN
	self.endScreen = make("Frame", { Name = "EndScreen", Visible = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 80, Parent = gui })
	self.endTitle = label({ Name = "Title", Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.6, 0.15), ZIndex = 81, Parent = self.endScreen })
	self.againButton = make("TextButton", { Name = "PlayAgainButton", Text = "PLAY AGAIN", Font = Enum.Font.Arcade, TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.2, 0.08),
		BackgroundColor3 = COLORS.ram, TextColor3 = COLORS.background, ZIndex = 81, Parent = self.endScreen }, { corner(8) })
	onPress(self.againButton, function()
		self.endScreen.Visible = false
		self.callbacks.startCombat()
	end)

	self:connectDragInput()
	return self
end

-- RENDER ---------------------------------------------------------------------------------------

local function statusText(statuses): string
	local parts = {}
	for _, status in statuses do
		table.insert(parts, `{status.name} {status.amount}`)
	end
	return table.concat(parts, "  ")
end

local function setBar(barFrame, value: number, maxValue: number)
	local fill = barFrame.Fill
	Feel.tween(fill, 0.3, { Size = UDim2.fromScale(math.clamp(value / math.max(maxValue, 1), 0, 1), 1) })
	barFrame.Text.Text = `{value}/{maxValue}`
end

function CombatUI:fighterFrame(uid: number): GuiObject
	return if uid == 0 then self.playerSprite else self.enemyButton
end

function CombatUI:render(snapshot, events)
	local previous = self.snapshot
	self.snapshot = snapshot
	self.gui.Enabled = true

	local player = snapshot.player
	setBar(self.playerHp, player.hp, player.maxHp)
	self.playerBlock.Text = if player.block > 0 then `🛡 {player.block}` else ""
	self.playerStatuses.Text = statusText(player.statuses)
	self.ramText.Text = `{player.ram}/{player.maxRam}`
	self.drawPile.Text = `DECK {snapshot.drawCount}`
	self.discardPile.Text = `USED {snapshot.discardCount}`
	self.turnLabel.Text = `TURN {snapshot.turn}`

	local enemy = snapshot.enemies[1]
	if enemy then
		self.enemyName.Text = string.upper(enemy.name)
		setBar(self.enemyHp, enemy.hp, enemy.maxHp)
		self.enemyBlock.Text = if enemy.block > 0 then `🛡 {enemy.block}` else ""
		self.enemyStatuses.Text = if enemy.hp > 0 then statusText(enemy.statuses) else ""
		self.enemyBlock.Text = if enemy.hp > 0 then self.enemyBlock.Text else ""
		self.enemyButton.Visible = enemy.hp > 0
		local intent = enemy.intent
		if intent and enemy.hp > 0 then
			local icon = INTENT_ICONS[intent.kind] or "?"
			if intent.damage then
				local hits = if intent.hits and intent.hits > 1 then `x{intent.hits}` else ""
				self.intentLabel.Text = `{icon} {intent.damage}{hits}`
				self.intentLabel.TextColor3 = COLORS.hp
			else
				self.intentLabel.Text = `{icon} {string.upper(intent.kind)}`
				self.intentLabel.TextColor3 = if intent.kind == "Defend" then COLORS.block else COLORS.gold
			end
		else
			self.intentLabel.Text = ""
		end
	end

	self:playEvents(events or {})

	local enemyActed = false
	for _, event in events or {} do
		if event.type == "EnemyMove" then
			enemyActed = true
		end
	end
	-- Let the enemy's hit land before the new hand flies in.
	local over = snapshot.phase == "Won" or snapshot.phase == "Lost"
	if over then
		self:renderHand({}, events) -- fight is over: the hand goes away
	elseif enemyActed and previous then
		self:renderHand({}, nil)
		task.delay(0.7, function()
			if self.snapshot == snapshot then
				self:renderHand(snapshot.hand, events)
			end
		end)
	else
		self:renderHand(snapshot.hand, events)
	end

	if snapshot.phase == "Won" or snapshot.phase == "Lost" then
		task.delay(0.9, function()
			if self.snapshot ~= snapshot then
				return
			end
			self.endTitle.Text = if snapshot.phase == "Won" then "THREAT DELETED" else "BYTE CRASHED"
			-- Winning keeps your (glitched) deck for the next fight; losing starts a new run.
			self.againButton.Text = if snapshot.phase == "Won" then "NEXT FIGHT" else "NEW RUN"
			self.endTitle.TextColor3 = if snapshot.phase == "Won" then COLORS.ram else COLORS.hp
			self.endScreen.Visible = true
		end)
		self.hint.Text = ""
	elseif snapshot.phase == "PlayerTurn" then
		self.endScreen.Visible = false
		if not self.selectedUid then
			self.hint.Text = "Drag a card onto the enemy, or tap it"
		end
	end
	self.endTurnButton.AutoButtonColor = snapshot.phase == "PlayerTurn"
	self.endTurnButton.BackgroundTransparency = if snapshot.phase == "PlayerTurn" then 0 else 0.6
end

function CombatUI:playEvents(events)
	for _, event in events do
		if event.type == "Damage" then
			local target = self:fighterFrame(event.target)
			if event.amount > 0 then
				Feel.floatText(self.root, target, `-{event.amount}`, COLORS.hp, event.amount >= 10)
				Feel.flash(target, COLORS.hp)
				Feel.addTrauma(if event.amount >= 10 then 0.6 else 0.25)
			end
			if event.blocked > 0 then
				Feel.floatText(self.root, target, `🛡{event.blocked}`, COLORS.block)
			end
		elseif event.type == "Heal" then
			Feel.floatText(self.root, self:fighterFrame(event.target), `+{event.amount}`, COLORS.ram)
		elseif event.type == "Glitch" then
			task.delay(0.25, function()
				Feel.glitchBurst(self.root, `{string.upper(event.name)} GLITCHED: {string.upper(event.mutation)}`,
					COLORS[event.mutation] or COLORS.text)
				Feel.flash(self.discardPile, COLORS[event.mutation])
				Feel.addTrauma(0.35)
			end)
		elseif event.type == "Block" then
			Feel.floatText(self.root, self:fighterFrame(event.target), `+{event.amount} 🛡`, COLORS.block)
		elseif event.type == "Status" then
			local status = Statuses[event.status]
			Feel.floatText(self.root, self:fighterFrame(event.target), `{status and status.name or event.status} {event.amount}`, COLORS.gold)
		elseif event.type == "EnemyMove" then
			self:showBanner(string.upper(event.name))
		elseif event.type == "TurnStart" and event.turn > 1 then
			task.delay(0.6, function()
				self:showBanner("YOUR TURN")
			end)
		elseif event.type == "CardPlayed" then
			self.lastPlayedUid = event.uid
		end
	end
end

function CombatUI:showBanner(text: string)
	self.banner.Text = text
	self.banner.TextTransparency = 0
	self.banner.TextStrokeTransparency = 0.2
	Feel.tween(self.banner, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

function CombatUI:showError(reason: string)
	self.hint.Text = ERROR_TEXT[reason] or reason
	self.hint.TextColor3 = COLORS.hp
	if reason == "not_enough_ram" then
		Feel.flash(self.ramOrb, COLORS.hp)
	end
	task.delay(1.2, function()
		self.hint.TextColor3 = COLORS.dim
	end)
end

-- CARDS -----------------------------------------------------------------------------------------

function CombatUI:pileCenter(pile: GuiObject): Vector2
	return pile.AbsolutePosition + pile.AbsoluteSize / 2 - self.hand.AbsolutePosition
end

function CombatUI:makeCard(data)
	local typeColor = COLORS[data.type] or COLORS.Skill
	-- A Frame, not a TextButton: a button that is pressed and then destroyed mid-press (cards fly
	-- away when played) can leave Roblox's button press state stuck and block other buttons.
	local card = make("Frame", { Name = "Card_" .. data.uid, Active = true, AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = COLORS.panel, Parent = self.hand },
		{ corner(8), stroke(typeColor, 3), make("UIScale", { Scale = 1 }) })
	label({ Name = "Cost", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.1, 0.07), Size = UDim2.fromScale(0.3, 0.2),
		BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(10, 40, 30), TextColor3 = COLORS.ram, ZIndex = 3, Parent = card },
		{ make("UICorner", { CornerRadius = UDim.new(1, 0) }), make("UIAspectRatioConstraint", { AspectRatio = 1 }), stroke(COLORS.ram, 2) })
	label({ Name = "CardName", Position = UDim2.fromScale(0.08, 0.1), Size = UDim2.fromScale(0.84, 0.14), ZIndex = 2, Parent = card },
		{ make("UITextSizeConstraint", { MaxTextSize = 22 }) })
	make("Frame", { Name = "Art", Position = UDim2.fromScale(0.08, 0.27), Size = UDim2.fromScale(0.84, 0.3),
		BackgroundColor3 = typeColor, BackgroundTransparency = 0.6, ZIndex = 2, Parent = card }, { corner(4),
		label({ Name = "TypeLabel", Size = UDim2.fromScale(1, 1), Text = string.upper(data.type), TextTransparency = 0.3, ZIndex = 3 }) })
	label({ Name = "Description", Position = UDim2.fromScale(0.08, 0.59), Size = UDim2.fromScale(0.84, 0.31), Font = Enum.Font.Code,
		TextWrapped = true, ZIndex = 2, Parent = card }, { make("UITextSizeConstraint", { MaxTextSize = 18 }) })
	label({ Name = "Mutation", Position = UDim2.fromScale(0.05, 0.9), Size = UDim2.fromScale(0.9, 0.08), Text = "", ZIndex = 3, Parent = card })

	card.MouseEnter:Connect(function()
		self.hoverUid = data.uid
		self:layoutHand(false)
	end)
	card.MouseLeave:Connect(function()
		if self.hoverUid == data.uid then
			self.hoverUid = nil
			self:layoutHand(false)
		end
	end)
	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self:beginPointer(card, input)
		end
	end)
	return card
end

function CombatUI:updateCard(card, data)
	card:SetAttribute("Uid", data.uid)
	card.Cost.Text = tostring(data.cost)
	card.CardName.Text = data.name
	card.Description.Text = data.description
	card.Mutation.Text = if data.mutation then string.upper(data.mutation) else ""
	card.Mutation.TextColor3 = COLORS[data.mutation or ""] or COLORS.text
	local border = card:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color = if data.mutation then COLORS[data.mutation] else (COLORS[data.type] or COLORS.Skill)
	end
	card.BackgroundColor3 = if data.playable then COLORS.panel else Color3.fromRGB(30, 28, 36)
	card.Cost.TextColor3 = if data.playable then COLORS.ram else COLORS.hp
end

function CombatUI:renderHand(hand, events)
	self.handData = {}
	local keep = {}
	for index, data in hand do
		self.handData[data.uid] = data
		keep[data.uid] = index
	end

	-- Cards that left the hand fly to the discard pile (the played one pops up first).
	for uid, card in self.cards do
		if not keep[uid] then
			self.cards[uid] = nil
			if self.selectedUid == uid then
				self:clearSelection()
			end
			local target = self:pileCenter(self.discardPile)
			local scale = card:FindFirstChildOfClass("UIScale")
			local function flyToDiscard()
				Feel.tween(card, 0.3, { Position = UDim2.fromOffset(target.X, target.Y), Rotation = 30 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				if scale then
					Feel.tween(scale, 0.3, { Scale = 0.2 })
				end
				task.delay(0.32, function()
					card:Destroy()
				end)
			end
			if uid == self.lastPlayedUid then
				-- the played card pops up to the middle first, then goes to the discard pile
				Feel.tween(card, 0.15, { Position = UDim2.fromOffset(self.hand.AbsoluteSize.X / 2, -self.hand.AbsoluteSize.Y * 0.4), Rotation = 0 })
				task.delay(0.18, flyToDiscard)
			else
				flyToDiscard()
			end
		end
	end

	-- New cards come from the draw pile.
	local fromDeck = self:pileCenter(self.drawPile)
	for _, data in hand do
		local card = self.cards[data.uid]
		if not card then
			card = self:makeCard(data)
			card.Position = UDim2.fromOffset(fromDeck.X, fromDeck.Y)
			card.Rotation = -30
			self.cards[data.uid] = card
		end
		self:updateCard(card, data)
	end
	self.handOrder = {}
	for _, data in hand do
		table.insert(self.handOrder, data.uid)
	end
	self:layoutHand(false)
	task.delay(0.1, function()
		self:layoutHand(false)
	end)
end

-- Fan the cards in an arc. Hovered/selected card lifts and straightens.
function CombatUI:layoutHand(instant: boolean)
	local order = self.handOrder or {}
	local count = #order
	if count == 0 then
		return
	end
	local size = self.hand.AbsoluteSize
	local cardHeight = math.min(size.Y * 0.9, size.X * 0.3)
	local cardWidth = cardHeight * 0.72
	local spacing = math.min(cardWidth * 1.02, (size.X - cardWidth) / math.max(count - 1, 1))
	local mid = (count + 1) / 2
	for index, uid in order do
		local card = self.cards[uid]
		if card and not (self.drag and self.drag.uid == uid and self.drag.moving) then
			local offset = index - mid
			local lifted = uid == self.hoverUid or uid == self.selectedUid
			local x = size.X / 2 + offset * spacing
			local y = size.Y - cardHeight / 2 - 4 + math.abs(offset) ^ 2 * 3
			local rotation = offset * 4
			if lifted then
				y -= cardHeight * 0.22
				rotation = 0
			end
			card.Size = UDim2.fromOffset(cardWidth, cardHeight)
			card.ZIndex = if lifted then 20 else 10 + index
			for _, child in card:GetDescendants() do
				if child:IsA("GuiObject") then
					child.ZIndex = card.ZIndex + 1
				end
			end
			local scale = card:FindFirstChildOfClass("UIScale")
			if scale then
				Feel.tween(scale, 0.12, { Scale = if lifted then 1.12 else 1 })
			end
			local goal = { Position = UDim2.fromOffset(x, y), Rotation = rotation }
			if instant then
				card.Position = goal.Position
				card.Rotation = goal.Rotation
			else
				Feel.tween(card, 0.2, goal, Enum.EasingStyle.Back)
			end
		end
	end
	self:updateTooltip()
end

function CombatUI:updateTooltip()
	local uid = self.selectedUid or self.hoverUid
	local data = uid and self.handData and self.handData[uid]
	local card = uid and self.cards[uid]
	if not data or not card or #data.keywords == 0 then
		self.tooltip.Visible = false
		return
	end
	local lines = {}
	for _, keyword in data.keywords do
		table.insert(lines, KEYWORD_TEXT[keyword] or keyword)
	end
	self.tooltipText.Text = table.concat(lines, "\n")
	local top = card.AbsolutePosition - self.root.AbsolutePosition
	self.tooltip.Position = UDim2.fromOffset(top.X + card.AbsoluteSize.X / 2, top.Y - card.AbsoluteSize.Y * 0.3)
	self.tooltip.Visible = true
end

-- INPUT -----------------------------------------------------------------------------------------

function CombatUI:clearSelection()
	self.selectedUid = nil
	self.enemyStroke.Thickness = 3
	self.hint.Text = ""
	self:layoutHand(false)
end

function CombatUI:select(uid: number)
	self.selectedUid = uid
	local data = self.handData[uid]
	if data.target == "Enemy" then
		self.enemyStroke.Thickness = 6
		self.hint.Text = "Tap the enemy to play " .. data.name
	else
		self.hint.Text = "Tap " .. data.name .. " again to play it"
	end
	self:layoutHand(false)
end

function CombatUI:tryPlay(uid: number, targetUid: number?)
	local data = self.handData and self.handData[uid]
	if not data or not self.snapshot or self.snapshot.phase ~= "PlayerTurn" then
		return
	end
	if not data.playable then
		self:clearSelection()
		self:showError("not_enough_ram")
		return
	end
	self:clearSelection()
	self.callbacks.playCard(uid, targetUid)
end

function CombatUI:onCardTapped(uid: number)
	local data = self.handData and self.handData[uid]
	if not data then
		return
	end
	if self.selectedUid == uid then
		if data.target ~= "Enemy" then
			self:tryPlay(uid, nil)
		else
			self:clearSelection()
		end
	else
		self:select(uid)
	end
end

function CombatUI:onEnemyTapped()
	local uid = self.selectedUid
	local data = uid and self.handData[uid]
	local enemy = self.snapshot and self.snapshot.enemies[1]
	if data and enemy then
		self:tryPlay(uid, if data.target == "Enemy" then enemy.uid else nil)
	end
end

local DRAG_START_PIXELS = 12

function CombatUI:beginPointer(card, input)
	local uid = card:GetAttribute("Uid")
	if not uid or self.drag then
		return
	end
	self.drag = { uid = uid, card = card, start = Vector2.new(input.Position.X, input.Position.Y), moving = false }
end

local function inside(gui: GuiObject, point: Vector2): boolean
	local position, size = gui.AbsolutePosition, gui.AbsoluteSize
	return point.X >= position.X and point.X <= position.X + size.X and point.Y >= position.Y and point.Y <= position.Y + size.Y
end

function CombatUI:connectDragInput()
	UserInputService.InputChanged:Connect(function(input)
		local drag = self.drag
		if not drag then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		if not drag.moving and (point - drag.start).Magnitude > DRAG_START_PIXELS then
			drag.moving = true
			self.selectedUid = drag.uid
			self.hint.Text = "Drop it on the enemy"
			self:layoutHand(false)
		end
		if drag.moving and drag.card.Parent then
			local localPoint = point - self.hand.AbsolutePosition
			drag.card.Position = UDim2.fromOffset(localPoint.X, localPoint.Y)
			drag.card.Rotation = 0
			local data = self.handData[drag.uid]
			local overEnemy = inside(self.enemyArea, point)
			self.enemyStroke.Thickness = if data and data.target == "Enemy" and overEnemy then 8 else 3
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		local drag = self.drag
		if not drag then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		self.drag = nil
		if not drag.moving then
			self:onCardTapped(drag.uid)
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		local data = self.handData[drag.uid]
		local enemy = self.snapshot and self.snapshot.enemies[1]
		self.enemyStroke.Thickness = 3
		if data and data.target == "Enemy" and enemy and inside(self.enemyArea, point) then
			self:tryPlay(drag.uid, enemy.uid)
		elseif data and data.target ~= "Enemy" and point.Y < self.hand.AbsolutePosition.Y then
			self:tryPlay(drag.uid, nil)
		else
			self:clearSelection() -- dropped somewhere else: the card goes back to the hand
		end
	end)
end

return CombatUI
