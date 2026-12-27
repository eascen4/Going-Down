-- The badge machine: standing on the plate opens the roll menu. The server decides the badge at once;
-- the names then slide past the marker and stop on it, while the machine's eye stares at the player.
-- The press comes down as they stop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local askRoll = Storage:WaitForChild("RollBadge") :: RemoteEvent
local askAuto = Storage:WaitForChild("AutoRollBadges") :: RemoteEvent
local rolled = Storage:WaitForChild("BadgeRolled") :: RemoteEvent
local player = Players.LocalPlayer
local rules = Balance.floorFour
local box, round, outline, write = Kit.box, Kit.round, Kit.outline, Kit.write
local rgb = Color3.fromRGB

-- How much of a roll's time the names slide. The rest is for reading the result.
local SLIDE = 0.8
-- Seconds the press takes down, and back up.
local DOWN, UP = 0.09, 0.45

local places: { [string]: number } = {}
for index, badge in rules.badges do
	places[badge.key] = index
end
-- From 0 for the everyday badges to 1 for the rare half of the list.
local function strengthOf(key: string): number
	return math.clamp((places[key] - 3) / 9, 0, 1)
end

-- The menu ------------------------------------------------------------------------------------
local WIDTH, HEIGHT = 620, 206
local gui = Kit.screen("BadgeRoll", 4, Enum.ScreenInsets.DeviceSafeInsets)
local menu = box(gui, Color3.new(1, 1, 1), UDim2.new(), UDim2.fromOffset(WIDTH, HEIGHT))
menu.Name = "Menu"
menu.AnchorPoint = Vector2.new(0.5, 1)
menu.Position = UDim2.new(0.5, 0, 1, -12)
menu.Active = true
menu.Visible = false
round(menu, UDim.new(0, 9))
Kit.shade(menu, rgb(36, 29, 25), Kit.WOOD)
outline(menu, Kit.BRASS, 3)
local menuScale = Instance.new("UIScale")
menuScale.Parent = menu

-- The names: a row of plates behind a window, and a marker in its middle.
local PLATE, GAP, ROW = 152, 8, 86
local window = box(menu, rgb(13, 10, 8), UDim2.fromOffset(12, 12), UDim2.new(1, -24, 0, ROW))
window.ClipsDescendants = true
round(window, UDim.new(0, 6))
local track = box(window, Kit.INK, UDim2.new(), UDim2.fromScale(1, 1))
track.BackgroundTransparency = 1
-- Where the marker is on the row when a roll starts and ends. A roll begins with the plates the last
-- one ended on, so the row never jumps.
local FIRST, LAST, BESIDE = 3, 26, 2
type Plate = { stroke: UIStroke, name: TextLabel, odds: TextLabel, key: string }
local plates: { Plate } = {}
for index = 1, LAST + BESIDE do
	local left = (index - 1) * (PLATE + GAP)
	local frame =
		box(track, rgb(42, 33, 27), UDim2.fromOffset(left, 9), UDim2.fromOffset(PLATE, ROW - 18))
	round(frame, UDim.new(0, 6))
	local name = write(frame, "", 17, Kit.CREAM)
	name.Position = UDim2.fromOffset(4, 11)
	name.Size = UDim2.new(1, -8, 0, 24)
	name.TextWrapped = false
	local odds = write(frame, "", 14, rgb(203, 184, 148))
	odds.Position = UDim2.fromOffset(4, 37)
	odds.Size = UDim2.new(1, -8, 0, 20)
	plates[index] =
		{ stroke = outline(frame, Kit.BRASS, 2.5), name = name, odds = odds, key = "trainee" }
end
local marker = box(window, rgb(255, 214, 128), UDim2.fromScale(0.5, 0), UDim2.new(0, 4, 1, 0))
marker.AnchorPoint = Vector2.new(0.5, 0)
local function moveTo(place: number)
	local middle = (place - 1) * (PLATE + GAP) + PLATE / 2
	track.Position = UDim2.new(0.5, -middle, 0, 0)
end

local chances = BadgeBook.chances()
local function fill(plate: Plate, key: string)
	local index = places[key]
	local color = BadgeBook.color(key)
	plate.key = key
	plate.name.Text = if BadgeBook.count(key) > 0 then rules.badges[index].name else "? ? ?"
	BadgeBook.paint(plate.name, key)
	plate.stroke.Color = color
	plate.odds.Text = if index == 1 then "Common" else Luck.odds(chances[index])
