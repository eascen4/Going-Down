-- The Badges button on the left, and the menu where a badge is put on. It opens on every floor.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local askWear = Storage:WaitForChild("WearBadge") :: RemoteEvent
local player = Players.LocalPlayer
local rules = Balance.floorFour
local rgb = Color3.fromRGB
local box, round, outline, write = Kit.box, Kit.round, Kit.outline, Kit.write
local MUTED = rgb(150, 134, 108)

-- A name badge with its pin and two lines of writing, on a square of 60 units.
local function badgeIcon(parent: Instance)
	local function part(color: Color3, x: number, y: number, w: number, h: number, corner: number)
		local item =
			box(parent, color, UDim2.fromScale(x / 60, y / 60), UDim2.fromScale(w / 60, h / 60))
		round(item, UDim.new(corner, 0))
	end
	part(Kit.INK, 21, 6, 18, 18, 0.3)
	part(rgb(207, 169, 104), 24, 9, 12, 14, 0.3)
	part(Kit.INK, 3, 16, 54, 36, 0.16)
	part(rgb(207, 169, 104), 6, 19, 48, 30, 0.14)
	part(Kit.RED, 9, 22, 42, 24, 0.12)
	part(Kit.CREAM, 14, 27, 32, 5, 0.3)
	part(Kit.AMBER, 19, 36, 22, 4, 0.3)
end

local gui = Kit.screen("Badges", 6, Enum.ScreenInsets.DeviceSafeInsets)
local side, sideScale, sideIcon = Kit.sideButton(gui, "Badges", "B")
badgeIcon(sideIcon)
-- Shown until the player has looked at a new kind.
local mark = box(side, rgb(214, 58, 40), UDim2.fromOffset(2, -4), UDim2.fromOffset(24, 24))
round(mark, UDim.new(0.5, 0))
outline(mark, Kit.INK, 2)
write(mark, "!", 17, Kit.CREAM).Size = UDim2.fromScale(1, 1)

local WIDTH, HEIGHT = 940, 560
local menu, menuScale, headerIcon, close = Kit.window(gui, "Badges", WIDTH, HEIGHT)
badgeIcon(headerIcon)

local function boosts(badge: FloorFour.Badge): string
	local parts = { `Luck ×{badge.luck}` }
	if badge.coins > 1 then
		table.insert(parts, `Coins ×{badge.coins}`)
	end
	if badge.keys > 1 then
		table.insert(parts, `Keys ×{badge.keys}`)
	end
	return table.concat(parts, "   ")
end

-- What is being worn.
local bar = box(menu, rgb(34, 28, 24), UDim2.fromOffset(22, 94), UDim2.new(1, -44, 0, 48))
round(bar, UDim.new(0, 6))
outline(bar, rgb(88, 70, 49), 1.5)
local wornName = write(bar, "", 22, Kit.CREAM)
wornName.Position = UDim2.fromOffset(16, 0)
wornName.Size = UDim2.new(0.5, -16, 1, 0)
wornName.TextXAlignment = Enum.TextXAlignment.Left
local wornBoosts = write(bar, "", 18, Kit.AMBER)
wornBoosts.Position = UDim2.fromScale(0.5, 0)
wornBoosts.Size = UDim2.new(0.5, -16, 1, 0)
wornBoosts.TextXAlignment = Enum.TextXAlignment.Right

-- How many kinds there are, and what they add up to.
local count = box(menu, rgb(34, 28, 24), UDim2.new(1, -212, 0, 154), UDim2.new(0, 190, 1, -176))
round(count, UDim.new(0, 6))
outline(count, rgb(88, 70, 49), 1.5)
local function line(y: number, size: number, color: Color3, words: string): TextLabel
	local label = write(count, words, size, color)
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -20, 0, size * 1.25)
	label.TextWrapped = true
	return label
end
line(22, 18, MUTED, "Badges found")
local found = line(48, 40, Kit.CREAM, "")
line(134, 18, MUTED, "Luck from finds")
local finds = line(160, 34, Kit.AMBER, "")
local note = line(
	220,
	16,
	MUTED,
	`Each different badge adds {math.round(rules.luckPerKind * 100)}% luck, worn or not.`
)
note.Size = UDim2.new(1, -20, 0, 90)

local grid = Instance.new("ScrollingFrame")
grid.Name = "Cards"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.Position = UDim2.fromOffset(18, 150)
grid.Size = UDim2.new(1, -236, 1, -168)
grid.CanvasSize = UDim2.new()
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.ScrollingDirection = Enum.ScrollingDirection.Y
grid.ScrollBarThickness = 8
grid.ScrollBarImageColor3 = Kit.BRASS
grid.Parent = menu
local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(220, 122)
layout.CellPadding = UDim2.fromOffset(10, 10)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = grid
local padding = Instance.new("UIPadding")
padding.PaddingLeft, padding.PaddingTop = UDim.new(0, 4), UDim.new(0, 4)
padding.PaddingBottom = UDim.new(0, 6)
padding.Parent = grid

