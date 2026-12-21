-- Prices live on the wall. Keep the coin total visible while sweeping.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Format = require(script.Parent:WaitForChild("Format"))
local player = Players.LocalPlayer

-- Roblox's player list would cover the total, and one player doesn't need it.
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

local rgb = Color3.fromRGB
local DARK, CREAM = rgb(24, 22, 20), rgb(255, 240, 208)

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Parent = player:WaitForChild("PlayerGui")

local function round(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function label(parent: Instance, size: number, font: Enum.Font): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Font = font
	item.TextSize = size
	item.TextColor3 = CREAM
	item.Parent = parent
	return item
end

local list = Instance.new("Frame")
list.AnchorPoint = Vector2.new(1, 0)
list.Position = UDim2.new(1, -8, 0, 4)
list.Size = UDim2.fromOffset(146, 44)
list.BackgroundColor3 = DARK
list.BackgroundTransparency = 0.25
list.Parent = gui
round(list, UDim.new(0, 10))
local listScale = Instance.new("UIScale")
listScale.Parent = list

local function fit()
	local screen = gui.AbsoluteSize
	-- Phones get the smallest size that still reads; big screens get larger text.
	listScale.Scale = math.clamp(math.min(screen.X, screen.Y) / 600, 1, 1.5)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local icon = Instance.new("Frame")
icon.Position = UDim2.fromOffset(14, 9)
icon.Size = UDim2.fromOffset(26, 26)
icon.BackgroundColor3 = rgb(255, 205, 70)
icon.Parent = list
round(icon, UDim.new(1, 0))
local rim = Instance.new("UIStroke")
rim.Color = rgb(196, 132, 30)
rim.Thickness = 3
rim.Parent = icon
local amount = label(list, 34, Enum.Font.GothamBlack)
amount.AnchorPoint = Vector2.new(0, 0.5)
amount.Position = UDim2.fromOffset(50, 22)
amount.Size = UDim2.fromOffset(84, 36)
amount.TextScaled = true
amount.TextXAlignment = Enum.TextXAlignment.Left
local amountScale = Instance.new("UIScale")
amountScale.Parent = amount

local function cash(): number
	return tonumber(player:GetAttribute("Cash")) or 0
end

-- The total counts up quickly instead of jumping, and swells a little while it grows.
local shown, swell = 0, 0
RunService.PreRender:Connect(function(dt)
	local target = cash()
	if target > shown then
		shown = math.min(target, shown + math.max((target - shown) * dt * 14, dt * 20))
		swell = math.min(1, swell + dt * 12)
	else
		shown = target
		swell = math.max(0, swell - dt * 6)
	end
	amount.Text = Format.number(shown)
	amountScale.Scale = 1 + 0.12 * swell
end)
