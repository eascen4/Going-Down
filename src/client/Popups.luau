-- Numbers that jump out of what you collect, each with a burst of sparks. A fixed set, reused, so a
-- big sweep can't flood a phone.
local TweenService = game:GetService("TweenService")
local rgb = Color3.fromRGB
local GOLD = rgb(255, 236, 130)

local Popups = {}

local sparkle = Instance.new("ParticleEmitter")
sparkle.Color = ColorSequence.new(GOLD)
sparkle.LightEmission = 1
sparkle.LightInfluence = 0
sparkle.Size = NumberSequence.new(0.35, 0)
sparkle.Lifetime = NumberRange.new(0.5, 0.9)
sparkle.Speed = NumberRange.new(1, 3)
sparkle.SpreadAngle = Vector2.new(180, 180)
sparkle.Rate = 9
Popups.sparkle = sparkle

local folder = Instance.new("Folder")
folder.Name = "Popups"
folder.Parent = workspace

type Popup = {
	part: Part,
	gui: BillboardGui,
	label: TextLabel,
	stroke: UIStroke,
	scale: UIScale,
	spray: ParticleEmitter,
}
local popups: { Popup } = {}
for _ = 1, 18 do
	local part = Instance.new("Part")
	part.Size = Vector3.one * 0.1
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Parent = folder
	local spray = sparkle:Clone()
	spray.Enabled = false
	spray.Drag = 5
	spray.Lifetime = NumberRange.new(0.25, 0.5)
	spray.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 60)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = rgb(60, 28, 8)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	table.insert(popups, {
		part = part,
		gui = gui,
		label = label,
		stroke = stroke,
		scale = scale,
		spray = spray,
	})
end
local nextPopup = 0

function Popups.show(at: Vector3, text: string, big: boolean)
	nextPopup = nextPopup % #popups + 1
	local popup = popups[nextPopup]
	popup.part.Position = at
	popup.label.Text = text
	popup.label.TextSize = if big then 36 else 26
	popup.label.TextColor3 = if big then rgb(255, 214, 64) else rgb(255, 244, 205)
	popup.label.TextTransparency = 0
	popup.stroke.Transparency = 0
	popup.gui.StudsOffsetWorldSpace = Vector3.new(math.random() - 0.5, 0, 0)
	popup.gui.Enabled = true
	popup.scale.Scale = 0.3

	local seconds = if big then 1.3 else 0.7
	local out = Enum.EasingDirection.Out
	local grow = TweenInfo.new(0.22, Enum.EasingStyle.Back, out)
	local rise = TweenInfo.new(seconds, Enum.EasingStyle.Quad, out)
	local fade =
		TweenInfo.new(seconds * 0.45, Enum.EasingStyle.Linear, out, 0, false, seconds * 0.55)
	local height = Vector3.new(0, if big then 4 else 2.6, 0)
	TweenService:Create(popup.scale, grow, { Scale = 1 }):Play()
	TweenService:Create(popup.gui, rise, { StudsOffsetWorldSpace = height }):Play()
	TweenService:Create(popup.label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(popup.stroke, fade, { Transparency = 1 }):Play()

	popup.spray.Size = NumberSequence.new(if big then 0.7 else 0.32, 0)
	popup.spray.Speed = if big then NumberRange.new(10, 24) else NumberRange.new(6, 13)
	popup.spray:Emit(if big then 45 else 8)
end

-- What you collect ends in a few sparks at your chest; a golden coin also in a ring of light.
local chest = Instance.new("Part")
chest.Size = Vector3.one * 0.1
chest.Transparency = 1
chest.Anchored = true
chest.CanCollide, chest.CanTouch, chest.CanQuery = false, false, false
chest.Parent = folder
local arrival = sparkle:Clone()
arrival.Enabled = false
arrival.Drag = 6
arrival.Parent = chest
local ringGui = Instance.new("BillboardGui")
ringGui.LightInfluence = 0
ringGui.Enabled = false
ringGui.Parent = chest
local ring = Instance.new("Frame")
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.fromScale(0.9, 0.9)
ring.BackgroundTransparency = 1
ring.Parent = ringGui
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = ring
local glow = Instance.new("UIStroke")
glow.Thickness = 4
glow.Color = GOLD
glow.Parent = ring

function Popups.arrive(at: Vector3, golden: boolean)
	chest.Position = at
	arrival.Size = NumberSequence.new(if golden then 0.6 else 0.3, 0)
	arrival.Lifetime = if golden then NumberRange.new(0.35, 0.5) else NumberRange.new(0.15, 0.2)
	arrival.Speed = if golden then NumberRange.new(9, 14) else NumberRange.new(7, 11)
	arrival:Emit(if golden then 16 else 4)
	if golden then
		ringGui.Enabled = true
		ringGui.Size = UDim2.fromScale(0.5, 0.5)
		glow.Transparency = 0.2
		local spread = TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
		TweenService:Create(ringGui, spread, { Size = UDim2.fromScale(5.6, 5.6) }):Play()
		TweenService:Create(glow, TweenInfo.new(0.5), { Transparency = 1 }):Play()
	end
end

return Popups