end
-- The plates that pass have the true odds, so they never promise more than the machine gives.
local function anyKey(): string
	local left = math.random()
	for index, chance in chances do
		left -= chance
		if left < 0 then
			return rules.badges[index].key
		end
	end
	return rules.badges[1].key
end

type Choice = { button: TextButton, label: TextLabel, hint: TextLabel }
local function choice(name: string, x: number, width: number, top: Color3, low: Color3): Choice
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.Position = UDim2.fromOffset(x, 110)
	button.Size = UDim2.fromOffset(width, 54)
	button.Parent = menu
	round(button, UDim.new(0, 7))
	Kit.shade(button, top, low)
	outline(button, Kit.BRASS, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local label = write(button, name, 24, Kit.CREAM)
	label.Size = UDim2.fromScale(1, 1)
	local hint = write(button, "", 14, Kit.CREAM)
	hint.Position = UDim2.new(1, -34, 0, 4)
	hint.Size = UDim2.fromOffset(30, 18)
	return { button = button, label = label, hint = hint }
end
local roll = choice("Roll", 12, 400, rgb(239, 180, 90), rgb(182, 118, 44))
local auto = choice("Auto", 420, 188, rgb(128, 36, 32), rgb(70, 18, 18))
local footer = write(menu, "", 16, rgb(207, 169, 104))
footer.Position = UDim2.fromOffset(12, 171)
footer.Size = UDim2.new(1, -24, 0, 26)

local function showHints()
	local input = UserInputService.PreferredInput
	local pad = input == Enum.PreferredInput.Gamepad
	local keys = input == Enum.PreferredInput.KeyboardAndMouse
	roll.hint.Text = if pad then "X" elseif keys then "E" else ""
	auto.hint.Text = if pad then "R1" elseif keys then "R" else ""
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showHints)
showHints()

-- The result, large above the menu.
local result = box(gui, Kit.INK, UDim2.new(), UDim2.fromOffset(WIDTH, 100))
result.Name = "Result"
result.BackgroundTransparency = 1
result.AnchorPoint = Vector2.new(0.5, 1)
result.Visible = false
local resultScale = Instance.new("UIScale")
resultScale.Parent = result
local isNew = write(result, "New badge!", 18, Kit.AMBER)
isNew.Size = UDim2.new(1, 0, 0, 22)
local resultName = write(result, "", 46, Kit.CREAM)
resultName.Position = UDim2.fromOffset(0, 22)
resultName.Size = UDim2.new(1, 0, 0, 50)
local resultOdds = write(result, "", 20, Kit.CREAM)
resultOdds.Position = UDim2.fromOffset(0, 73)
resultOdds.Size = UDim2.new(1, 0, 0, 24)

local fit = 1
local function resize()
	local size = gui.AbsoluteSize
	fit = math.clamp(math.min(size.X / 1000, size.Y / 780), 0.72, 1.6)
	menuScale.Scale = fit
	resultScale.Scale = fit
	result.Position = UDim2.new(0.5, 0, 1, -12 - (HEIGHT + 14) * fit)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

-- The machine ---------------------------------------------------------------------------------
local room = workspace:WaitForChild("FloorFour")
local machine = room:WaitForChild("BadgeMachine")
local eye = machine:WaitForChild("Eye") :: BasePart
local lamp = room:WaitForChild("Lights"):FindFirstChild("PressLight", true)
local light = lamp and (lamp:FindFirstChildWhichIsA("Light", true) :: Light?)
local calm = if light then { color = light.Color, brightness = light.Brightness } else nil

-- What goes down with the press, and what turns with the eye.
type Rest = { part: BasePart, at: CFrame }
local function parts(names: { string }): { Rest }
	local found: { Rest } = {}
	for _, name in names do
		local part = machine:FindFirstChild(name) :: BasePart?
		if part then
			table.insert(found, { part = part, at = part.CFrame })
		end
	end
	return found
end
local press, gaze =
	parts({ "Ram", "RamBlock", "Stamp" }),
	parts({ "Eye", "EyeRim", "EyeIris", "EyeGlow", "EyePupil", "EyeShine", "Iris", "Pupil" })
local stroke = tonumber(machine:GetAttribute("Stroke")) or 2.35

local function setPress(down: number)
	for _, item in press do
		item.part.CFrame = item.at - Vector3.new(0, stroke * down, 0)
	end
