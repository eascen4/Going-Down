-- Fast travel: the Teleport button on the left, its menu of floors, and the brass doors that
-- slide across the screen while the server moves you.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local Rules = require(Storage.Shared:WaitForChild("Travel"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local ask = Storage:WaitForChild("Travel") :: RemoteFunction
local player = Players.LocalPlayer
local T = Balance.travel

local rgb = Color3.fromRGB
local INK, WOOD, CREAM = rgb(18, 12, 8), rgb(20, 17, 15), rgb(240, 226, 198)
local BRASS, BRASS_LIT, BRASS_DARK = rgb(160, 124, 73), rgb(207, 169, 104), rgb(94, 66, 28)
local RED, RED_DARK, AMBER = rgb(84, 34, 29), rgb(53, 21, 18), rgb(208, 161, 92)
-- The doors, and small accents: the red of the machine and the blue-green of the walls.
local DOOR_TOP, DOOR_BOTTOM = rgb(128, 36, 31), rgb(70, 18, 18)
local DOOR_LINE, TEAL, TEAL_DARK = rgb(48, 11, 12), rgb(38, 98, 96), rgb(17, 42, 44)
local BOLD = Enum.Font.GothamBold

local function screen(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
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
local function box(parent: Instance, color: Color3, position: UDim2, size: UDim2): Frame
	local item = Instance.new("Frame")
	item.BorderSizePixel = 0
	item.BackgroundColor3 = color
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

local function outline(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

local function shade(parent: Instance, top: Color3, bottom: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = parent
end

local function write(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = BOLD
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.Parent = parent
	outline(label, INK, 2)
	return label
end

-- The elevator with its floor dial, on a square of 60 units: dark outline, brass arch, red panel.
local function elevatorIcon(parent: Instance): Frame
	local canvas = box(parent, INK, UDim2.new(), UDim2.fromScale(1, 1))
	canvas.BackgroundTransparency = 1
	local function part(on: Instance, color: Color3, x: number, y: number, w: number, h: number)
		return box(on, color, UDim2.fromScale(x / 60, y / 60), UDim2.fromScale(w / 60, h / 60))
	end
	local function arch(color: Color3, inset: number)
		local width = 52 - 2 * inset
		round(part(canvas, color, 4 + inset, 1 + inset, width, width), UDim.new(0.5, 0))
		local base = part(canvas, color, 4 + inset, 27, width, 31 - inset)
		round(base, UDim.new(0.07, 0))
	end
	arch(INK, 0)
	arch(BRASS_LIT, 3)
	arch(BRASS, 4)
	arch(RED, 7)
	-- The upper half of a round dial, cut off by its window.
	local window = part(canvas, INK, 16, 13, 28, 15)
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	local rim = box(window, INK, UDim2.new(), UDim2.fromScale(1, 28 / 15))
	round(rim, UDim.new(0.5, 0))
	local face =
		box(rim, rgb(230, 213, 174), UDim2.fromScale(0.07, 0.07), UDim2.fromScale(0.86, 0.86))
	round(face, UDim.new(0.5, 0))
	part(canvas, INK, 16, 26, 28, 2)
	local needle = part(canvas, rgb(122, 31, 22), 31.9, 16.5, 2.2, 10)
	needle.Rotation = 38
	round(part(canvas, INK, 28, 23.5, 4, 4), UDim.new(0.5, 0))
	part(canvas, INK, 15.5, 30, 29, 23)
	for _, x in { 17, 30.75 } do
		part(canvas, rgb(184, 144, 79), x, 31.5, 12.25, 21.5)
		part(canvas, BRASS_DARK, x + 3, 34.5, 6.25, 15.5)
		part(canvas, rgb(184, 144, 79), x + 4.25, 35.75, 3.75, 13)
	end
	return canvas
end

-- The button ----------------------------------------------------------------------------------
local gui = screen("Travel", 5, Enum.ScreenInsets.DeviceSafeInsets)
local side = Instance.new("TextButton")
side.Name = "Teleport"
side.Text = ""
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(84, 88)
side.Visible = false
side.Parent = gui
local sideScale = Instance.new("UIScale")
sideScale.Parent = side
local sideIcon = box(side, INK, UDim2.fromOffset(10, 0), UDim2.fromOffset(64, 64))
sideIcon.BackgroundTransparency = 1
elevatorIcon(sideIcon)
local sideName = write(side, "Teleport", 16, CREAM)
sideName.Position = UDim2.fromOffset(0, 66)
sideName.Size = UDim2.new(1, 0, 0, 20)
-- The key to press, only while a keyboard is in use.
local hint = box(side, WOOD, UDim2.fromOffset(60, -4), UDim2.fromOffset(22, 22))
round(hint, UDim.new(0, 5))
outline(hint, BRASS, 1.5)
local hintKey = write(hint, "T", 14, CREAM)
hintKey.Size = UDim2.fromScale(1, 1)

-- The menu ------------------------------------------------------------------------------------
-- Wide enough for the open floors, and at least two.
local menuWidth, HEIGHT = 660, 420
local menu = box(gui, WOOD, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(menuWidth, HEIGHT))
menu.Name = "Menu"
menu.AnchorPoint = Vector2.new(0.5, 0.5)
menu.Active = true -- clicks don't reach the boards behind it
menu.Visible = false
round(menu, UDim.new(0, 8))
outline(menu, rgb(134, 104, 63), 3)
local menuScale = Instance.new("UIScale")
menuScale.Parent = menu
local inner = box(menu, WOOD, UDim2.fromOffset(7, 7), UDim2.new(1, -14, 1, -14))
round(inner, UDim.new(0, 5))
outline(inner, rgb(74, 57, 36), 1.5)

local header = box(menu, Color3.new(1, 1, 1), UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 78))
round(header, UDim.new(0, 8))
shade(header, rgb(76, 31, 27), RED_DARK)
outline(header, BRASS, 3)
local badge = box(header, INK, UDim2.fromOffset(14, 5), UDim2.fromOffset(68, 68))
badge.BackgroundTransparency = 1
elevatorIcon(badge)
local title = write(header, "Teleport", 36, CREAM)
title.Position = UDim2.fromOffset(98, 0)
title.Size = UDim2.new(1, -190, 1, 0)
title.TextXAlignment = Enum.TextXAlignment.Left
local close = Instance.new("TextButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(1, 0.5)
close.Position = UDim2.new(1, -16, 0.5, 0)
close.Size = UDim2.fromOffset(48, 48)
close.BackgroundColor3 = WOOD
close.Text = ""
close.Parent = header
round(close, UDim.new(0.5, 0))
outline(close, BRASS, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
for _, angle in { 45, -45 } do
	local bar = box(close, CREAM, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(22, 3.5))
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Rotation = angle
end

local layer = write(menu, "Layer One", 20, rgb(183, 152, 106))
layer.Position = UDim2.fromOffset(28, 92)
layer.Size = UDim2.fromOffset(110, 26)
layer.TextXAlignment = Enum.TextXAlignment.Left
box(menu, rgb(88, 70, 49), UDim2.fromOffset(142, 104), UDim2.new(1, -170, 0, 2))

local travel: (number) -> ()

type Card = { button: TextButton, stroke: UIStroke, dim: Frame, here: TextLabel, done: TextLabel }
local cards: { Card } = {}
for number, floor in Balance.floors do
	local button = Instance.new("TextButton")
	button.Name = floor.name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.Position = UDim2.fromOffset(28 + (number - 1) * 309, 128)
	button.Size = UDim2.fromOffset(295, 264)
	button.Parent = menu
	round(button, UDim.new(0, 6))
	shade(button, TEAL, TEAL_DARK)
	local stroke = outline(button, BRASS, 2)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	if floor.picture ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromScale(1, 1)
		picture.ScaleType = Enum.ScaleType.Crop
		picture.Image = floor.picture
		picture.Parent = button
		round(picture, UDim.new(0, 6))
	end
	local dim = box(button, Color3.new(), UDim2.new(), UDim2.fromScale(1, 1))
	round(dim, UDim.new(0, 6))
	local name = write(button, floor.name, 30, CREAM)
	name.Position = UDim2.new(0, 0, 1, -98)
	name.Size = UDim2.new(1, 0, 0, 34)
	local done = write(button, "", 18, AMBER)
	done.Position = UDim2.new(0, 0, 1, -62)
	done.Size = UDim2.new(1, 0, 0, 22)
	local here = write(button, "You are here", 16, CREAM)
	here.Position = UDim2.new(0, 0, 1, -36)
	here.Size = UDim2.new(1, 0, 0, 20)
	cards[number] = { button = button, stroke = stroke, dim = dim, here = here, done = done }
	button.Activated:Connect(function()
		travel(number)
	end)
	local function light(lit: boolean)
		if button.Active then
			stroke.Color = if lit then rgb(239, 200, 130) else BRASS
			dim.BackgroundTransparency = if lit then 1 else 0.75
		end
	end
	button.MouseEnter:Connect(function()
		light(true)
	end)
	button.MouseLeave:Connect(function()
		light(false)
	end)
	button.SelectionGained:Connect(function()
		light(true)
	end)
	button.SelectionLost:Connect(function()
		light(false)
	end)
end

local function floorNow(): number
	return tonumber(player:GetAttribute("Floor")) or 1
end

local function percent(number: number): number
	if number == 2 then
		return FloorTwo.percent(Balance.floorTwo, function(key)
			return tonumber(player:GetAttribute("bulb_" .. key)) or 0
		end)
	end
	if number == 4 then
		return math.floor(100 * BadgeBook.kinds() / #Balance.floorFour.badges)
	end
	return Rules.percent(
		if number == 3 then Balance.floorThree.upgrades else Balance.upgrades,
		function(key)
			return tonumber(player:GetAttribute(key)) or 1
		end
	)
end

-- A floor that isn't open yet leaves no trace in the menu.
local function openFloors(): number
	return math.max(tonumber(player:GetAttribute("Highest")) or 1, 2)
end

local function refresh()
	for number, card in cards do
		card.button.Visible = number <= openFloors()
		local here = number == floorNow()
		card.button.Active = not here
		card.button.Selectable = not here
		card.here.Visible = here
		card.done.Text = `{percent(number)}% complete`
		card.dim.BackgroundTransparency = if here then 0.45 else 0.75
		card.stroke.Color = if here then rgb(88, 70, 49) else BRASS
	end
end

-- Opening and closing ---------------------------------------------------------------------------
local busy = false
local fit = 1
local function grow(scale: UIScale, from: number, to: number, seconds: number)
	scale.Scale = from
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale, info, { Scale = to }):Play()
end

local function setMenu(open: boolean)
	if open == menu.Visible or (open and (busy or not side.Visible)) then
		return
	end
	menu.Visible = open
	if open then
		refresh()
		grow(menuScale, fit * 0.92, fit, 0.16)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = cards[if floorNow() == 1 then 2 else 1].button
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(menu) then
		GuiService.SelectedObject = nil
	end
	Sounds.play("press", if open then 1.3 else 1.1, 0.35)
end
side.Activated:Connect(function()
	setMenu(not menu.Visible)
end)
close.Activated:Connect(function()
	setMenu(false)
end)

local context = Instance.new("InputContext")
context.Name = "TravelContext"
local function action(name: string, keys: { Enum.KeyCode }, run: () -> ())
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
action("ToggleTeleport", { Enum.KeyCode.T, Enum.KeyCode.ButtonY }, function()
	if not UserInputService:GetFocusedTextBox() then
		setMenu(not menu.Visible)
	end
end)
action("CloseTeleport", { Enum.KeyCode.ButtonB }, function()
	setMenu(false)
end)
context.Parent = Storage

local function showHint()
	hint.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showHint)
showHint()

local function resize()
	local size = gui.AbsoluteSize
	fit = math.clamp(math.min(size.X / (menuWidth + 40), size.Y / (HEIGHT + 30)), 0.4, 1.5)
	menuScale.Scale = fit
	sideScale.Scale = math.clamp(math.min(size.X, size.Y) / 600, 0.85, 1.5)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
local function widen()
	menuWidth = 42 + openFloors() * 309
	menu.Size = UDim2.fromOffset(menuWidth, HEIGHT)
	resize()
end
player:GetAttributeChangedSignal("Highest"):Connect(widen)
widen()

-- The button pops in once, a little after floor two opens. After that it only steps aside for
-- scenes.
local earned = false
local function showButton()
	local show = earned and not player:GetAttribute("InScene")
	side.Visible = show
	if not show then
		setMenu(false)
	end
end
player:GetAttributeChangedSignal("InScene"):Connect(showButton)
player.AttributeChanged:Connect(function()
	if menu.Visible then
		refresh()
	end
end)
task.spawn(function()
	while not player:GetAttribute("CanTravel") or player:GetAttribute("InScene") do
		player.AttributeChanged:Wait()
	end
	task.wait(T.buttonDelay)
	earned = true
	showButton()
	if side.Visible then
		grow(sideScale, 0, sideScale.Scale, 0.45)
		Sounds.play("bell", 1.25, 0.35)
	end
end)

-- The brass doors -------------------------------------------------------------------------------
local doors = screen("TravelDoors", 50, Enum.ScreenInsets.None)
doors.Enabled = false
local leaves: { Frame } = {}
-- One leaf in the pattern of the elevator's own doors: columns of diamonds and chevrons between
-- raised ribs, starting from the edge where the leaves meet.
local function drawLeaf(right: boolean, width: number, height: number)
	local leaf = box(doors, Color3.new(1, 1, 1), UDim2.new(), UDim2.fromOffset(width, height))
	leaf.ClipsDescendants = true
	leaf.Active = true
	shade(leaf, DOOR_TOP, DOOR_BOTTOM)
	local columnWidth = height / 5
	local rowHeight = columnWidth * 0.8
	local unit = columnWidth / 100
	local function piece(color: Color3, x: number, y: number, w: number, h: number, turn: number)
		-- x counts from the meeting edge.
		local item = box(
			leaf,
			color,
			UDim2.fromOffset(if right then x else width - x, y),
			UDim2.fromOffset(w, h)
		)
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Rotation = turn
	end
	for column = 0, math.ceil(width / columnWidth) - 1 do
		local middle = (column + 0.5) * columnWidth + 8 * unit
		for row = 0, math.ceil(height / rowHeight) do
			local y = (row + 0.4) * rowHeight
			for layerIndex, size in { 38, 34, 26, 9 } do
				local color = ({ DOOR_LINE, BRASS_LIT, TEAL, CREAM })[layerIndex]
				piece(color, middle, y, size * unit, size * unit, 45)
			end
			for _, tilt in { -1, 1 } do
				local x = middle + tilt * 11 * unit
				local turn = if right then tilt * 28 else -tilt * 28
				piece(BRASS, x, y + 38 * unit, 26 * unit, 3 * unit, turn)
			end
		end
		local rib = (column + 1) * columnWidth + 8 * unit
		piece(DOOR_LINE, rib, height / 2, 9 * unit, height, 0)
		piece(BRASS, rib, height / 2, 3 * unit, height, 0)
	end
	-- The lip where the leaves meet, with a dark seam.
	piece(BRASS_LIT, 5 * unit, height / 2, 10 * unit, height, 0)
	piece(DOOR_LINE, 11 * unit, height / 2, 3 * unit, height, 0)
	piece(INK, 0, height / 2, 3 * unit, height, 0)
	table.insert(leaves, leaf)
end

local shutNow = 0
local function setDoors(shut: number)
	shutNow = shut
	local width = doors.AbsoluteSize.X
	local half = math.ceil(width / 2)
	leaves[1].Position = UDim2.fromOffset(-half * (1 - shut), 0)
	leaves[2].Position = UDim2.fromOffset(width - half * shut, 0)
end
local function drawDoors()
	doors:ClearAllChildren()
	table.clear(leaves)
	local size = doors.AbsoluteSize
	drawLeaf(false, math.ceil(size.X / 2), size.Y)
	drawLeaf(true, math.ceil(size.X / 2), size.Y)
	setDoors(shutNow)
end
doors:GetPropertyChangedSignal("AbsoluteSize"):Connect(drawDoors)
drawDoors()

local function slide(from: number, to: number, seconds: number, easing: Enum.EasingDirection)
	local started = os.clock()
	repeat
		local k = math.min((os.clock() - started) / seconds, 1)
		local eased = TweenService:GetValue(k, Enum.EasingStyle.Quad, easing)
		setDoors(from + (to - from) * eased)
		RunService.PreRender:Wait()
	until k >= 1
end

local function rootNow(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Walking into the elevator opens the menu, and walking out closes it. Closed by hand, it stays
-- closed until the player walks in again. A first ride ends inside the car: that isn't walking in.
local inCar = false
RunService.PreRender:Connect(function()
	local root = rootNow()
	local at = if root then root.Position else Vector3.zero
	local inside = root ~= nil and Rules.inElevator(floorNow(), at.X, at.Y, at.Z)
	if inside ~= inCar then
		inCar = inside
		if side.Visible and not busy then
			setMenu(inside)
		end
	end
end)

-- The player's own zoom. Walls squeeze the camera in, so remember the farthest it has been since
-- they last zoomed.
local zoom, zoomedAt = 0, 0
local zoomKeys = {
	[Enum.KeyCode.I] = true,
	[Enum.KeyCode.O] = true,
	[Enum.KeyCode.ButtonR3] = true,
}
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomedAt = os.clock()
	end
end)
UserInputService.TouchPinch:Connect(function()
	zoomedAt = os.clock()
end)
UserInputService.InputEnded:Connect(function(input)
	if zoomKeys[input.KeyCode] then
		zoomedAt = os.clock()
	end
end)

-- After a scene the camera takes a moment to settle behind the player.
player:GetAttributeChangedSignal("InScene"):Connect(function()
	zoomedAt = os.clock()
end)

local PITCH = math.rad(26)
-- How far back Roblox puts the camera until the player zooms.
local USUAL_ZOOM = 12.5
local nearest, farthest = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
-- Where the last trip ended, while the camera still eases back from it.
local landed: { at: Vector3, time: number }? = nil
RunService.PreRender:Connect(function()
	local camera = workspace.CurrentCamera
	local root = rootNow()
	if busy or not root or player:GetAttribute("InScene") then
		return
	end
	if landed then
		-- Back to the player's own zoom as they walk into the room.
		local reach = T.landingZoom + (root.Position - landed.at).Magnitude * 1.5
		if reach >= zoom or os.clock() - landed.time > T.landingSeconds then
			landed = nil
			player.CameraMaxZoomDistance = farthest
			player.CameraMinZoomDistance = nearest
		else
			player.CameraMaxZoomDistance = reach
			player.CameraMinZoomDistance = reach
		end
		return
	end
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	distance = math.clamp(distance, nearest, farthest)
	zoom = if os.clock() - zoomedAt < 0.5 then distance else math.max(zoom, distance)
end)

-- Look into the room from close behind the character, so the elevator never blocks the view.
local function faceRoom(root: BasePart)
	local camera = workspace.CurrentCamera
	if zoom > T.landingZoom then
		player.CameraMinZoomDistance = nearest
		player.CameraMaxZoomDistance = T.landingZoom
		player.CameraMinZoomDistance = T.landingZoom
		landed = { at = root.Position, time = os.clock() }
	end
	local _, yaw = root.CFrame:ToOrientation()
	local angle = CFrame.fromOrientation(-PITCH, yaw, 0)
	local target = root.Position + Vector3.new(0, 1.5, 0)
	camera.CFrame = CFrame.new(target - angle.LookVector * math.min(zoom, T.landingZoom)) * angle
	camera.Focus = CFrame.new(target)
end

-- A returning player starts in front of the elevator too, so the first view is the same.
-- This script can start before the opening sets InScene, so wait for the scene to end.
task.spawn(function()
	while player:GetAttribute("InScene") ~= false do
		player:GetAttributeChangedSignal("InScene"):Wait()
	end
	local root = rootNow()
	local resumed = (player:GetAttribute("ResumeFloor") or 0) :: number
	if resumed > 0 and root and root.Position.Z < T.car.front then
		zoom = USUAL_ZOOM
		faceRoom(root)
	end
end)

local motor: AudioPlayer? = nil
local function hum(volume: number, seconds: number)
	local voice = motor or Sounds.motor()
	motor = voice
	TweenService:Create(voice, TweenInfo.new(seconds), { Volume = volume }):Play()
end

function travel(number: number)
	if busy or player:GetAttribute("InScene") or number == floorNow() then
		return
	end
	busy = true
	-- A scene: no sweeping, no prompts and no button until the doors open.
	player:SetAttribute("InScene", true)
	local root = rootNow()
	if root then
		root.Anchored = true
	end
	doors.Enabled = true
	hum(0.45, T.close)

	local started = os.clock()
	local answer: boolean? = nil
	task.spawn(function()
		local ok, moved = pcall(ask.InvokeServer, ask, number)
		answer = ok and moved == true
	end)
	slide(0, 1, T.close, Enum.EasingDirection.In)
	Sounds.play("jam", 1.5, 0.12)
	task.wait(started + T.ding - os.clock())
	while answer == nil and os.clock() - started < T.answerLimit do
		RunService.PreRender:Wait()
	end
	root = rootNow()
	if answer and root then
		-- The move can reach this device a moment after the answer.
		local spot = Balance.floors[number].arrive
		local place = Vector3.new(spot.x, spot.y, spot.z)
		while (root.Position - place).Magnitude > 6 and os.clock() - started < T.answerLimit do
			RunService.PreRender:Wait()
		end
		faceRoom(root)
	elseif root then
		root.Anchored = false
	end
	Sounds.play("bell", 1, 0.8)
	task.wait(started + T.close + T.shut - os.clock())
	hum(0, T.open)
	slide(1, 0, T.open, Enum.EasingDirection.Out)
	doors.Enabled = false
	busy = false
	player:SetAttribute("InScene", false)
end
