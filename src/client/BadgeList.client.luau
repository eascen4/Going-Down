-- The staff list on floor four's wall, and the title over the player's head.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local player = Players.LocalPlayer
local rules = Balance.floorFour
local rgb = Color3.fromRGB
local MUTED = rgb(160, 142, 112)

-- The list: two columns of ten, in the order of the odds.
local panel = workspace:WaitForChild("FloorFour"):WaitForChild("StaffList"):WaitForChild("Panel")
local gui = Instance.new("SurfaceGui")
gui.Name = "StaffList"
gui.ResetOnSpawn = false
gui.Adornee = panel :: BasePart
gui.Face = Enum.NormalId.Right
gui.LightInfluence = 0.08
gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
gui.CanvasSize = Vector2.new(1280, 816)
local back = Kit.box(gui, rgb(24, 20, 18), UDim2.new(), UDim2.fromScale(1, 1))
local border = Kit.box(back, Kit.WOOD, UDim2.fromOffset(12, 12), UDim2.new(1, -24, 1, -24))
border.BackgroundTransparency = 1
Kit.outline(border, Kit.BRASS, 4)
local function text(size: number, x: number, y: number, width: number, align: Enum.TextXAlignment)
	local label = Kit.write(back, "", size, Kit.CREAM)
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, size * 1.3)
	label.TextXAlignment = align
	return label
end
local heading = text(60, 0, 28, 1280, Enum.TextXAlignment.Center)
heading.Font = Enum.Font.Antique
heading.Text = "STAFF LIST"
Kit.box(back, Kit.BRASS, UDim2.fromOffset(40, 116), UDim2.new(1, -80, 0, 3))
Kit.box(back, rgb(74, 57, 36), UDim2.fromOffset(639, 136), UDim2.fromOffset(2, 640))

type Row = { name: TextLabel, odds: TextLabel, count: TextLabel, light: Frame, had: boolean? }
local rows: { [string]: Row } = {}
for index, badge in rules.badges do
	local x = if index <= 10 then 36 else 660
	local y = 136 + (index - 1) % 10 * 64
	local light =
		Kit.box(back, BadgeBook.color(badge.key), UDim2.fromOffset(x, y), UDim2.fromOffset(584, 60))
	light.BackgroundTransparency = 1
	Kit.round(light, UDim.new(0, 6))
	rows[badge.key] = {
		light = light,
		name = text(40, x + 12, y + 4, 340, Enum.TextXAlignment.Left),
		odds = text(34, x + 345, y + 8, 135, Enum.TextXAlignment.Center),
		count = text(34, x + 480, y + 8, 96, Enum.TextXAlignment.Right),
	}
end

local function refreshList()
	local chances = BadgeBook.chances()
	for index, badge in rules.badges do
		local row = rows[badge.key]
		local count = BadgeBook.count(badge.key)
		local has = count > 0
		row.name.Text = if has then badge.name else "? ? ?"
		row.name.TextColor3 = MUTED
		BadgeBook.paint(row.name, if has then badge.key else nil)
		row.odds.Text = if index == 1 then "Common" else Luck.odds(chances[index])
		row.odds.TextColor3 = if has then Kit.CREAM else MUTED
		row.count.Text = if has then `×{count}` else ""
		if has and row.had == false then
			-- A new name lights up on the wall.
			row.light.BackgroundTransparency = 0.1
			local info = TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(row.light, info, { BackgroundTransparency = 1 }):Play()
		end
		row.had = has
	end
end
gui.Parent = player:WaitForChild("PlayerGui")

-- The title: the badge being worn, with its odds before luck.
local title = Instance.new("BillboardGui")
title.Name = "BadgeTitle"
title.ResetOnSpawn = false
title.Size = UDim2.fromOffset(300, 50)
title.StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0)
title.LightInfluence = 0
title.MaxDistance = 120
local wornName = Kit.write(title, "", 22, Kit.CREAM)
wornName.Size = UDim2.new(1, 0, 0, 28)
local wornOdds = Kit.write(title, "", 14, Kit.CREAM)
wornOdds.Position = UDim2.fromOffset(0, 28)
wornOdds.Size = UDim2.new(1, 0, 0, 18)
title.Parent = player.PlayerGui

local function refreshTitle()
	local worn = BadgeBook.worn()
	local badge = worn and FloorFour.badge(worn)
	-- At the machine it would hang in front of the badge that flies to the player.
	title.Enabled = badge ~= nil
		and not player:GetAttribute("InScene")
		and not player:GetAttribute("AtBadgeMachine")
	if badge then
		wornName.Text = badge.name
		BadgeBook.paint(wornName, badge.key)
		wornOdds.Text = if badge.oneIn == 1 then "Common" else Luck.odds(1 / badge.oneIn)
	end
end
local function wear(character: Model)
	title.Adornee = character:WaitForChild("Head") :: BasePart
end
player.CharacterAdded:Connect(wear)
if player.Character then
	task.spawn(wear, player.Character)
end

player:GetAttributeChangedSignal("InScene"):Connect(refreshTitle)
player:GetAttributeChangedSignal("AtBadgeMachine"):Connect(refreshTitle)
BadgeBook.changed:Connect(function()
	refreshList()
	refreshTitle()
end)
-- What a returning player already has must not light up as new.
while player:GetAttribute("Floor") == nil do
	player.AttributeChanged:Wait()
end
refreshList()
refreshTitle()
