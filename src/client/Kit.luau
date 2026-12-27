-- The look every menu shares: the hotel's colors, and the frames, outlines and lettering.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local Kit = {
	INK = rgb(18, 12, 8),
	WOOD = rgb(20, 17, 15),
	CREAM = rgb(240, 226, 198),
	BRASS = rgb(160, 124, 73),
	RED = rgb(84, 34, 29),
	RED_DARK = rgb(53, 21, 18),
	AMBER = rgb(208, 161, 92),
	BOLD = Enum.Font.GothamBold,
}

function Kit.screen(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ScreenInsets = insets
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- Later boxes in the same parent draw on top of earlier ones.
function Kit.box(parent: Instance, color: Color3, position: UDim2, size: UDim2): Frame
	local item = Instance.new("Frame")
	item.BorderSizePixel = 0
	item.BackgroundColor3 = color
	item.Position = position
	item.Size = size
	item.Parent = parent
	return item
end

function Kit.round(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

function Kit.outline(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

function Kit.shade(parent: Instance, top: Color3, bottom: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = parent
end

function Kit.write(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Kit.BOLD
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.Parent = parent
	Kit.outline(label, Kit.INK, 2)
	return label
end

function Kit.grow(scale: UIScale, from: number, to: number, seconds: number)
	scale.Scale = from
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale, info, { Scale = to }):Play()
end

-- A button at the left of the screen, with an empty icon to draw in. The key to press shows only
-- while a keyboard is in use.
function Kit.sideButton(gui: ScreenGui, name: string, key: string): (TextButton, UIScale, Frame)
	local side = Instance.new("TextButton")
	side.Name = name
	side.Text = ""
	side.BackgroundTransparency = 1
	side.AnchorPoint = Vector2.new(0, 0.5)
	side.Position = UDim2.new(0, 10, 0.5, 0)
	side.Size = UDim2.fromOffset(84, 88)
	side.Visible = false
	side.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = side
	local icon = Kit.box(side, Kit.INK, UDim2.fromOffset(10, 0), UDim2.fromOffset(64, 64))
	icon.BackgroundTransparency = 1
	local label = Kit.write(side, name, 16, Kit.CREAM)
	label.Position = UDim2.fromOffset(0, 66)
	label.Size = UDim2.new(1, 0, 0, 20)
	local hint = Kit.box(side, Kit.WOOD, UDim2.fromOffset(60, -4), UDim2.fromOffset(22, 22))
	Kit.round(hint, UDim.new(0, 5))
	Kit.outline(hint, Kit.BRASS, 1.5)
	Kit.write(hint, key, 14, Kit.CREAM).Size = UDim2.fromScale(1, 1)
	local function showHint()
		hint.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showHint)
	showHint()
	return side, scale, icon
end

-- A menu in the middle of the screen: dark wood, a red header with room for an icon at its left,
-- and a round button to close it.
function Kit.window(
	gui: ScreenGui,
	name: string,
	width: number,
	height: number
): (Frame, UIScale, Frame, TextButton)
	local menu = Kit.box(gui, Kit.WOOD, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(width, height))
	menu.Name = "Menu"
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.Active = true -- clicks don't reach the boards behind it
	menu.Visible = false
	Kit.round(menu, UDim.new(0, 8))
	Kit.outline(menu, rgb(134, 104, 63), 3)
	local scale = Instance.new("UIScale")
	scale.Parent = menu
	local inner = Kit.box(menu, Kit.WOOD, UDim2.fromOffset(7, 7), UDim2.new(1, -14, 1, -14))
	Kit.round(inner, UDim.new(0, 5))
	Kit.outline(inner, rgb(74, 57, 36), 1.5)

	local header = Kit.box(menu, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 78))
	Kit.round(header, UDim.new(0, 8))
	Kit.shade(header, rgb(76, 31, 27), Kit.RED_DARK)
	Kit.outline(header, Kit.BRASS, 3)
	local icon = Kit.box(header, Kit.INK, UDim2.fromOffset(14, 5), UDim2.fromOffset(68, 68))
	icon.BackgroundTransparency = 1
	local title = Kit.write(header, name, 36, Kit.CREAM)
	title.Position = UDim2.fromOffset(98, 0)
	title.Size = UDim2.new(1, -190, 1, 0)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -16, 0.5, 0)
	close.Size = UDim2.fromOffset(48, 48)
	close.BackgroundColor3 = Kit.WOOD
	close.Text = ""
	close.Parent = header
	Kit.round(close, UDim.new(0.5, 0))
	Kit.outline(close, Kit.BRASS, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	for _, angle in { 45, -45 } do
		local bar = Kit.box(close, Kit.CREAM, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(22, 3.5))
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Rotation = angle
	end
	return menu, scale, icon, close
end

-- Adds something to press to a set of controls.
function Kit.action(context: InputContext, name: string, keys: { Enum.KeyCode }, run: () -> ())
	local item = Instance.new("InputAction")
	item.Name = name
	item.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = item
	end
	item.Parent = context
	item.Pressed:Connect(run)
end

return Kit
