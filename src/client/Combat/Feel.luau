-- Feel (ModuleScript)
-- Small "juice" helpers (game-feel skill): eased tweens, floating damage numbers,
-- trauma-based screen shake and a hit flash. Purely visual: nothing here affects the fight.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Feel = {}

function Feel.tween(instance: Instance, seconds: number, props, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tween:Play()
	return tween
end

-- A number that pops up over a GuiObject, rises and fades.
function Feel.floatText(layer: GuiObject, anchor: GuiObject, text: string, color: Color3, big: boolean?)
	local label = Instance.new("TextLabel")
	label.Name = "FloatText"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(160, if big then 64 else 44)
	local center = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 - layer.AbsolutePosition
	local jitter = math.random(-30, 30)
	label.Position = UDim2.fromOffset(center.X + jitter, center.Y)
	label.Font = Enum.Font.Arcade
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.ZIndex = 50
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = label
	label.Parent = layer

	Feel.tween(scale, 0.18, { Scale = 1.15 }, Enum.EasingStyle.Back)
	task.delay(0.18, function()
		Feel.tween(scale, 0.12, { Scale = 1 })
	end)
	Feel.tween(label, 0.9, { Position = label.Position - UDim2.fromOffset(0, 70) }, Enum.EasingStyle.Quad)
	task.delay(0.55, function()
		Feel.tween(label, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(1, function()
		label:Destroy()
	end)
end

-- Quick white-then-back flash on a hit.
function Feel.flash(frame: GuiObject, color: Color3?)
	local original = frame.BackgroundColor3
	frame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	Feel.tween(frame, 0.25, { BackgroundColor3 = original })
end

-- Trauma-based shake: shake = trauma^2, trauma decays over time, so small hits barely move
-- the screen and big hits really kick. Moves one root frame, never the camera.
local shakeTarget: GuiObject? = nil
local basePosition: UDim2? = nil
local trauma = 0
local seed = math.random() * 1000

function Feel.setShakeTarget(frame: GuiObject)
	shakeTarget = frame
	basePosition = frame.Position
end

function Feel.addTrauma(amount: number)
	trauma = math.min(1, trauma + amount)
end

RunService.RenderStepped:Connect(function(dt)
	if not shakeTarget or not basePosition then
		return
	end
	if trauma <= 0 then
		shakeTarget.Position = basePosition
		return
	end
	trauma = math.max(0, trauma - dt * 1.6)
	local shake = trauma * trauma
	local t = os.clock() * 25
	local maxOffset = 22
	local x = math.noise(seed, t) * maxOffset * shake * 2
	local y = math.noise(seed + 50, t) * maxOffset * shake * 2
	shakeTarget.Position = basePosition + UDim2.fromOffset(x, y)
end)

return Feel