end
-- It faces the room; `ahead` is where it looks from there.
local socket = CFrame.new(eye.Position)
local looking = Vector3.zAxis
local function look(ahead: Vector3)
	looking = ahead.Unit
	local turn = CFrame.lookAt(Vector3.zero, -looking)
	for _, item in gaze do
		item.part.CFrame = socket * turn * socket:ToObjectSpace(item.at)
	end
end

-- Rolling -------------------------------------------------------------------------------------
type Slide = {
	key: string,
	new: boolean,
	started: number,
	-- When the names stop, and when the machine can roll again.
	stops: number,
	ready: number,
	last: number,
}
local slide: Slide? = nil
local readyAt = 0
local pressed: { at: number, strength: number, color: Color3 }? = nil
local resultUntil = 0

local function strike(at: number, key: string)
	pressed = { at = at, strength = strengthOf(key), color = BadgeBook.color(key) }
end

local function land(now: number)
	local done = slide
	if not done then
		return
	end
	slide = nil
	BadgeBook.land()
	moveTo(LAST)
	chances = BadgeBook.chances()
	for index = LAST - BESIDE, LAST + BESIDE do
		fill(plates[index], plates[index].key)
	end
	local strength = strengthOf(done.key)
	local index = places[done.key]
	isNew.Visible = done.new
	resultName.Text = rules.badges[index].name
	BadgeBook.paint(resultName, done.key)
	resultOdds.Text = if index == 1 then "Common" else Luck.odds(chances[index])
	resultUntil = now + 2.5
	Kit.grow(resultScale, fit * (1.2 + 0.5 * strength), fit, 0.22)
	-- Stand-in sounds: harder for rarer badges, light enough for Auto.
	Sounds.play("thump", 1.1 - 0.4 * strength, 0.2 + 0.8 * strength)
	if strength > 0 then
		Sounds.play("jam", 0.9 - 0.3 * strength, 0.6 * strength)
	end
	if done.new then
		Sounds.play("bell", 1.3, 0.35)
	end
end

rolled.OnClientEvent:Connect(function(key: string, new: boolean, seconds: number)
	local now = os.clock()
	land(now) -- a new roll never waits for the last one
	chances = BadgeBook.chances()
	for index = 1, FIRST + BESIDE do
		fill(plates[index], plates[LAST - FIRST + index].key)
	end
	BadgeBook.start(key, new)
	for index = FIRST + BESIDE + 1, #plates do
		fill(plates[index], if index == LAST then key else anyKey())
	end
	moveTo(FIRST)
	slide = {
		key = key,
		new = new,
		started = now,
		stops = now + seconds * SLIDE,
		ready = now + seconds,
		last = FIRST,
	}
	readyAt = now + seconds
end)

local function canPay(): boolean
	return (tonumber(player:GetAttribute("Cash")) or 0) >= rules.rollCost
end
local function refuse()
	Sounds.play("deny")
	footer.Text = "Not enough coins"
end
local function pressRoll()
	if os.clock() < readyAt or player:GetAttribute("AutoRoll") then
		return
	elseif canPay() then
		askRoll:FireServer()
	else
		refuse()
	end
end
local function pressAuto()
	local on = player:GetAttribute("AutoRoll") == true
	if on or canPay() then
		Sounds.play("press", if on then 1.1 else 1.3, 0.35)
		askAuto:FireServer(not on)
	else
		refuse()
	end
end
roll.button.Activated:Connect(pressRoll)
auto.button.Activated:Connect(pressAuto)
local context = Instance.new("InputContext")
context.Name = "BadgeRollContext"
context.Enabled = false
Kit.action(context, "RollBadge", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }, pressRoll)
Kit.action(context, "AutoRollBadges", { Enum.KeyCode.R, Enum.KeyCode.ButtonR1 }, pressAuto)
context.Parent = Storage

local function showPrice()
	footer.Text = `{Format.number(rules.rollCost)} coins a roll     Luck ×{string.format(
		"%.2f",
		BadgeBook.rollLuck()
	)}`
end
local function showAuto()
	auto.label.Text = if player:GetAttribute("AutoRoll") then "Auto: On" else "Auto: Off"
end
player:GetAttributeChangedSignal("AutoRoll"):Connect(showAuto)
showAuto()
BadgeBook.changed:Connect(showPrice)

-- Something to look at before the first roll.
local function deal()
	chances = BadgeBook.chances()
	for index = LAST - BESIDE, LAST + BESIDE do
		fill(plates[index], anyKey())
	end
	moveTo(LAST)
