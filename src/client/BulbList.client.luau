-- The floating list above the generator: every bulb with its odds and how many you have, and what
-- they add up to. It always faces the player. A bulb keeps its name to itself until it is found.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local player = Players.LocalPlayer
local rules = Balance.floorTwo
local room = workspace:WaitForChild("FloorTwo")
local sockets = room:WaitForChild("Sockets")

local rgb = Color3.fromRGB
local CREAM, INK = rgb(255, 240, 208), rgb(18, 14, 10)
local AMBER, MUTED = rgb(239, 180, 90), rgb(190, 178, 154)
-- In studs: the middle of the list, its size, and the height of one line.
local MIDDLE, WIDTH, HEIGHT = Vector3.new(rules.zone.x, -26.7, rules.zone.z), 10, 6
local LINES = #rules.bulbs + 2

local function count(key: string): number
	return tonumber(player:GetAttribute("bulb_" .. key)) or 0
end

local refreshers: { () -> () } = {}

local anchor = Instance.new("Part")
anchor.Name = "BulbListAnchor"
anchor.Anchored = true
anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.Position = MIDDLE
anchor.Parent = workspace

local gui = Instance.new("BillboardGui")
gui.Name = "BulbList"
gui.ResetOnSpawn = false
gui.Adornee = anchor
gui.Size = UDim2.fromScale(WIDTH, HEIGHT)
gui.LightInfluence = 0

local function write(
	line: number,
	left: number,
	width: number,
	align: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(left, (line - 0.92) / LINES)
	label.Size = UDim2.fromScale(width, 0.84 / LINES)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = MUTED
	label.TextXAlignment = align
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = INK
	stroke.Parent = label
	return label
end
local title = write(1, 0, 1, Enum.TextXAlignment.Center)
title.TextColor3 = CREAM
title.Text = "Light bulbs"

for index, bulb in rules.bulbs do
	local name = write(index + 1, 0, 0.53, Enum.TextXAlignment.Left)
	local odds = write(index + 1, 0.53, 0.28, Enum.TextXAlignment.Center)
	local amount = write(index + 1, 0.85, 0.15, Enum.TextXAlignment.Right)
	local socket = string.upper(string.sub(bulb.key, 1, 1)) .. string.sub(bulb.key, 2)
	local color =
		sockets:WaitForChild(socket):WaitForChild("Bulb"):GetAttribute("LitColor") :: Color3
	table.insert(refreshers, function()
		local have = count(bulb.key)
		local known = have > 0 or player:GetAttribute("lit_" .. bulb.key) == true
		name.Text = if known then bulb.name else "? ? ?"
		name.TextColor3 = if known then color else MUTED
		amount.Text = if have >= bulb.limit then "MAX" else `{have}/{bulb.limit}`
		amount.TextColor3 = if have >= bulb.limit then AMBER elseif have > 0 then CREAM else MUTED
		if index == 1 then
			odds.Text = "Common"
			return
		end
		-- The odds as they are now, so luck and Rarer bulbs show here.
		local rare = rules.upgrades[2]
		local level = tonumber(player:GetAttribute(rare.key)) or 1
		local luck = FloorTwo.boost(rules, count, "luck") * BadgeBook.luck() * rare.values[level]
		odds.Text = Luck.odds(FloorTwo.chances(rules, luck)[index])
	end)
end
local total = write(LINES, 0, 1, Enum.TextXAlignment.Center)
total.TextColor3 = AMBER
table.insert(refreshers, function()
	local coins = string.format("%.2f", FloorTwo.boost(rules, count, "value"))
	local luck = string.format("%.2f", FloorTwo.boost(rules, count, "luck"))
	total.Text = `Coins ×{coins}     Luck ×{luck}`
	-- Dark until the first bulb, like the upgrade board.
	gui.Enabled = player:GetAttribute("CanTravel") == true
end)
gui.Parent = player:WaitForChild("PlayerGui")

local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end
player.AttributeChanged:Connect(refreshAll)
refreshAll()
