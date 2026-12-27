-- The opening, seen through the player's eyes from inside the elevator: the doors open on the
-- dark lobby and close, it drops a floor, jams, and opens on the vending machine.
-- The lobby stands straight above floor one with its own car. Neither car moves: doors, light,
-- sound and a shaking view make the ride, and the view changes cars while everything is dark.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local T = Balance.opening

local rgb = Color3.fromRGB
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
player:SetAttribute("InScene", true)

-- Studs from floor one up to the lobby.
local LIFT = Vector3.new(0, 40, 0)
-- Where the eyes are in floor one's car, facing the doors.
local EYE = CFrame.lookAt(Vector3.new(0, 5, 26.6), Vector3.new(0, 4.6, 0))
-- How far the player may look away from the scene, in radians.
local LOOK_YAW, LOOK_PITCH = math.rad(38), math.rad(22)
-- Where the normal camera takes over: its tilt, and the farthest it fits inside the car.
local PITCH, CAR_BACK = math.rad(26), 29.2

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local lobby = workspace:WaitForChild("Lobby")
local floor = workspace:WaitForChild("FloorOne")

-- The cars ------------------------------------------------------------------------------------
type Door = { model: Model, open: CFrame, shut: CFrame }
type Lamp = { light: Light, full: number }
type Glass = { part: BasePart, full: Color3 }
type Car = { doors: { Door }, shut: number, lamps: { Lamp }, glass: { Glass }, power: number }

local function setDoors(car: Car, shut: number)
	car.shut = shut
	for _, door in car.doors do
		door.model:PivotTo(door.open:Lerp(door.shut, shut))
	end
end

-- 1 is as bright as the car stands in the place, 0 is dark.
local function setPower(car: Car, power: number)
	car.power = power
	for _, lamp in car.lamps do
		lamp.light.Brightness = lamp.full * power
	end
	for _, glass in car.glass do
		glass.part.Color = rgb(26, 18, 12):Lerp(glass.full, power)
	end
end

local function newCar(elevator: Instance): Car
	local car: Car = { doors = {}, shut = 0, lamps = {}, glass = {}, power = 1 }
	local sides: { [string]: number } = { DoorLeft = 1, DoorRight = -1 }
	for name, side in sides do
		local model = elevator:WaitForChild(name) :: Model
		-- Saved open; each leaf slides 3.25 studs to meet the other in the middle.
		local open = model:GetPivot()
		local shut = open + Vector3.new(3.25 * side, 0, 0)
		table.insert(car.doors, { model = model, open = open, shut = shut })
	end
	for _, item in elevator:GetDescendants() do
		if item:IsA("Light") then
			table.insert(car.lamps, { light = item, full = item.Brightness })
		elseif item:IsA("BasePart") and (item.Name == "Crystal" or item.Name == "LampGlow") then
			table.insert(car.glass, { part = item, full = item.Color })
		end
	end
	setDoors(car, 1)
	return car
end
local upper = newCar(lobby:WaitForChild("Elevator"))
local lower = newCar(floor:WaitForChild("Elevator"))
local bottom = newCar(workspace:WaitForChild("FloorTwo"):WaitForChild("Elevator"))
local deepest = newCar(workspace:WaitForChild("FloorThree"):WaitForChild("Elevator"))

-- Runs a change every frame for some seconds, from 0 to 1.
local function over(seconds: number, change: (number) -> ())
	local started = os.clock()
	repeat
		local k = math.min((os.clock() - started) / seconds, 1)
		change(k)
		RunService.PreRender:Wait()
	until k >= 1
