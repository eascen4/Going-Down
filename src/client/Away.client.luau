-- Tells a returning player what the sweeper earned: a line, and the coins counting into the total.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Format = require(script.Parent:WaitForChild("Format"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer

local WAIT, COUNT, STAY, FADE = 0.8, 1.8, 3, 0.7

while player:GetAttribute("ResumeFloor") == nil do
	player:GetAttributeChangedSignal("ResumeFloor"):Wait()
end
local earned = tonumber(player:GetAttribute("Away")) or 0
if earned <= 0 then
	return
end
player:SetAttribute("AwayLeft", earned)

local gui = Instance.new("ScreenGui")
gui.Name = "Away"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Enabled = false
local lines = Instance.new("CanvasGroup")
lines.AnchorPoint = Vector2.new(0.5, 0)
lines.Position = UDim2.fromScale(0.5, 0.16)
lines.Size = UDim2.fromOffset(560, 116)
lines.BackgroundTransparency = 1
lines.GroupTransparency = 1
lines.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = lines
local function line(y: number, height: number, font: Enum.Font, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.Font = font
	label.TextSize = height - 10
	label.TextColor3 = color
	label.Parent = lines
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(24, 16, 10)
	stroke.Thickness = 2.5
	stroke.Parent = label
	return label
end
line(6, 40, Enum.Font.GothamBold, Color3.fromRGB(255, 240, 208)).Text = "It kept sweeping."
local amount = line(46, 60, Enum.Font.GothamBlack, Color3.fromRGB(255, 205, 70))
gui.Parent = player:WaitForChild("PlayerGui")
local function fit()
	local screen = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(screen.X, screen.Y) / 600, 0.75, 1.5)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- After the loading screen has lifted and the view is back with the player.
while player:GetAttribute("Loading") ~= false or player:GetAttribute("InScene") do
	player.AttributeChanged:Wait()
end
task.wait(WAIT)
gui.Enabled = true
local started, clinked = os.clock(), 0
while true do
	RunService.PreRender:Wait()
	local t = os.clock() - started
	local counted = math.clamp(t / COUNT, 0, 1)
	counted = 1 - (1 - counted) ^ 2
	local gone = math.clamp((t - COUNT - STAY) / FADE, 0, 1)
	player:SetAttribute("AwayLeft", math.round(earned * (1 - counted)))
	amount.Text = "+" .. Format.number(earned * counted)
	lines.GroupTransparency = math.max(1 - t / 0.35, gone)
	if t < COUNT and t - clinked > 0.13 then
		clinked = t
		Sounds.play("clink", 0.9 + 0.5 * counted + math.random() * 0.1, 0.9)
	end
	if gone == 1 then
		break
	end
end
gui:Destroy()
