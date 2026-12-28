-- Prices live on the wall. Keep the coin total visible while sweeping.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Format = require(script.Parent:WaitForChild("Format"))
local Token = require(script.Parent:WaitForChild("Token"))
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

local scales: { UIScale } = {}
local function fit()
	local screen = gui.AbsoluteSize
	-- Phones get the smallest size that still reads; big screens get larger text.
	local scale = math.clamp(math.min(screen.X, screen.Y) / 600, 1, 1.5)
	for row, item in scales do
		item.Scale = scale
		local list = item.Parent :: Frame
		list.Position = UDim2.new(1, -8, 0, 4 + (math.min(row, 2) - 1) * 50 * scale)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

local function rim(parent: Instance)
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(196, 132, 30)
	stroke.Thickness = 3
	stroke.Parent = parent
end

-- One total with its picture. It counts up quickly instead of jumping, and swells a little while
-- it grows.
local function counter(attribute: string, draw: (Frame) -> ()): Frame
	local list = Instance.new("Frame")
	list.Name = attribute
	list.AnchorPoint = Vector2.new(1, 0)
	list.Size = UDim2.fromOffset(146, 44)
	list.BackgroundColor3 = DARK
	list.BackgroundTransparency = 0.25
	list.Parent = gui
	round(list, UDim.new(0, 10))
	local listScale = Instance.new("UIScale")
	listScale.Parent = list
	table.insert(scales, listScale)
	draw(list)
	local amount = label(list, 34, Enum.Font.GothamBlack)
	amount.AnchorPoint = Vector2.new(0, 0.5)
	amount.Position = UDim2.fromOffset(50, 22)
	amount.Size = UDim2.fromOffset(84, 36)
	amount.TextScaled = true
	amount.TextXAlignment = Enum.TextXAlignment.Left
	local amountScale = Instance.new("UIScale")
	amountScale.Parent = amount

	local shown, swell = 0, 0
	RunService.PreRender:Connect(function(dt)
		local target = tonumber(player:GetAttribute(attribute)) or 0
		if attribute == "Tokens" and player:GetAttribute("InScene") then
			-- What a win paid is counted in once the lobby is there to see.
			target = math.min(target, shown)
		elseif attribute == "Cash" then
			-- What the sweeper earned meanwhile is counted in later, by Away.
			local later = player:GetAttribute("AwayLeft") or player:GetAttribute("Away")
			-- Spending it before then must not show a total below zero.
			target = math.max(target - (tonumber(later) or 0), 0)
		end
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
	return list
end

local GOLD = rgb(255, 205, 70)
local function piece(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local item = Instance.new("Frame")
	item.BorderSizePixel = 0
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(w, h)
	item.BackgroundColor3 = GOLD
	item.Parent = parent
	return item
end

counter("Cash", function(list)
	local coin = piece(list, 14, 9, 26, 26)
	round(coin, UDim.new(1, 0))
	rim(coin)
end)
local keys = counter("Keys", function(list)
	-- An old key: a ring, a shaft and two teeth.
	local ring = piece(list, 13, 15, 12, 12)
	ring.BackgroundTransparency = 1
	round(ring, UDim.new(1, 0))
	rim(ring);
	(ring:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = GOLD
	piece(list, 27, 19, 16, 4)
	piece(list, 34, 23, 3, 6)
	piece(list, 40, 23, 3, 7)
end)
-- Tokens, only in the lobby, where they are spent. Keys are never shown there, so they share a place.
local tokens = counter("Tokens", function(list)
	Token.draw(list, UDim2.fromOffset(12, 7), 30)
end)
-- Keys stay out of sight until the lost luggage.
local function showKeys()
	local owned = tonumber(player:GetAttribute("Keys")) or 0
	local floor = (player:GetAttribute("Floor") :: number?) or 1
	tokens.Visible = floor == 0
	keys.Visible = floor >= 3 or (owned > 0 and floor > 0)
end
player:GetAttributeChangedSignal("Floor"):Connect(showKeys)
player:GetAttributeChangedSignal("Keys"):Connect(showKeys)
showKeys()
fit()
