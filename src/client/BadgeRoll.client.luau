-- The badge machine: standing on the plate opens the roll menu. The server decides the badge at once;
-- the names then slide past the marker and stop on it, while the machine's eye stares at the player.
-- The press comes down as they stop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local BodyMoves = require(Storage.Shared:WaitForChild("BodyMoves"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local BadgeAudio = require(script.Parent:WaitForChild("BadgeAudio"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local BadgePress = require(script.Parent:WaitForChild("BadgePress"))
local BadgeShow = require(script.Parent:WaitForChild("BadgeShow"))
local Bodies = require(script.Parent:WaitForChild("Bodies"))
local Clips = require(script.Parent:WaitForChild("Clips"))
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
local places: { [string]: number } = {}
for index, badge in rules.badges do
	places[badge.key] = index
end
-- From 0 for the everyday badges to 1 for the rare half of the list.
local function strengthOf(key: string): number
	return BadgeAudio.strength(places[key])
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
type Plate = {
	frame: Frame,
	size: UIScale,
	stroke: UIStroke,
	name: TextLabel,
	odds: TextLabel,
	key: string,
}
local plates: { Plate } = {}
for index = 1, LAST + BESIDE do
	local middle = (index - 1) * (PLATE + GAP) + PLATE / 2
	local frame = box(
		track,
		rgb(42, 33, 27),
		UDim2.fromOffset(middle, ROW / 2),
		UDim2.fromOffset(PLATE, ROW - 18)
	)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local size = Instance.new("UIScale")
	size.Parent = frame
	round(frame, UDim.new(0, 6))
	local name = write(frame, "", 17, Kit.CREAM)
	name.Position = UDim2.fromOffset(4, 11)
	name.Size = UDim2.new(1, -8, 0, 24)
	name.TextWrapped = false
	local odds = write(frame, "", 14, rgb(203, 184, 148))
	odds.Position = UDim2.fromOffset(4, 37)
	odds.Size = UDim2.new(1, -8, 0, 20)
	plates[index] = {
		frame = frame,
		size = size,
		stroke = outline(frame, Kit.BRASS, 2.5),
		name = name,
		odds = odds,
		key = "trainee",
	}
end
local GOLD = rgb(255, 214, 128)
local marker = box(window, GOLD, UDim2.fromScale(0.5, 0), UDim2.new(0, 4, 1, 0))
marker.AnchorPoint = Vector2.new(0.5, 0)
marker.ZIndex = 5
for _, edge in { 0, 1 } do
	local tip = box(marker, GOLD, UDim2.fromScale(0.5, edge), UDim2.fromOffset(15, 15))
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Rotation = 45
end

-- Plates swell as they pass the marker. Once they have stopped, `won` (0 to 1) lifts the one at the
-- marker further, lets the others fade, and clears the line off its name.
local function moveTo(place: number, won: number)
	local middle = (place - 1) * (PLATE + GAP) + PLATE / 2
	track.Position = UDim2.new(0.5, -middle, 0, 0)
	marker.BackgroundTransparency = math.clamp(won, 0, 1)
	local first = math.max(math.floor(place) - BESIDE - 1, 1)
	for index = first, math.min(first + 2 * BESIDE + 3, #plates) do
		local plate = plates[index]
		local near = math.max(1 - math.abs(index - place), 0)
		local ours = near > 0.5
		plate.size.Scale = 0.94 + 0.12 * near + (if ours then 0.1 * won else 0)
		plate.frame.ZIndex = if ours then 2 else 1
		local faded = if ours then 0 else 0.6 * math.clamp(won, 0, 1)
		plate.frame.BackgroundTransparency = faded
		plate.name.TextTransparency, plate.odds.TextTransparency = faded, faded
		plate.stroke.Transparency = faded
	end
end

local chances = BadgeBook.chances()
local function fill(plate: Plate, key: string, rolledChance: number?)
	local index = places[key]
	local color = BadgeBook.color(key)
	plate.key = key
	plate.name.Text = if BadgeBook.count(key) > 0 then rules.badges[index].name else "? ? ?"
	BadgeBook.paint(plate.name, key)
	plate.stroke.Color = color
	plate.odds.Text = if index == 1 then "Common" else Luck.odds(rolledChance or chances[index])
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

local show = BadgeShow.new(gui, Vector2.new(PLATE, ROW - 18))

local fit = 1
local function resize()
	local size = gui.AbsoluteSize
	fit = math.clamp(math.min(size.X / 1000, size.Y / 780), 0.72, 1.6)
	menuScale.Scale = fit
	show.resize(fit, 12 + (HEIGHT - 12 - ROW / 2) * fit, 12 + (HEIGHT + 64) * fit)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

local press = BadgePress.new(workspace:WaitForChild("FloorFour"))

-- The body --------------------------------------------------------------------------------------
-- A look up at the eye, a duck for the blow, and then the badge: a glance and a shrug, or a throw
-- backwards and a hand in the air.
local common, rare = Clips.get("BadgeCommon"), Clips.get("BadgeRare")
local MACHINE = CFrame.new() -- the machine is towards -Z
type Rolls = { last: BodyMoves.Roll?, now: BodyMoves.Roll }
local rolls: { [Player]: Rolls } = {}
local function react(whose: Player, key: string, seconds: number)
	if places[key] then
		local before = rolls[whose]
		rolls[whose] = {
			last = before and before.now,
			now = BodyMoves.roll(os.clock(), seconds, strengthOf(key)),
		}
	end
end
Players.PlayerRemoving:Connect(function(whose)
	rolls[whose] = nil
end)

local function frameOf(whose: Player): (Clips.Clip?, number, BodyMoves.Roll?)
	local mine = rolls[whose]
	if not mine then
		return nil, 0, nil
	end
	local now = os.clock()
	local doing = BodyMoves.playing(mine.last, mine.now, now, rare.frames)
	return if doing.rare then rare else common, BodyMoves.badgeFrame(doing, now), doing
end
Bodies.add("badge", 20, function(who, dt)
	if who.floor ~= 4 or who.speed > 1.5 or not rolls[who.player] then
		return nil
	end
	local at = who.root.Position
	if not FloorFour.onPlate(rules, { x = at.X, y = at.Y, z = at.Z }) then
		return nil
	end
	local clip, frame, doing = frameOf(who.player)
	if not clip or not doing or frame >= clip.frames - 1 then
		return nil
	end
	if who.own and frame < clip.marks.blow then
		-- Face the machine.
		who.root.CFrame = who.root.CFrame:Lerp(MACHINE + at, math.min(1, dt * 6))
	end
	return { key = doing, pose = Clips.pose(clip, frame, false), lower = 1, upper = 1 }
end)

-- Where the badge flies to, and where it is while a hand still has it. A rare one is caught with both.
local function catch(): (Vector3?, CFrame?)
	local who = Bodies.of(player)
	local clip, frame = frameOf(player)
	local palm = who and who.skeleton.palm("Right")
	if not who or who.doing ~= "badge" or not clip or not palm then
		return nil, nil
	end
	local at = palm.Position
	local left = who.skeleton.palm("Left")
	if clip == rare and left and frame < 100 then
		at = at:Lerp(left.Position, 0.5)
	end
	local letsGo = if clip == rare then rare.frames - 1 else 105
	local held = who.root.CFrame.Rotation * CFrame.Angles(math.rad(80), 0, 0)
		+ at
		+ who.root.CFrame.LookVector * -0.12
	return at,
		if BodyMoves.catching(rolls[player].last, os.clock(), frame, letsGo) then held else nil
end

-- Rolling -------------------------------------------------------------------------------------
type Slide = {
	key: string,
	new: boolean,
	chance: number,
	started: number,
	-- When the names stop, and when the machine can roll again.
	stops: number,
	ready: number,
	last: number,
	drew: boolean,
	-- Where on the winning plate the marker comes to rest, before the blow knocks it to the middle.
	rest: number,
}
local slide: Slide? = nil
local readyAt = 0
local resultUntil = 0
-- When the last names stopped: the menu takes the blow too.
local landedAt = 0
local rested = 0
-- Each passing plate flicks the marker.
local flick, ticked = 0, 0

local function land(now: number)
	local done = slide
	if not done then
		return
	end
	slide = nil
	BadgeBook.land()
	press.hit(now)
	landedAt, rested = now, done.rest
	chances = BadgeBook.chances()
	for index = LAST - BESIDE, LAST + BESIDE do
		fill(plates[index], plates[index].key, if index == LAST then done.chance else nil)
	end
	local strength = strengthOf(done.key)
	local index = places[done.key]
	show.land({
		key = done.key,
		name = rules.badges[index].name,
		odds = if index == 1 then "Common" else Luck.odds(done.chance),
		new = done.new,
		strength = strength,
	}, now)
	resultUntil = now + 2.5
	-- Keep the contact exactly on the blow. The room rings longer than the
	-- return stroke, so a fast Auto roll can begin under the previous tail.
	if done.drew then
		Sounds.voice("draw"):Stop()
		task.delay(0.08, Sounds.onFloor, 4, "sigh", 1, 1)
	end
	Sounds.play(
		"stamp",
		1.06 - 0.32 * strength + 0.07 * (math.random() - 0.5),
		0.18 + 0.29 * strength
	)
	if strength > 0 then
		Sounds.play("ironRoom", 0.98 - 0.16 * strength, strength)
	end
	for _, note in BadgeAudio.notes(index, done.new) do
		task.delay(note.after, Sounds.onFloor, 4, "tine", note.pitch, note.volume)
	end
end

rolled.OnClientEvent:Connect(function(key: string, new: boolean, seconds: number, chance: number)
	local now = os.clock()
	land(now) -- a new roll never waits for the last one
	chances = BadgeBook.chances()
	for index = 1, FIRST + BESIDE do
		fill(plates[index], plates[LAST - FIRST + index].key)
	end
	BadgeBook.start(key, new)
	for index = FIRST + BESIDE + 1, #plates do
		fill(
			plates[index],
			if index == LAST then key else anyKey(),
			if index == LAST then chance else nil
		)
	end
	moveTo(FIRST, 0)
	ticked = now
	Sounds.play("pawl", 0.82, 0.48)
	slide = {
		key = key,
		new = new,
		chance = chance,
		started = now,
		stops = now + seconds * SLIDE,
		ready = now + seconds,
		last = FIRST,
		drew = false,
		rest = (if math.random() < 0.5 then -1 else 1) * (0.12 + 0.22 * math.random()),
	}
	readyAt = now + seconds
	local badge = rules.badges[places[key]]
	press.roll(key, badge.name, strengthOf(key), now + seconds * SLIDE, seconds)
	react(player, key, seconds)
end)

local function canPay(): boolean
	return (tonumber(player:GetAttribute("Cash")) or 0) >= rules.rollCost
end
local function refuse()
	Sounds.play("deny")
	footer.Text = "Not enough coins"
end
local squash = 0
local function pressRoll()
	if os.clock() < readyAt or player:GetAttribute("AutoRoll") then
		return
	elseif canPay() then
		squash = 1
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
player:GetAttributeChangedSignal("Cash"):Connect(function()
	if menu.Visible and canPay() then
		showPrice()
	end
end)

-- Something to look at before the first roll.
local function deal()
	chances = BadgeBook.chances()
	for index = LAST - BESIDE, LAST + BESIDE do
		fill(plates[index], anyKey())
	end
	moveTo(LAST, 0)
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
-- stays where it is. It closes in while the names slide, and the blow throws it back.
local RISE = 1.2
local risen = 0
local FOV = workspace.CurrentCamera.FieldOfView
local zoomed = 0
local function moveView(up: boolean, jolt: number, zoom: number, dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or not head then
		return
	end
	local camera = workspace.CurrentCamera
	if up and zoomed ~= zoom then
		camera.FieldOfView = FOV + zoom
		zoomed = zoom
	elseif not up and zoomed ~= 0 then
		camera.FieldOfView = FOV
		zoomed = 0
	end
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

-- While the names slide and the notes after the blow ring, the background music steps back.
local RING = 1.6
local rolling = false
local function setRolling(now: boolean)
	if now ~= rolling then
		rolling = now
		player:SetAttribute("Rolling", now)
	end
end

local dealt = false
RunService.PreRender:Connect(function(dt)
	local here = player:GetAttribute("Floor") == 4
	local audible = here
		and not player:GetAttribute("InScene")
		and not player:GetAttribute("Loading")
	Sounds.badgeRoom(audible)
	if not here and not slide and not menu.Visible and risen == 0 then
		setRolling(false)
		show.update(os.clock(), dt, false)
		return
	end
	local now = os.clock()
	setRolling(slide ~= nil or (landedAt > 0 and now - landedAt < RING))
	local at = onPlate()
	local open = at ~= nil and player:GetAttribute("OpenMenu") == nil
	if open ~= menu.Visible then
		menu.Visible = open
		context.Enabled = open
		player:SetAttribute("AtBadgeMachine", open)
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
	squash *= math.exp(-dt * 12)
	roll.button.Position = UDim2.fromOffset(12, 110 + 5 * squash)

	if slide then
		if not at then
			-- Whoever walks off sees at once what they got.
			land(now)
		else
			local k = math.clamp((now - slide.started) / (slide.stops - slide.started), 0, 1)
			-- Draw breath with the ram. Leaving the plate early skips the wind-up.
			if audible and k >= 0.5 and k < 0.84 and not slide.drew then
				local speed = BadgeAudio.drawSpeed(places[slide.key], slide.stops - slide.started)
				if speed then
					slide.drew = true
					Sounds.play("draw", speed)
				end
			end
			-- Back a little, a rush, and a long crawl to the last plate.
			local eased = 1 - (1 - math.clamp((k - 0.07) / 0.93, 0, 1)) ^ 3.4
			local dip = 0.4 * math.sin(math.pi * math.clamp(k / 0.14, 0, 1))
			local place = FIRST - dip + (LAST + slide.rest - FIRST) * eased
			moveTo(place, 0)
			local passed = math.round(place)
			if passed ~= slide.last then
				slide.last = passed
				flick = 1
				-- The slower they pass, the clearer each click.
				if menu.Visible and now - ticked > 0.035 then
					local clear = math.clamp((now - ticked) / 0.25, 0, 1)
					local pitch = 1.09 - 0.24 * clear + 0.12 * (math.random() - 0.5)
					Sounds.play("pawl", pitch, 0.18 + 0.76 * clear)
					ticked = now
				end
			end
			if k > 0.3 then
				show.leave(now)
			end
			if k >= 1 then
				land(now)
			end
		end
	end
	show.update(now, dt, (open or (at == nil and now < resultUntil)) and resultUntil > 0)
	if not open and now >= resultUntil and not at then
		resultUntil = 0
	end

	-- The blow goes through the machine, the menu and the view.
	local since = now - landedAt
	if not slide and landedAt > 0 and since < 1.5 then
		-- It knocks the plate to the middle, and the plate jumps.
		local off = rested * math.exp(-since * 16) * math.cos(since * 30)
		moveTo(LAST + off, 1 + 1.4 * math.exp(-since * 11) * math.cos(since * 24))
	end
	flick *= math.exp(-dt * 16)
	marker.Position = UDim2.new(0.5, -9 * flick, 0, 0)
	local drop = 9 * math.exp(-since * 13) * math.cos(since * 34)
	menu.Position = UDim2.new(0.5, 0, 1, -12 + (if since < 0.6 then drop * fit else 0))
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local seen = if at and head then head.Position else nil
	local palm, held = catch()
	local kick = press.update(
		now,
		dt,
		if slide or since < 0.8 then seen else nil,
		if head and here then palm or head.Position - Vector3.new(0, 1.6, 0) else nil,
		held
	)
	local zoom = 0
	if slide then
		zoom = -5 * math.clamp((now - slide.started) / (slide.stops - slide.started), 0, 1) ^ 2
	elseif landedAt > 0 and since < 1.5 then
		zoom = -5 * math.exp(-since * 14)
			+ 3 * math.exp(-since * 6) * math.sin(math.min(since * 14, math.pi))
	end
	moveView(at ~= nil, kick, zoom, dt)
end)