end
local function smooth(k: number): number
	return TweenService:GetValue(k, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- A stuck door stutters on the way.
local function slideDoors(car: Car, to: number, seconds: number, stutter: boolean?)
	local from = car.shut
	over(seconds, function(k)
		local moved = if stutter
			then math.clamp(k + 0.06 * math.sin(k * 23) * (1 - k), 0, 1)
			else smooth(k)
		setDoors(car, from + (to - from) * moved)
	end)
end

-- Quick drops, then the light settles.
local function flicker(car: Car, times: number, after: number)
	local before = car.power
	for _ = 1, times do
		setPower(car, 0)
		task.wait(0.04 + math.random() * 0.07)
		setPower(car, math.max(before, after))
		task.wait(0.05 + math.random() * 0.13)
	end
	setPower(car, after)
end

-- The player's eyes ---------------------------------------------------------------------------
local FOV = camera.FieldOfView
local eye = EYE + LIFT
local active = true
-- While true, the view drifts back to the important thing ahead.
local focus = true
local yaw, pitch, stick = 0, 0, Vector2.zero
local shake, lean = 0, 0
-- A blow throws the head off; a loose spring brings it back. Studs, radians and degrees of zoom.
local move, moveSpeed = Vector3.zero, Vector3.zero
local turn, turnSpeed = Vector3.zero, Vector3.zero
local zoom, zoomSpeed = 0, 0
local STIFF, LOOSE = 95, 8.5

local function kick(shove: Vector3, twist: Vector3, widen: number)
	moveSpeed += shove
	turnSpeed += twist
	zoomSpeed += widen
end

-- Eases the shake to a strength; a newer call takes over from an older one.
local shakes = 0
local function shakeTo(strength: number, seconds: number)
	shakes += 1
	local mine, from = shakes, shake
	task.spawn(over, seconds, function(k: number)
		if mine == shakes then
			shake = from + (strength - from) * k
		end
	end)
end

UserInputService.InputChanged:Connect(function(input, processed)
	if not active then
		return
	end
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		local at = Vector2.new(input.Position.X, input.Position.Y)
		stick = if at.Magnitude > 0.15 then at else Vector2.zero
		return
	end
	local kind = input.UserInputType
	local touch = kind == Enum.UserInputType.Touch
	if not processed and (touch or kind == Enum.UserInputType.MouseMovement) then
		local scale = if touch then 0.006 else 0.0035
		yaw -= input.Delta.X * scale
		pitch -= input.Delta.Y * scale
	end
end)

-- The light of passing floors in the crack between the doors. The car goes down, so it goes up.
local passing, passed = 0, 0
local function effect(name: string, size: Vector3, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = at + LIFT
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Parent = lobby
	return part
end
local crack = effect("PassingLight", Vector3.new(0.03, 4.5, 0.04), Vector3.new(0, 0, 21.46))
crack.Material = Enum.Material.Neon
crack.Color = rgb(255, 214, 150)
local crackGlow = Instance.new("PointLight")
crackGlow.Color = rgb(255, 200, 140)
crackGlow.Range = 9
crackGlow.Brightness = 0
crackGlow.Parent = crack

local function burst(part: Part, color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Parent = part
	return emitter
end
local dust = burst(
	effect("CeilingDust", Vector3.new(7, 0.2, 5), Vector3.new(0, 9.7, 24)),
	rgb(150, 136, 116)
)
dust.EmissionDirection = Enum.NormalId.Bottom
dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Size = NumberSequence.new(0.15, 0.9)
dust.Transparency = NumberSequence.new(0.6, 1)
dust.Lifetime = NumberRange.new(1, 2.4)
dust.Speed = NumberRange.new(1, 5)
dust.Acceleration = Vector3.new(0, -5, 0)
dust.SpreadAngle = Vector2.new(20, 20)
local sparks = burst(
	effect("PanelSparks", Vector3.new(0.1, 1, 0.4), Vector3.new(-4, 5.4, 22.4)),
	rgb(255, 190, 90)
)
sparks.EmissionDirection = Enum.NormalId.Right
sparks.Size = NumberSequence.new(0.12, 0)
sparks.LightEmission = 1
sparks.LightInfluence = 0
sparks.Lifetime = NumberRange.new(0.25, 0.7)
sparks.Speed = NumberRange.new(5, 12)
sparks.Acceleration = Vector3.new(0, -30, 0)
sparks.SpreadAngle = Vector2.new(50, 50)

-- The screen ----------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "OpeningScene"
gui.ScreenInsets = Enum.ScreenInsets.None
gui.DisplayOrder = 10
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new()
black.BorderSizePixel = 0
black.Visible = false
black.Parent = gui
local caption = Instance.new("TextLabel")
caption.AnchorPoint = Vector2.new(0.5, 1)
caption.Position = UDim2.fromScale(0.5, 0.92)
caption.Size = UDim2.fromScale(0.86, 0.1)
caption.BackgroundTransparency = 1
caption.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
caption.TextScaled = true
caption.TextColor3 = rgb(244, 234, 212)
caption.TextStrokeTransparency = 0
caption.Text = ""
caption.Parent = gui
local captionSize = Instance.new("UITextSizeConstraint")
captionSize.MaxTextSize = 56
captionSize.Parent = caption

-- Types a line out, holds it, and clears it. A newer line replaces an older one.
local lines = 0
local function say(line: string, hold: number, perLetter: number)
	lines += 1
	local mine = lines
	caption.MaxVisibleGraphemes = 0
	caption.Text = line
	task.spawn(function()
		for shown = 1, utf8.len(line) or #line do
			if mine ~= lines then
				return
			end
			caption.MaxVisibleGraphemes = shown
			task.wait(perLetter)
		end
		task.wait(hold)
		if mine == lines then
			caption.Text = ""
		end
	end)
end

-- The price card and touch controls step aside while the scene plays.
local hidden: { ScreenGui } = {}
local function hideScreens()
	for _, screen in player.PlayerGui:GetChildren() do
		local ours = screen == gui
			or string.sub(screen.Name, 1, 7) == "Loading"
			or screen.Name == "Playtest"
		if screen:IsA("ScreenGui") and screen.Enabled and not ours then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
end
local function hideCharacter(amount: number)
	local character = player.Character
	for _, part in if character then character:GetDescendants() else {} do
		if part:IsA("BasePart") or part:IsA("Decal") then
			part.LocalTransparencyModifier = amount
		end
	end
end

RunService:BindToRenderStep("Opening", Enum.RenderPriority.Camera.Value + 1, function(dt)
	hideCharacter(1)
	hideScreens()
	UserInputService.MouseBehavior = if player:GetAttribute("PlaytestOpen")
		then Enum.MouseBehavior.Default
		else Enum.MouseBehavior.LockCenter

	local step = math.min(dt, 1 / 30)
	moveSpeed += (-STIFF * move - LOOSE * moveSpeed) * step
	move += moveSpeed * step
	turnSpeed += (-STIFF * turn - LOOSE * turnSpeed) * step
	turn += turnSpeed * step
	zoomSpeed += (-STIFF * zoom - LOOSE * zoomSpeed) * step
	zoom += zoomSpeed * step

	passed = (passed + passing * dt) % 1
	crack.Position = Vector3.new(0, -2 + passed * 13, 21.46) + LIFT
	crack.Transparency = if passing > 0 then 0.45 else 1
	crackGlow.Brightness = if passing > 0 then 1.6 * math.sin(passed * math.pi) else 0

	local settle = if focus then 1 - math.min(1, dt * 2.5) else 1
	yaw = math.clamp(yaw - stick.X * 1.6 * dt, -LOOK_YAW, LOOK_YAW) * settle
	pitch = math.clamp(pitch + stick.Y * 1.2 * dt, -LOOK_PITCH, LOOK_PITCH) * settle

	local t = os.clock()
	local rattle = Vector3.new(math.noise(t * 13, 1), math.noise(t * 17, 2), 0) * 0.07 * shake
	local sway = Vector3.new(math.noise(t * 11, 3), math.noise(t * 9, 5), math.noise(t * 10, 4))
	local tilt = turn + sway * 0.014 * shake
	-- Keep the head inside the car however hard the blow is.
	local head = Vector3.new(
		math.clamp(move.X, -1.5, 1.5),
		math.clamp(move.Y, -2.6, 2),
		math.clamp(move.Z, -1.8, 1.8)
	)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = eye
		* CFrame.new(head + rattle)
		* CFrame.fromOrientation(pitch, yaw, 0)
		* CFrame.fromOrientation(tilt.X, tilt.Y, tilt.Z + lean)
	camera.FieldOfView = math.clamp(FOV + zoom, 45, 100)
end)

-- Back to the normal view behind the character, and give back control.
local function stepBack(seconds: number)
	hideCharacter(0)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local target = root.Position + Vector3.new(0, 1.5, 0)
		local angle = CFrame.fromOrientation(-PITCH, 0, 0)
		-- A returning player stands outside the car, where a longer view would end up in its lamp.
		-- Travel.client keeps this zoom until they walk into the room.
		local travel = Balance.travel
		local most = if target.Z < travel.car.front then travel.landingZoom else 12
		local back = math.clamp((CAR_BACK - target.Z) / math.cos(PITCH), 1, most)
		local from, to = camera.CFrame, CFrame.new(target - angle.LookVector * back) * angle
		local wide = camera.FieldOfView
		over(seconds, function(k)
			camera.CFrame = from:Lerp(to, smooth(k))
			camera.FieldOfView = wide + (FOV - wide) * k
		end)
		-- Returning characters are held by the server until it receives ViewFinished.
		if
			player:GetAttribute("ResumeFloor") == 0
			or player:GetAttribute("RepairStarted")
			or player:GetAttribute("LaterRepairStarted")
		then
			root.Anchored = false
		end
	end
	for _, screen in hidden do
		screen.Enabled = true
	end
	table.clear(hidden)
	camera.CameraType = Enum.CameraType.Custom
	player:SetAttribute("InScene", false)
end
local function handOver(seconds: number)
	RunService:UnbindFromRenderStep("Opening")
	active = false
	stepBack(seconds)
	gui:Destroy()
end

-- The lobby's storm and lamps -----------------------------------------------------------------
local storm = lobby:WaitForChild("Storm")
local night = storm:WaitForChild("Night") :: BasePart
local cloudLight = storm:WaitForChild("Lightning"):WaitForChild("PointLight") :: PointLight
local doorLight = storm:WaitForChild("DoorLight"):WaitForChild("SpotLight") :: SpotLight
local calm = { night = night.Color, cloud = cloudLight.Brightness, door = doorLight.Brightness }
local bolts: { BasePart } = {}
for _, part in storm:GetChildren() do
	if part.Name == "Bolt" then
		table.insert(bolts, part :: BasePart)
	end
end
-- The doors' light along the wet floor. It is painted, so every graphics level shows it.
local shafts: { UIGradient } = {}
for _, part in lobby:WaitForChild("Paint"):GetChildren() do
	if part.Name == "Shaft" then
		table.insert(shafts, part:FindFirstChildWhichIsA("UIGradient", true) :: UIGradient)
	end
end
local function flash(level: number)
	night.Color = calm.night:Lerp(rgb(110, 140, 165), level)
	cloudLight.Brightness = calm.cloud + (6 - calm.cloud) * level
	doorLight.Brightness = calm.door + (9 - calm.door) * level
	for _, gradient in shafts do
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8 - 0.2 * level),
			NumberSequenceKeypoint.new(0.5, 0.92 - 0.12 * level),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end
-- A few quick flashes and a fading glow, then thunder.
local function lightning(strength: number)
	task.delay(0.35, Sounds.play, "thunder", 0.85, strength)
	for _, beat in { { 0.5, 0.06 }, { 0, 0.07 }, { 1, 0.1 }, { 0.35, 0.06 }, { 0.8, 0.07 } } do
		flash(beat[1] * strength)
		for _, bolt in bolts do
			bolt.Transparency = if beat[1] >= 0.8 then 0 else 1
		end
		task.wait(beat[2])
	end
	for _, bolt in bolts do
		bolt.Transparency = 1
	end
	over(0.45, function(k)
		flash(0.6 * strength * (1 - k) ^ 2)
	end)
end

-- A lamp buzzes and goes out for good.
local function killLamp(lamp: BasePart)
	local light = lamp:FindFirstChildWhichIsA("Light") :: Light
	local color = lamp.Color
	for _ = 1, 3 do
		lamp.Color, light.Enabled = rgb(40, 28, 18), false
		task.wait(0.05)
		lamp.Color, light.Enabled = color, true
		task.wait(0.07)
	end
	lamp.Material = Enum.Material.SmoothPlastic
	lamp.Color, light.Enabled = rgb(30, 22, 16), false
	Sounds.play("press", 0.7, 0.4)
end
-- In the order they die, farthest first and the desk's last.
local lamps: { BasePart } = {}
for _, item in lobby:GetDescendants() do
	local order = item:GetAttribute("Order")
	if typeof(order) == "number" and item:IsA("BasePart") then
		lamps[order] = item
	end
end

-- The scene -----------------------------------------------------------------------------------
local function volumeTo(voice: AudioPlayer, volume: number, seconds: number)
	TweenService:Create(voice, TweenInfo.new(seconds), { Volume = volume }):Play()
end

-- The doors stick, slip back, and are dragged open.
local function struggleOpen()
	Sounds.play("creak", 0.55)
	slideDoors(upper, 0.86, 0.22)
	Sounds.play("jam", 1.25, 0.3)
	kick(Vector3.new(0, -1.2, 0.8), Vector3.new(0.1, 0, 0.12), 0)
	task.spawn(flicker, upper, 3, 0.8)
	slideDoors(upper, 0.95, 0.3)
	task.wait(0.3)
	slideDoors(upper, 0.6, 0.2)
	Sounds.play("jam", 1.05, 0.4)
	kick(Vector3.new(0.4, -1.6, 1), Vector3.new(0.14, 0, -0.18), 0)
	slideDoors(upper, 0.68, 0.25)
	task.wait(0.3)
	Sounds.play("rattle", 0.55, 1)
	Sounds.play("creak", 0.4)
	shakeTo(0.7, 0.2)
	slideDoors(upper, 0, 1.6, true)
	shakeTo(0, 0.4)
end

local function play()
	local started = os.clock()
	local function untilTime(seconds: number)
		task.wait(math.max(0, started + seconds - os.clock()))
	end
	local remote = Storage:WaitForChild("OpeningStarted") :: RemoteEvent
	remote:FireServer()

	-- The character waits, unseen, in the car on floor one, facing the machine.
	local function hold(character: Model)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		if active then
			root.Anchored = true
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(0, root.Position.Y, 0))
		end
	end
	if player.Character then
		task.spawn(hold, player.Character)
	end
	-- After a reset too, once the new character has landed.
	local arrivals = player.CharacterAdded:Connect(function(character)
		task.wait(0.5)
		hold(character)
	end)

	-- A storm outside, and a telephone nobody answers.
	local phone, rain, motor = Sounds.loop("phone"), Sounds.loop("rain"), Sounds.motor()
	local motorPitch = motor.PlaybackSpeed
	volumeTo(phone, 0.06, 1)
	volumeTo(rain, 0.06, 1)
	volumeTo(motor, 0.1, 1)

	untilTime(T.doorsOpen)
	volumeTo(phone, 0.3, 2.5)
	volumeTo(rain, 0.3, 2.5)
	task.delay(2.3, lightning, 0.7)
	struggleOpen()
	focus = false

	-- The lobby, to look around in. Then its lamps go out one by one, and the phone stops.
	task.delay(T.lampsDie - T.doorsOpen - T.doorsOpenSeconds - 0.9, lightning, 1)
	for index = 1, #lamps - 1 do
		untilTime(T.lampsDie + (index - 1) * T.lampGap)
		task.spawn(killLamp, lamps[index])
	end
	untilTime(T.deskDies)
	focus = true
	phone:Stop()
	task.spawn(killLamp, lamps[#lamps])

	untilTime(T.doorsClose)
	Sounds.play("creak", 0.5)
	volumeTo(rain, 0.03, T.doorsCloseSeconds)
	task.delay(0.5, lightning, 1)
	slideDoors(upper, 1, T.doorsCloseSeconds, true)
	Sounds.play("jam", 1.1, 0.35)
	kick(Vector3.new(0, -1.2, 0), Vector3.new(0.08, 0, 0), 0)
	focus = false

	-- Down. It sounds wrong from the start.
	untilTime(T.drop)
	say("Well... I hope somebody fixes this thing.", 0.6, 0.03)
	volumeTo(rain, 0, 1)
	volumeTo(motor, 0.55, 0.8)
	shakeTo(0.5, 1)
	passing = 0.7
	untilTime(T.worse)
	Sounds.play("rattle", 0.7, 0.7)
	shakeTo(0.9, 0.8)
	passing = 1

	-- The bump: the floor drops away for a moment.
	untilTime(T.bump)
	focus = true
	say("What the\u{2014}", 0.9, 0.02)
	Sounds.play("jam", 1, 0.7)
	Sounds.play("rattle", 0.6, 1.3)
	kick(Vector3.new(1.5, 8, -2), Vector3.new(-1.2, 0.3, 1.2), 80)
	dust:Emit(15)
	task.spawn(flicker, upper, 4, 0.8)
	shakeTo(1.9, 0.4)
	passing = 2.6
	local rise = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(motor, rise, { PlaybackSpeed = motorPitch * 1.9, Volume = 0.7 }):Play()

	-- The jam: it catches on something, and everything stops.
	untilTime(T.jam)
	passing = 0
	Sounds.play("jam", 0.55, 1.1)
	Sounds.play("creak", 0.35)
	motor:Stop()
	setPower(upper, 0)
	kick(Vector3.new(-3, -15, -5), Vector3.new(-2.4, 0.6, -2), -90)
	lean = math.rad(1.5)
	shakeTo(2.2, 0.02)
	task.delay(0.1, shakeTo, 0, 0.7)
	dust:Emit(40)
	sparks:Emit(30)

	-- Silence and dark. Behind it, the view moves down to the car on floor one.
	untilTime(T.arrive)
	black.Visible = true
	rain:Stop()
	eye = EYE
	setPower(lower, 0)
	for _, item in storm:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false -- nobody sees the rain from here on
		end
	end
	untilTime(T.weakLight - 0.2)
	black.Visible = false
	untilTime(T.weakLight)
	flicker(lower, 3, 1)

	untilTime(T.reopen)
	Sounds.play("creak", 0.45)
	Sounds.play("rattle", 0.5, 0.7)
	shakeTo(0.5, 0.2)
	slideDoors(lower, 0.7, 0.35)
	kick(Vector3.new(0, -1.2, 0), Vector3.new(0.1, 0, 0.08), 0)
	slideDoors(lower, 0, 1.4, true)
	shakeTo(0, 0.3)
	over(0.5, function(k)
		lean = math.rad(1.5) * (1 - k)
	end)
	focus = false

	-- See the first coins land, then step back into the body.
	untilTime(T.machine + Balance.firstShakeSeconds + 0.9)
	handOver(1.6)
	arrivals:Disconnect()
	motor:Destroy()
end

while player:GetAttribute("ResumeFloor") == nil do
	player:GetAttributeChangedSignal("ResumeFloor"):Wait()
end
local resume = player:GetAttribute("ResumeFloor") :: number
local skipped = resume > 0
if skipped then
	eye = EYE - LIFT * (resume - 1)
	setDoors(lower, 0)
	if player:GetAttribute("Repaired") then
		setDoors(bottom, 0)
	end
	if ((player:GetAttribute("Highest") :: number?) or 1) >= 3 then
		setDoors(deepest, 0)
	end
end

-- The view is in place: the loading screen may let the lamps settle. It lifts from black.
player:SetAttribute("FirstViewReady", true)
while player:GetAttribute("Loading") ~= false do
	player:GetAttributeChangedSignal("Loading"):Wait()
end
if skipped then
	handOver(0.3)
else
	play()
end

local finished = Storage:WaitForChild("ViewFinished") :: RemoteEvent
finished:FireServer()

-- A repair, the ride down, and the first look at the next floor.
type Ride = {
	beats: typeof(Balance.repair) | typeof(Balance.laterRepair),
	seconds: number,
	arrival: typeof(Balance.arrival),
	hall: Instance,
	from: Car,
	to: Car,
	-- How far below floor one it starts.
	depth: Vector3,
}
local function repairRide(ride: Ride, started: number)
	local R, from, eyes = ride.beats, ride.from, EYE - ride.depth
	local poseAvatar = require(script.Parent:WaitForChild("RepairPose"))
	local motor = Sounds.motor()
	player:SetAttribute("InScene", true)
	hideScreens()
	camera.CameraType = Enum.CameraType.Scriptable
	local function elapsed()
		return workspace:GetServerTimeNow() - started
	end
	local function at(seconds: number)
		while elapsed() < seconds do
			RunService.PreRender:Wait()
		end
	end

	local actor: Model? = nil
	local pose: ((number) -> ())? = nil
	local animation = RunService.PreSimulation:Connect(function()
		local character = player.Character
		if character and character ~= actor and character:FindFirstChild("HumanoidRootPart") then
			actor = character
			pose = poseAvatar(character, R, -ride.depth.Y)
		end
		if pose and actor == character then
			pose(elapsed())
		end
	end)

	-- Only the cabin behind the open doors jolts. Leave the hallway and frame still.
	local cabin, rest, shifted = {}, {}, {}
	for _, part in ride.hall:WaitForChild("Elevator"):GetChildren() do
		if part:IsA("BasePart") and part.Position.Z > 21.7 then
			table.insert(cabin, part)
			table.insert(rest, part.CFrame)
		end
	end
	local function jolt(offset: number)
		for i, cf in rest do
			shifted[i] = cf + Vector3.new(0, offset, 0)
		end
		workspace:BulkMoveTo(cabin, shifted, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Keep the whole entrance in frame even on a narrow display.
	local hall = CFrame.lookAt(Vector3.new(0.7, 5.25, 6.5), Vector3.new(0.7, 5.25, 20)) - ride.depth
	local view = RunService.PreRender:Connect(function()
		local t = elapsed()
		if t < R.firstPerson then
			hideCharacter(0)
			local size = camera.ViewportSize
			local span = math.max(14, 22 * size.Y / math.max(1, size.X))
			local distance = math.max(13.5, span / 2)
			camera.FieldOfView = math.deg(2 * math.atan(span / (2 * distance)))
			camera.CFrame = hall * CFrame.new(0, 0, distance - 13.5)
		else
			hideCharacter(1)
			camera.FieldOfView = FOV
			local speed =
				math.clamp(math.min(t - R.descent, ride.seconds - t) / R.brakeSeconds, 0, 1)
			camera.CFrame = eyes * CFrame.new(0, 0.024 * speed * math.noise(t * 12, 1), 0)
			motor.Volume = 0.16 + 0.26 * speed
		end
		camera.Focus = camera.CFrame * CFrame.new(0, 0, -10)
	end)

	setPower(from, 0.45)
	at(R.shake)
	Sounds.play("jam", 0.8, 0.7)
	Sounds.play("rattle", 0.85, 0.6)
	setPower(from, 1)
	volumeTo(motor, 0.16, R.joltSeconds)
	over(R.joltSeconds, function(k)
		jolt(-0.16 * math.sin(k * math.pi * 5) * (1 - k))
	end)
	at(R.ding)
	Sounds.play("bell")
	at(R.firstPerson)
	animation:Disconnect()
	if actor then
		local root = actor:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.CFrame = CFrame.new(0, 3, 26.6) - ride.depth
		end
	end
	Sounds.play("rattle", 0.7, 0.35)
	slideDoors(from, 1, math.max(0.01, R.descent - elapsed()))
	at(ride.seconds)
	view:Disconnect()
	motor:Destroy()

	-- The next car looks the same from inside, so the view moves down behind the shut doors.
	local A = ride.arrival
	local ended = ride.seconds
	camera.CFrame = eyes - LIFT
	camera.Focus = camera.CFrame * CFrame.new(0, 0, -10)
	hideCharacter(1)
	at(ended + A.bell)
	Sounds.play("bell")
	at(ended + A.doors)
	Sounds.play("rattle", 0.7, 0.35)
	slideDoors(ride.to, 0, A.doorsSeconds)
	-- The repaired elevator stands open on both floors from now on.
	setDoors(from, 0)
	at(ended + A.stepBack)
	stepBack(A.stepBackSeconds)
end

-- When the server says it was paid for.
local function paid(attribute: string): number
	while not player:GetAttribute(attribute) do
		player:GetAttributeChangedSignal(attribute):Wait()
	end
	return player:GetAttribute(attribute) :: number
end
if not player:GetAttribute("Repaired") then
	repairRide({
		beats = Balance.repair,
		seconds = Balance.rideSeconds,
		arrival = Balance.arrival,
		hall = floor,
		from = lower,
		to = bottom,
		depth = Vector3.zero,
	}, paid("RepairStarted"))
end
if ((player:GetAttribute("Highest") :: number?) or 1) < 3 then
	repairRide({
		beats = Balance.laterRepair,
		seconds = Balance.laterRepair.rideSeconds,
		arrival = Balance.laterArrival,
		hall = workspace:WaitForChild("FloorTwo"),
		from = bottom,
		to = deepest,
		depth = LIFT,
	}, paid("LaterRepairStarted"))
end