end

local function onPlate(): Vector3?
	if player:GetAttribute("Floor") ~= 4 or player:GetAttribute("InScene") then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = root and root.Position
	return if at and FloorFour.onPlate(rules, { x = at.X, y = at.Y, z = at.Z }) then at else nil
end

-- On the plate the view rises, so the eye at the top of the machine is in it. In first person it
-- stays where it is. Rare badges also shake it.
local RISE = 3
local risen = 0
local function moveView(up: boolean, jolt: number, dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or not head then
		return
	end
	local camera = workspace.CurrentCamera
	local behind = (camera.CFrame.Position - head.Position).Magnitude > 5
	local goal = if up and behind then RISE else 0
	risen += (goal - risen) * (1 - math.exp(-dt * 4))
	if goal == 0 and risen < 0.01 then
		risen = 0
	end
	local offset = Vector3.new(0, risen + jolt, 0)
	if humanoid.CameraOffset ~= offset then
		humanoid.CameraOffset = offset
	end
end

local dealt = false
RunService.PreRender:Connect(function(dt)
	local here = player:GetAttribute("Floor") == 4
	if not here and not slide and not menu.Visible and not pressed and risen == 0 then
		result.Visible = false
		return
	end
	local now = os.clock()
	local at = onPlate()
	local open = at ~= nil and player:GetAttribute("OpenMenu") == nil
	if open ~= menu.Visible then
		menu.Visible = open
		context.Enabled = open
		if open then
			if not dealt then
				dealt = true
				if not slide then
					deal()
				end
			end
			showPrice()
			Kit.grow(menuScale, fit * 0.92, fit, 0.16)
		end
	end
	local waits = now < readyAt or player:GetAttribute("AutoRoll") == true
	roll.label.TextTransparency = if waits then 0.55 else 0
	roll.button.BackgroundTransparency = if waits then 0.45 else 0

	if slide then
		if not at then
			-- Whoever walks off sees at once what they got.
			strike(now - DOWN, slide.key)
			land(now)
		else
			local k = math.clamp((now - slide.started) / (slide.stops - slide.started), 0, 1)
			local place = FIRST + (LAST - FIRST) * (1 - (1 - k) ^ 3)
			moveTo(place)
			local passed = math.round(place)
			if passed ~= slide.last then
				slide.last = passed
				if menu.Visible then
					Sounds.play("press", 2.4, 0.07)
				end
			end
			if now >= slide.stops - DOWN and not pressed then
				strike(slide.stops - DOWN, slide.key)
			end
			if k >= 1 then
				land(now)
			end
		end
	end
	result.Visible = (open or (at == nil and now < resultUntil)) and resultUntil > 0
	if not open and now >= resultUntil and not at then
		resultUntil = 0
	end

	-- The press, the light on it, and a jolt for the rare ones.
	local jolt = 0
	if pressed then
		local t = now - pressed.at
		local down = if t < DOWN
			then (t / DOWN) ^ 2
			else 1 - math.clamp((t - DOWN - 0.08) / UP, 0, 1) ^ 2
		setPress(math.clamp(down, 0, 1))
		local after = math.max(t - DOWN, 0)
		local fade = if t < DOWN then 0 else pressed.strength * math.exp(-after * 3)
		if light and calm then
			light.Color = calm.color:Lerp(pressed.color, math.min(fade * 1.2, 1))
			light.Brightness = calm.brightness * (1 + 1.6 * fade)
		end
		jolt = if fade > 0.02 then 0.35 * fade * math.sin(after * 55) else 0
		if t > DOWN + 0.08 + UP and fade <= 0.02 then
			pressed = nil
			setPress(0)
			if light and calm then
				light.Color, light.Brightness = calm.color, calm.brightness
			end
		end
	end

	moveView(at ~= nil, jolt, dt)

	-- The eye: on the player while the names slide, otherwise drifting over the room.
	local wish: Vector3
	if slide and at then
		wish = (at + Vector3.new(0, 1.8, 0) - socket.Position).Unit
	else
		local t = os.clock() * 0.16
		wish = Vector3.new(0.7 * math.noise(t, 1), -0.45 + 0.3 * math.noise(t, 7), 1).Unit
	end
	look(looking:Lerp(wish, 1 - math.exp(-dt * (if slide then 14 else 1.5))))
end)
