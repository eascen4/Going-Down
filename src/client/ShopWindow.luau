-- The window of somebody who sells: a header wider than the body with their picture over its corner, a
-- total and a red cross, and a scrolling list of wide cards with an icon, a name, what it does, the level
-- and a price button. Every shop uses this one, with its own things and prices.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local DARK, WOOD, CREAM = rgb(26, 16, 12), rgb(51, 33, 26), rgb(255, 246, 226)
local CARD, CARD_EDGE, SLOT = rgb(39, 96, 90), rgb(23, 60, 57), rgb(18, 44, 45)
local GOLD, YELLOW = rgb(217, 171, 98), rgb(255, 210, 94)
-- The body, how far the header sticks out over it, and one card, in units at full size.
local WIDTH, HEIGHT, HEAD, ROW = 620, 548, 78, 112
local SMALL = 0.8

export type Item = {
	read key: string,
	read name: string,
	read text: string,
	read costs: { number },
}
export type Options = {
	name: string,
	-- The player's attribute that pays, and its picture.
	money: string,
	coin: (parent: Instance, position: UDim2, size: number) -> Frame,
	-- Drawn in the picture at the header's corner, and at the left of each card.
	face: (Frame) -> (),
	icon: (Frame, number) -> (),
	items: { read [number]: Item },
	levelOf: (string) -> number,
	buy: (key: string, level: number) -> (),
	-- Called when the player closes it by hand.
	closed: () -> (),
}
export type Window = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
}

local ShopWindow = {}

local function thick(parent: Instance, thickness: number)
	Kit.outline(parent, DARK, thickness).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
end
local function text(parent: Instance, words: string, size: number, color: Color3): TextLabel
	local label = Kit.write(parent, words, size, color)
	label.Font = Enum.Font.GothamBlack
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color, stroke.Thickness = DARK, math.max(size / 11, 1.5)
	return label
end
-- A button that looks pressable: a lighter face on a darker edge.
local function raised(button: GuiObject, top: Color3, edge: Color3)
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = button:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.85, top),
		ColorSequenceKeypoint.new(0.86, edge),
		ColorSequenceKeypoint.new(1, edge),
	})
	gradient.Parent = button
end

