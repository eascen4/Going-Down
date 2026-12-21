-- The loading screen: the elevator's floor dial, a bar and the logo. It hides the game until the
-- first view is lit, then fades. ReplicatedFirst scripts run before anything else arrives.
--
-- Whoever sets up the first view puts the camera in place and then sets "FirstViewReady" on the
-- local player. "Loading" on the local player is true until the screen starts to lift.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Progress = require(script.Parent:WaitForChild("Progress"))
local timings = Progress.timings

local player = Players.LocalPlayer
player:SetAttribute("Loading", true)
local playerGui = player:WaitForChild("PlayerGui")

local LOGO = "GOING DOWN" -- stands in until there is a drawn logo
local BELL = "rbxassetid://9114132512" -- the elevator's bell, as in Sounds

local rgb = Color3.fromRGB
local BLACK, INK = Color3.new(), rgb(51, 34, 15)
local BRASS, BRASS_DARK, CREAM = rgb(217, 173, 92), rgb(93, 63, 23), rgb(216, 184, 120)
local SERIF = "rbxasset://fonts/families/Merriweather.json"

local function screen(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ScreenInsets = insets
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	return gui
end

local function frame(parent: Instance, color: Color3, position: UDim2, size: UDim2): Frame
	local item = Instance.new("Frame")
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.Position = position
	item.Size = size
	item.Parent = parent
	return item
end

local function round(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function gradient(parent: Instance, from: Color3, to: Color3, kind: Enum.GradientType)
	local item = Instance.new("UIGradient")
	item.Color = ColorSequence.new(from, to)
	item.Type = kind
	item.Rotation = if kind == Enum.GradientType.Linear then 90 else 0
	item.Parent = parent
end

local function text(parent: Instance, words: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(SERIF, Enum.FontWeight.Bold)
	label.Text = words
	label.TextSize = size
	label.TextColor3 = color
	label.Parent = parent
	return label
end

-- The backdrop covers the whole screen; the rest keeps clear of notches and rounded corners.
local backdrop = screen("LoadingBackdrop", 1000, Enum.ScreenInsets.None)
local wall = frame(backdrop, Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
wall.Active = true -- taps don't reach the game underneath
local glow = Instance.new("UIGradient")
glow.Type = Enum.GradientType.Radial
-- The middle steps soften the edge of the glow.
glow.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(58, 36, 16)),
	ColorSequenceKeypoint.new(0.45, rgb(30, 19, 10)),
	ColorSequenceKeypoint.new(0.8, rgb(7, 5, 3)),
	ColorSequenceKeypoint.new(1, BLACK),
})
glow.Parent = wall
local content = screen("LoadingScreen", 1001, Enum.ScreenInsets.DeviceSafeInsets)

-- The dial, drawn 300 wide and scaled to the screen. Its pivot is the middle of the bottom edge.
local dial = frame(content, BLACK, UDim2.fromScale(0.5, 0.42), UDim2.fromOffset(320, 176))
dial.BackgroundTransparency = 1
local dialScale = Instance.new("UIScale")
dialScale.Parent = dial
local HALF, PIVOT = 160, 154
-- A clipping frame shows only the top half of each full circle.
local top = frame(dial, BLACK, UDim2.fromOffset(HALF, PIVOT / 2), UDim2.fromOffset(320, PIVOT))
top.BackgroundTransparency = 1
top.ClipsDescendants = true
local function circle(radius: number): Frame
	local disc = frame(
		top,
		Color3.new(1, 1, 1),
		UDim2.fromOffset(HALF, PIVOT),
		UDim2.fromOffset(radius * 2, radius * 2)
	)
	round(disc, UDim.new(1, 0))
	return disc
end
gradient(circle(144), BRASS, BRASS_DARK, Enum.GradientType.Linear)
circle(134).BackgroundColor3 = INK
gradient(circle(131), rgb(236, 219, 178), rgb(158, 132, 86), Enum.GradientType.Radial)

-- A place on the dial, turned clockwise from straight up.
local function around(degrees: number, radius: number): UDim2
	local turn = math.rad(degrees)
	return UDim2.fromOffset(HALF + radius * math.sin(turn), PIVOT - radius * math.cos(turn))
end
local function floorAngle(place: number): number
	return -75 + place * 30
end
for index, floor in { "5", "4", "3", "2", "L", "B" } do
	local angle = floorAngle(index - 1)
	frame(top, INK, around(angle, 122), UDim2.fromOffset(3, 13)).Rotation = angle
	local name = text(top, floor, 21, INK)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = around(angle, 101)
	name.Size = UDim2.fromOffset(30, 30)
end
for ray = 0, 13 do
	local angle = -83 + ray * 12.8
	frame(top, rgb(141, 101, 41), around(angle, 35), UDim2.fromOffset(2, 22)).Rotation = angle
end
-- The needle's frame is centered on the pivot, so turning the frame swings the needle.
local needle = frame(dial, BLACK, UDim2.fromOffset(HALF, PIVOT), UDim2.fromOffset(4, 176))
needle.BackgroundTransparency = 1
frame(needle, rgb(163, 36, 27), UDim2.fromScale(0.5, 0.25), UDim2.fromScale(1, 0.5))
local base = Color3.new(1, 1, 1)
local step = frame(dial, base, UDim2.fromOffset(HALF, PIVOT + 5), UDim2.fromOffset(300, 14))
gradient(step, BRASS, BRASS_DARK, Enum.GradientType.Linear)
local hub = frame(dial, base, UDim2.fromOffset(HALF, PIVOT), UDim2.fromOffset(22, 22))
round(hub, UDim.new(1, 0))
gradient(hub, BRASS, BRASS_DARK, Enum.GradientType.Linear)

-- The bar along the bottom, with the logo in the corner above its right end.
local bar = frame(content, rgb(30, 21, 12), UDim2.new(0.5, 0, 1, -30), UDim2.new(1, -56, 0, 12))
round(bar, UDim.new(1, 0))
local edge = Instance.new("UIStroke")
edge.Color = rgb(141, 101, 41)
edge.Thickness = 2
edge.Parent = bar
local fill = frame(bar, base, UDim2.fromScale(0, 0.5), UDim2.fromScale(0, 1))
fill.AnchorPoint = Vector2.new(0, 0.5)
round(fill, UDim.new(1, 0))
gradient(fill, rgb(255, 208, 120), rgb(176, 120, 44), Enum.GradientType.Linear)
local logo = text(content, LOGO, 26, CREAM)
logo.AnchorPoint = Vector2.new(1, 1)
logo.Position = UDim2.new(1, -28, 1, -48)
logo.Size = UDim2.fromOffset(300, 34)
logo.TextXAlignment = Enum.TextXAlignment.Right

local function fit()
	local size = content.AbsoluteSize
	dialScale.Scale = math.clamp(math.min(size.X / 400, size.Y / 330), 0.6, 2.6)
	logo.TextSize = math.clamp(math.min(size.X, size.Y) / 16, 22, 46)
end
content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local function draw(share: number)
	fill.Size = UDim2.fromScale(share, 1)
	fill.Visible = share > 0.01
	needle.Rotation = floorAngle(Progress.needle(share))
	local dim = 0.5 - 0.5 * math.cos(os.clock() * 2 * math.pi / timings.blinkSeconds)
	logo.TextTransparency = 0.75 * dim
end
draw(0)
ReplicatedFirst:RemoveDefaultLoadingScreen()

local bell = Instance.new("AudioPlayer")
bell.Asset = BELL
bell.Volume = 0.5
local speakers = Instance.new("AudioDeviceOutput")
speakers.Parent = bell
local wire = Instance.new("Wire")
wire.SourceInstance, wire.TargetInstance = bell, speakers
wire.Parent = bell
bell.Parent = SoundService

-- Keep the character still while nobody can see it.
local held: BasePart? = nil
local function hold(character: Model)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	-- Let it land first, so it doesn't drop into view later.
	task.wait(0.5)
	if player:GetAttribute("Loading") then
		held = root
		root.Anchored = true
	end
end
local arrivals = player.CharacterAdded:Connect(hold)
if player.Character then
	task.spawn(hold, player.Character)
end

local progress = Progress.new()
while not progress.done do
	local dt = RunService.PreRender:Wait()
	progress:step(dt, {
		arrived = player:GetAttribute("ResumeFloor") ~= nil
			and game:IsLoaded()
			and player.Presence == Enum.PlayerPresence.Connected,
		inView = player:GetAttribute("FirstViewReady") == true,
	})
	draw(progress.share)
end

-- The needle has reached L: ring, rest, go black, and open on the first view.
bell:Play()
local blinking = RunService.PreRender:Connect(function()
	draw(1)
end)
task.wait(timings.restSeconds)
local curtains = screen("LoadingCurtain", 1002, Enum.ScreenInsets.None)
local curtain = frame(curtains, BLACK, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
curtain.BackgroundTransparency = 1
local function fade(seconds: number, transparency: number)
	local tween = TweenService:Create(
		curtain,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine),
		{ BackgroundTransparency = transparency }
	)
	tween:Play()
	tween.Completed:Wait()
end
fade(timings.blackSeconds, 0)
blinking:Disconnect()
content:Destroy()
backdrop:Destroy()
arrivals:Disconnect()
if held then
	held.Anchored = false
end
player:SetAttribute("Loading", false)
fade(timings.revealSeconds, 1)
curtains:Destroy()
task.wait(4)
bell:Destroy()
