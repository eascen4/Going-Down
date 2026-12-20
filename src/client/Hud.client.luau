-- Always on screen: your coins, with every price right below them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Format = require(script.Parent:WaitForChild("Format"))
local player = Players.LocalPlayer

-- Roblox's player list would cover the prices, and one player doesn't need it.
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

local rgb = Color3.fromRGB
local DARK, CREAM = rgb(24, 22, 20), rgb(255, 240, 208)
local AMBER, MUTED = rgb(255, 182, 64), rgb(176, 164, 142)
local ROW, WIDTH = 24, 196
local PURSE = 42 -- the height of the coin total
local REPAIR = #Balance.upgrades + 1

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
-- Use the empty strip beside the Roblox menu, so the prices stay clear of a phone's jump button.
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
list.Size = UDim2.fromOffset(WIDTH, PURSE + ROW * REPAIR + 9)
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
amount.TextXAlignment = Enum.TextXAlignment.Left
local amountScale = Instance.new("UIScale")
amountScale.Parent = amount

local function cash(): number
	return tonumber(player:GetAttribute("Cash")) or 0
end

local function row(index: number, title: string, costNow: () -> number?): () -> ()
	local back = Instance.new("Frame")
	back.Position =
		UDim2.fromOffset(4, PURSE + (index - 1) * ROW + (if index == REPAIR then 3 else 0))
	back.Size = UDim2.new(1, -8, 0, ROW - 2)
	back.BackgroundColor3 = AMBER
	back.Parent = list
	round(back, UDim.new(0, 6))
	-- Only the repair fills up, because that's what you save for.
	local saved = Instance.new("Frame")
	saved.BackgroundColor3 = rgb(150, 92, 30)
	saved.Parent = back
	round(saved, UDim.new(0, 6))
	local name = label(back, 14, Enum.Font.GothamBold)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Text = title
	local price = label(back, 15, Enum.Font.GothamBlack)
	price.TextXAlignment = Enum.TextXAlignment.Right
	for _, item in { name, price } do
		item.Position = UDim2.fromOffset(8, 0)
		item.Size = UDim2.new(1, -16, 1, 0)
	end
	return function()
		local cost = costNow()
		local ready = cost ~= nil and cash() >= cost
		back.BackgroundTransparency = if ready then 0 else 1
		name.TextColor3 = if ready then DARK elseif cost then CREAM else MUTED
		price.TextColor3 = name.TextColor3
		price.Text = if cost then Format.number(cost) else "MAX"
		saved.Visible = index == REPAIR and not ready
		saved.Size = UDim2.fromScale(math.min(cash() / (cost or 1), 1), 1)
	end
end

local refreshers = {}
for index, upgrade in Balance.upgrades do
	local refresh = row(index, upgrade.name, function()
		return upgrade.costs[tonumber(player:GetAttribute(upgrade.key)) or 1]
	end)
	table.insert(refreshers, refresh)
end
table.insert(
	refreshers,
	row(REPAIR, "Elevator repair", function()
		return Balance.repairCost
	end)
)
local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end
player.AttributeChanged:Connect(refreshAll)
refreshAll()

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