function ShopWindow.new(options: Options): Window
	local gui = Kit.screen(options.name .. "Shop", 8, Enum.ScreenInsets.DeviceSafeInsets)
	-- Everything grows and shrinks together, from the middle.
	local all =
		Kit.box(gui, DARK, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDTH, HEIGHT + HEAD / 2))
	all.AnchorPoint = Vector2.new(0.5, 0.5)
	all.BackgroundTransparency = 1
	all.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = all

	local body =
		Kit.box(all, WOOD, UDim2.fromOffset(5, HEAD / 2), UDim2.fromOffset(WIDTH - 10, HEIGHT))
	body.Active = true -- clicks don't reach what is behind it
	Kit.round(body, UDim.new(0, 16))
	thick(body, 5)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.Position, list.Size = UDim2.fromOffset(18, 50), UDim2.new(1, -28, 1, -62)
	list.CanvasSize = UDim2.fromOffset(0, #options.items * (ROW + 9) + 8)
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 9, rgb(169, 130, 82)
	list.ScrollBarImageTransparency = 0
	list.Parent = body

	local head = Kit.box(all, Kit.RED, UDim2.fromOffset(14, 0), UDim2.fromOffset(WIDTH - 28, HEAD))
	Kit.round(head, UDim.new(0, 13))
	thick(head, 5)
	raised(head, rgb(163, 44, 34), rgb(116, 26, 19))
	local title = text(head, options.name, 32, CREAM)
	title.Position, title.Size = UDim2.fromOffset(100, 0), UDim2.new(1, -300, 1, -6)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local face = Kit.box(all, rgb(47, 127, 120), UDim2.fromOffset(4, -24), UDim2.fromOffset(94, 94))
	face.ClipsDescendants = true
	Kit.round(face, UDim.new(0, 16))
	thick(face, 5)
	options.face(face)
	local have = Kit.box(head, rgb(51, 18, 14), UDim2.new(1, -72, 0, 13), UDim2.fromOffset(96, 46))
	have.AnchorPoint = Vector2.new(1, 0)
	Kit.round(have, UDim.new(0, 12))
	options.coin(have, UDim2.fromOffset(9, 8), 30)
	local total = text(have, "0", 25, CREAM)
	total.Position, total.Size = UDim2.fromOffset(42, 0), UDim2.new(1, -46, 1, 0)
	local close = Instance.new("TextButton")
	close.Name, close.Text, close.AutoButtonColor = "Close", "", true
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position, close.Size = UDim2.new(1, -12, 0, 11), UDim2.fromOffset(50, 50)
	close.Parent = head
	Kit.round(close, UDim.new(0, 11))
	thick(close, 4)
	raised(close, rgb(240, 100, 79), rgb(165, 43, 27))
	for _, angle in { 45, -45 } do
		local bar = Kit.box(close, CREAM, UDim2.fromScale(0.5, 0.46), UDim2.fromOffset(26, 6))
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Rotation = angle
		Kit.outline(bar, DARK, 1.5)
	end

	local function wallet(): number
		return tonumber(player:GetAttribute(options.money)) or 0
	end
	local refreshers: { () -> () } = {}
	local first: TextButton? = nil
	for index, item in options.items do
		local card = Kit.box(
			list,
			CARD,
			UDim2.fromOffset(4, 4 + (index - 1) * (ROW + 9)),
			UDim2.new(1, -22, 0, ROW)
		)
		card.Name = item.key
		Kit.round(card, UDim.new(0, 12))
		thick(card, 4)
		raised(card, CARD, CARD_EDGE)
		local slot = Kit.box(card, SLOT, UDim2.fromOffset(9, 8), UDim2.fromOffset(88, 88))
		Kit.round(slot, UDim.new(0, 11))
		Kit.outline(slot, GOLD, 3)
		options.icon(slot, index)
		local name = text(card, item.name, 24, CREAM)
		name.Position, name.Size = UDim2.fromOffset(113, 10), UDim2.new(1, -280, 0, 28)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local about = text(card, item.text, 15, rgb(207, 234, 223))
		about.Font = Enum.Font.GothamBold
		about.Position, about.Size = UDim2.fromOffset(113, 42), UDim2.new(1, -280, 0, 52)
		about.TextWrapped = true
		about.TextXAlignment, about.TextYAlignment =
			Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
		local level = text(card, "", 19, YELLOW)
		level.Position, level.Size = UDim2.new(1, -158, 0, 9), UDim2.fromOffset(144, 26)
		level.TextXAlignment = Enum.TextXAlignment.Right
		local button = Instance.new("TextButton")
		button.Name, button.Text = "Buy", ""
		button.Position, button.Size = UDim2.new(1, -156, 0, 45), UDim2.fromOffset(142, 48)
		button.Parent = card
		Kit.round(button, UDim.new(0, 11))
		thick(button, 4)
		options.coin(button, UDim2.fromOffset(38, 6), 30)
		local price = text(button, "", 24, CREAM)
		price.Position, price.Size = UDim2.fromOffset(74, 0), UDim2.fromOffset(60, 42)
		price.TextXAlignment = Enum.TextXAlignment.Left
		local pulse = Instance.new("UIScale")
		pulse.Parent = card

		local known = options.levelOf(item.key)
		table.insert(refreshers, function()
			local now = options.levelOf(item.key)
			local cost: number? = item.costs[now]
			level.Text = if cost then `Level {now - 1}/{#item.costs}` else "MAX"
			button.Visible = cost ~= nil
			if cost then
				first = first or button
				local ready = wallet() >= cost
				price.Text = Format.number(cost)
				price.TextColor3 = if ready then CREAM else rgb(210, 203, 192)
				button.AutoButtonColor = ready
				if ready then
					raised(button, rgb(240, 176, 74), rgb(179, 116, 31))
				else
					raised(button, rgb(133, 128, 122), rgb(90, 86, 81))
				end
			end
			if now > known and all.Visible then
				Sounds.play("press", 1.15)
				Sounds.play("coin", 1.2, 1.2)
				Kit.grow(pulse, 1.05, 1, 0.3)
			end
			known = now
		end)
		button.Activated:Connect(function()
			local cost = item.costs[known]
			if not cost then
				return
			elseif wallet() < cost then
				Sounds.play("deny")
			else
				options.buy(item.key, known)
			end
		end)
	end
	local function refresh()
		local selected = GuiService.SelectedObject
		first = nil
		total.Text = Format.number(wallet())
		for _, run in refreshers do
			run()
		end
		if all.Visible and selected and selected:IsDescendantOf(all) and not selected.Visible then
			GuiService.SelectedObject = first or close
		end
	end
	player.AttributeChanged:Connect(refresh)
	refresh()

	local fit = 1
	local function resize()
		local size = gui.AbsoluteSize
		local across, down = size.X / (WIDTH + 30), size.Y / (HEIGHT + 120)
		-- On a phone the list gets shorter instead, so the words stay big enough to read.
		fit = math.clamp(math.min(across, math.max(down, SMALL)), 0.4, 1.6)
		local height = math.clamp(size.Y / fit - 100, ROW * 1.5, HEIGHT)
		all.Size = UDim2.fromOffset(WIDTH, height + HEAD / 2)
		body.Size = UDim2.fromOffset(WIDTH - 10, height)
		scale.Scale = fit
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local window = {}
	function window.isOpen(): boolean
		return all.Visible
	end
	function window.open()
		if all.Visible then
			return
		end
		all.Visible = true
		list.CanvasPosition = Vector2.zero
		player:SetAttribute("OpenMenu", options.name)
		refresh()
		Kit.grow(scale, fit * 0.9, fit, 0.18)
		Sounds.play("press", 1.3, 0.35)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = first or close
		end
	end
	function window.close()
		if not all.Visible then
			return
		end
		all.Visible = false
		if player:GetAttribute("OpenMenu") == options.name then
			player:SetAttribute("OpenMenu", nil)
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(all) then
			GuiService.SelectedObject = nil
		end
		Sounds.play("press", 1.1, 0.35)
	end
	local function byHand()
		if all.Visible then
			window.close()
			options.closed()
		end
	end
	close.Activated:Connect(byHand)
	local context = Instance.new("InputContext")
	context.Name = options.name .. "Shop"
	Kit.action(context, "CloseShop", { Enum.KeyCode.ButtonB }, byHand)
	context.Parent = Storage
	-- One menu at a time.
	player:GetAttributeChangedSignal("OpenMenu"):Connect(function()
		if all.Visible and player:GetAttribute("OpenMenu") ~= options.name then
			byHand()
		end
	end)
	return window
end

return ShopWindow