type Card = {
	button: TextButton,
	paper: UIGradient,
	stroke: UIStroke,
	name: TextLabel,
	bonus: TextLabel,
	odds: TextLabel,
	tap: TextLabel,
	new: Frame,
}
local cards: { Card } = {}
for index, badge in rules.badges do
	local button = Instance.new("TextButton")
	button.Name = badge.key
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.LayoutOrder = index
	button.Parent = grid
	round(button, UDim.new(0, 7))
	local paper = Instance.new("UIGradient")
	paper.Rotation = 90
	paper.Parent = button
	local stroke = outline(button, Kit.BRASS, 2)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local function words(y: number, size: number, color: Color3): TextLabel
		local label = write(button, "", size, color)
		label.Position = UDim2.fromOffset(6, y)
		label.Size = UDim2.new(1, -12, 0, size + 6)
		return label
	end
	local new = box(button, rgb(214, 58, 40), UDim2.new(1, -46, 0, -4), UDim2.fromOffset(46, 20))
	round(new, UDim.new(0, 5))
	write(new, "New", 14, Kit.CREAM).Size = UDim2.fromScale(1, 1)
	cards[index] = {
		button = button,
		paper = paper,
		stroke = stroke,
		name = words(14, 20, Kit.CREAM),
		bonus = words(44, 15, Kit.CREAM),
		odds = words(66, 15, MUTED),
		tap = words(92, 15, MUTED),
		new = new,
	}
	button.Activated:Connect(function()
		if BadgeBook.count(badge.key) == 0 or BadgeBook.worn() == badge.key then
			return
		end
		Sounds.play("clink", 1.2, 0.8)
		askWear:FireServer(badge.key)
	end)
end

local function refresh()
	local worn = BadgeBook.worn()
	local kinds = BadgeBook.kinds()
	mark.Visible = BadgeBook.fresh()
	if not menu.Visible then
		return
	end
	local chances = BadgeBook.chances()
	for index, badge in rules.badges do
		local card, amount = cards[index], BadgeBook.count(badge.key)
		local has, on = amount > 0, worn == badge.key
		card.name.Text = if has then badge.name else "? ? ?"
		card.name.TextColor3 = MUTED
		BadgeBook.paint(card.name, if has then badge.key else nil)
		card.bonus.Text = if has then boosts(badge) else "Bonus hidden"
		card.bonus.TextColor3 = if has then Kit.CREAM else MUTED
		local odds = if index == 1 then "Common" else Luck.odds(chances[index])
		card.odds.Text = if has then `{odds}   ×{amount}` else odds
		card.tap.Text = if on then "Wearing" elseif has then "Tap to wear" else ""
		card.tap.TextColor3 = if on then rgb(255, 224, 140) else MUTED
		card.paper.Color = if on
			then ColorSequence.new(rgb(138, 98, 36), rgb(82, 54, 18))
			elseif has then ColorSequence.new(rgb(52, 42, 35), rgb(34, 27, 23))
			else ColorSequence.new(rgb(26, 22, 20), rgb(22, 18, 16))
		card.stroke.Color = if on
			then rgb(255, 208, 110)
			elseif has then BadgeBook.color(badge.key):Lerp(Kit.INK, 0.35)
			else rgb(62, 50, 38)
		card.button.Selectable = has
	end
	local badge = worn and FloorFour.badge(worn)
	wornName.Text = if badge then badge.name else "No badge on"
	wornName.TextColor3 = MUTED
	BadgeBook.paint(wornName, worn)
	wornBoosts.Text = if badge then boosts(badge) else ""
	found.Text = `{kinds}/{#rules.badges}`
	finds.Text = `×{string.format("%.2f", 1 + kinds * rules.luckPerKind)}`
end

local fit = 1
local function setMenu(open: boolean)
	if open == menu.Visible or (open and not side.Visible) then
		return
	end
	menu.Visible = open
	if open then
		player:SetAttribute("OpenMenu", "Badges")
		for index, badge in rules.badges do
			cards[index].new.Visible = BadgeBook.fresh(badge.key)
		end
		BadgeBook.looked()
		refresh()
		Kit.grow(menuScale, fit * 0.92, fit, 0.16)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = cards[1].button
		end
	else
		if player:GetAttribute("OpenMenu") == "Badges" then
			player:SetAttribute("OpenMenu", nil)
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(menu) then
			GuiService.SelectedObject = nil
		end
	end
	Sounds.play("press", if open then 1.3 else 1.1, 0.35)
end
side.Activated:Connect(function()
	setMenu(not menu.Visible)
end)
close.Activated:Connect(function()
	setMenu(false)
end)
-- One menu at a time.
player:GetAttributeChangedSignal("OpenMenu"):Connect(function()
	if player:GetAttribute("OpenMenu") ~= "Badges" then
		setMenu(false)
	end
end)
local context = Instance.new("InputContext")
context.Name = "BadgesContext"
Kit.action(context, "ToggleBadges", { Enum.KeyCode.B, Enum.KeyCode.DPadUp }, function()
	-- On a gamepad, up also moves between the cards.
	if not UserInputService:GetFocusedTextBox() and not GuiService.SelectedObject then
		setMenu(not menu.Visible)
	end
end)
Kit.action(context, "CloseBadges", { Enum.KeyCode.ButtonB }, function()
	setMenu(false)
end)
context.Parent = Storage

local function resize()
	local size = gui.AbsoluteSize
	fit = math.clamp(math.min(size.X / (WIDTH + 40), size.Y / (HEIGHT + 30)), 0.4, 1.5)
	menuScale.Scale = fit
	-- Above the Teleport button, clear of a phone's thumb stick.
	local scale = math.clamp(math.min(size.X, size.Y) / 600, 0.85, 1.5)
	sideScale.Scale = scale
	side.Position = UDim2.new(0, 10, 0.5, -98 * scale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

-- The button appears with the first badge, and steps aside for scenes.
local function showButton()
	local show = BadgeBook.kinds() > 0 and not player:GetAttribute("InScene")
	local first = show and not side.Visible and BadgeBook.fresh() and BadgeBook.kinds() == 1
	side.Visible = show
	if not show then
		setMenu(false)
	elseif first then
		Kit.grow(sideScale, 0, sideScale.Scale, 0.45)
	end
end
player:GetAttributeChangedSignal("InScene"):Connect(showButton)
BadgeBook.changed:Connect(function()
	showButton()
	refresh()
end)
showButton()
refresh()
