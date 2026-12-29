-- The opening, seen through the player's eyes from inside the elevator: they pry the doors open on the
-- dark lobby, its lamps die, the doors close, it drops a floor, jams, and opens on the vending machine.
-- Filmed in Blender (shots/Opening). The lobby stands straight above floor one with its own car. Neither
-- car moves: doors, light, sound and the view make the ride, and the view changes cars in the dark.
-- The repairs, which take the player further down, start from here as well.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = Storage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Balance"))
local Shot = require(Shared:WaitForChild("Shot"))
local Client = script.Parent
local Cars = require(Client:WaitForChild("Cars"))
local Film = require(Client:WaitForChild("Film"))
local FilmBody = require(Client:WaitForChild("FilmBody"))
local Machine = require(Client:WaitForChild("Machine"))
local RepairRide = require(Client:WaitForChild("RepairRide"))
local ScenePieces = require(Client:WaitForChild("ScenePieces"))
local Sounds = require(Client:WaitForChild("Sounds"))
local shots = Client:WaitForChild("shots")
local film = require(shots:WaitForChild("Opening"))
local M = film.marks

local rgb = Color3.fromRGB
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
player:SetAttribute("InScene", true)

-- Studs from floor one up to the lobby.
local LIFT = Vector3.new(0, 40, 0)
-- Where the eyes of a returning player are in the car, facing the doors.
local EYE = CFrame.lookAt(Vector3.new(0, 5, 26.6), Vector3.new(0, 4.6, 0))
-- How far the player may look away from the scene, in degrees. The film allows less at some moments.
local LOOK_YAW, LOOK_PITCH = 38, 22
-- Where the normal camera takes over: its tilt, and the farthest it fits inside the car.
local PITCH, CAR_BACK = math.rad(26), 29.2

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local lobby = workspace:WaitForChild("Lobby")
local upper = Cars.get(lobby)
local lower = Cars.get(workspace:WaitForChild("FloorOne"))
local bottom = Cars.get(workspace:WaitForChild("FloorTwo"))
local deepest = Cars.get(workspace:WaitForChild("FloorThree"))
Cars.get(workspace:WaitForChild("FloorFour"))
for _, car in { upper, lower, bottom, deepest } do
	Cars.setDoors(car, 1)
end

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
-- From 0 to 1 between two moments.
local function between(a: number, b: number, t: number): number
	return smooth(math.clamp((t - a) / (b - a), 0, 1))
end

-- The player's eyes ---------------------------------------------------------------------------
local FOV = camera.FieldOfView
local rowAt = Film.load(film)
-- Where a returning player looks from. Nil while the film decides.
local eye: CFrame? = nil
-- When the film began; before that it waits on its first frame.
local began: number? = nil
local active = true
local yaw, pitch, stick = 0, 0, Vector2.zero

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

-- Unseen places that dust and sparks come from.
local function effect(name: string, size: Vector3, place: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = place + LIFT
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Parent = lobby
	return part
end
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
			or screen.Name == "TravelDoors"
		if screen:IsA("ScreenGui") and screen.Enabled and not ours then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
end
local bodyNow: () -> FilmBody.Body? = FilmBody.follow(player)
local function showCharacter(what: string)
	local body = bodyNow()
	if body then
		body.show(what)
	end
end

-- The film's picture at this moment, with as much looking around as it allows.
local function filmView(t: number, row: Shot.Row, dt: number)
	local limit = row.look
	-- Where the film wants the player to see something, the view drifts back to it.
	local settle = if limit[1] < LOOK_YAW - 0.5 then 1 - math.min(1, dt * 2.5) else 1
	local wide, high = math.rad(limit[1]), math.rad(limit[2])
	yaw = math.clamp(yaw - stick.X * 1.6 * dt, -wide, wide) * settle
	pitch = math.clamp(pitch + stick.Y * 1.2 * dt, -high, high) * settle
	local place = Film.place(row, "camera")
	if t > M.jam and row.car[1] == 0 and row.black[1] > 0.98 then
		-- In the dark, ahead of the film: Roblox fades lamps in over about a second once they are near.
		place = Film.place(rowAt(M.arrive + 0.01), "camera")
	end
	-- To the side about the upright axis, up and down about the view's own: never crooked.
	camera.CFrame = CFrame.new(place.Position)
		* CFrame.Angles(0, yaw, 0)
		* place.Rotation
		* CFrame.Angles(pitch, 0, 0)
	local size = camera.ViewportSize
	camera.FieldOfView = Shot.wide(row.view[1], size.X, size.Y)
end
-- What a scene that plays changes besides the view.
local dress: ((t: number, row: Shot.Row) -> ())? = nil

RunService:BindToRenderStep("Opening", Enum.RenderPriority.Camera.Value + 1, function(dt)
	hideScreens()
	UserInputService.MouseBehavior = if player:GetAttribute("PlaytestOpen")
		then Enum.MouseBehavior.Default
		else Enum.MouseBehavior.LockCenter
	camera.CameraType = Enum.CameraType.Scriptable

	if eye then
		showCharacter("none")
		local wide, high = math.rad(LOOK_YAW), math.rad(LOOK_PITCH)
		yaw = math.clamp(yaw - stick.X * 1.6 * dt, -wide, wide)
		pitch = math.clamp(pitch + stick.Y * 1.2 * dt, -high, high)
		camera.CFrame = eye * CFrame.fromOrientation(pitch, yaw, 0)
		camera.FieldOfView = FOV
		return
	end
	local t = if began then os.clock() - began else 0
	local row = rowAt(t)
	filmView(t, row, dt)
	showCharacter(if not began then "none" elseif row.head[1] < 0.5 then "headless" else "all")
	if dress then
		dress(t, row)
	end
end)

-- Back to the normal view behind the character, and give back control.
local function stepBack(seconds: number, restoreLight: ((number) -> ())?)
	showCharacter("all")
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
			if restoreLight then
				restoreLight(smooth(k))
			end
		end)
		-- Returning characters are held by the server until it receives ViewFinished.
		if
			player:GetAttribute("ResumeFloor") == -1
			or player:GetAttribute("RepairStarted")
			or player:GetAttribute("LaterRepairStarted")
		then
			root.Anchored = false
		end
	elseif restoreLight then
		restoreLight(1)
	end
	for _, screen in hidden do
		screen.Enabled = true
	end
	table.clear(hidden)
	-- A new body doesn't get the camera by itself while a scene has it.
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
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
-- The lobby's five lamps, in the order they die: farthest first and the desk's last. 0 is out.
type LobbyLamp = { part: BasePart, light: Light, color: Color3, full: number }
local lamps: { LobbyLamp } = {}
for _, item in lobby:GetDescendants() do
	local order = item:GetAttribute("Order")
	if typeof(order) == "number" and item:IsA("BasePart") then
		local light = item:FindFirstChildWhichIsA("Light") :: Light
		lamps[order] = { part = item, light = light, color = item.Color, full = light.Brightness }
	end
end
local function setLamp(lamp: LobbyLamp, level: number)
	lamp.part.Material = if level > 0.02 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.part.Color = rgb(30, 22, 16):Lerp(lamp.color, math.min(level, 1))
	lamp.light.Brightness = lamp.full * level
	lamp.light.Enabled = level > 0.005
end

-- The cobwebs breathe in the draught from the entrance: the middle of each web moves the most.
type Thread = { part: BasePart, at: CFrame, loose: number, ripple: number }
local function cobwebs(): { Thread }
	local threads: { Thread } = {}
	local group: { number } = {}
	for index, part in lobby:WaitForChild("Cobwebs"):GetChildren() do
		if part:IsA("BasePart") then
			local ripple = math.sin(part.Position.X * 1.1 + part.Position.Y * 1.6)
			table.insert(threads, { part = part, at = part.CFrame, loose = 0, ripple = ripple })
			group[#threads] = 0
		end
		if index % 200 == 0 then
			task.wait()
		end
	end
	-- Threads closer than this to each other belong to one web.
	local NEAR, webs = 1.5, 0
	for start in threads do
		if group[start] == 0 then
			webs += 1
			group[start] = webs
			local web, next = { start }, 1
			local low, high = threads[start].at.Position, threads[start].at.Position
			while next <= #web do
				local from = threads[web[next]].at.Position
				low, high = low:Min(from), high:Max(from)
				next += 1
				for other, thread in threads do
					if group[other] == 0 and (thread.at.Position - from).Magnitude < NEAR then
						group[other] = webs
						table.insert(web, other)
					end
				end
				if next % 60 == 0 then
					task.wait()
				end
			end
			local middle, reach = (low + high) / 2, 0.01
			for _, index in web do
				reach = math.max(reach, (threads[index].at.Position - middle).Magnitude)
			end
			for _, index in web do
				local far = (threads[index].at.Position - middle).Magnitude / reach
				threads[index].loose = math.clamp(1 - far, 0, 1) ^ 0.8
			end
		end
	end
	return threads
end

-- The scene -----------------------------------------------------------------------------------
-- The palms are on the edges of the stuck doors while the player pries them open.
local PRY, LET_GO = 3.3, 4.6
local function play()
	local remote = Storage:WaitForChild("OpeningStarted") :: RemoteEvent
	remote:FireServer()

	local set = Instance.new("Folder")
	set.Name = "OpeningPieces"
	set.Parent = lobby
	local passing = ScenePieces.passing(set, LIFT.Y, 1.65)
	-- Floor one's light into eyes used to the dark; lightning low through the entrance, which throws the
	-- desk's long shadow; and the sparks'.
	local glare = ScenePieces.lamp(
		set,
		Vector3.new(-1.2, 7.4, 15.5),
		rgb(255, 217, 164),
		16,
		Vector3.new(0.6, 4.6, 24.5),
		80
	)
	local throw = ScenePieces.lamp(
		set,
		Vector3.new(9.5, 46.2, -34.6),
		rgb(155, 207, 255),
		60,
		Vector3.new(7, 41, 6),
		100
	)
	throw.Shadows = true
	local spark = ScenePieces.lamp(set, Vector3.new(-3.2, 45.5, 22.6), rgb(255, 180, 90), 9)

	local receiver = lobby:WaitForChild("FrontDesk"):WaitForChild("Receiver") :: BasePart
	local receiverRest = receiver.CFrame
	local threads: { Thread } = {}
	task.spawn(function()
		threads = cobwebs()
	end)

	-- The character plays along: its body is the player's own, seen from inside. It is held here, and
	-- after a reset the new one as soon as it has landed.
	local landed = os.clock()
	local arrivals = player.CharacterAdded:Connect(function()
		landed = os.clock() + 0.5
	end)
	local posing = RunService.PreSimulation:Connect(function()
		local body = bodyNow()
		if not body or not began or os.clock() < landed then
			return
		end
		local t = os.clock() - (began :: number)
		local row = rowAt(t)
		local hold = math.min(between(PRY - 0.35, PRY, t), 1 - between(LET_GO, LET_GO + 0.35, t))
		body.root.Anchored = true
		body.pose(row, "body", {
			ground = if row.car[1] == 0 then LIFT.Y else 0,
			grips = { left = hold, right = hold },
			-- From behind, it stands on its own feet again.
			eyes = 1 - between(M.stepBack, M.stepBack + 0.7, t),
		})
	end)

	local track = Sounds.film("openingFilm")
	local grade = ScenePieces.grade()
	local beats: { Shot.Beat } = {}
	local function beat(moment: number, act: () -> ())
		table.insert(beats, { at = moment, act = act })
	end
	beat(M.drop, function()
		say("Well... I hope somebody fixes this thing.", 0.6, 0.03)
	end)
	beat(M.bump, function()
		say("What the\u{2014}", 0.9, 0.02)
	end)
	beat(M.jam, function()
		Sounds.play("jam", 0.78, 0.65)
		sparks:Emit(30)
	end)
	for _, fall in film.lists.dusts do
		beat(fall[1], function()
			dust:Emit(fall[2])
		end)
	end
	beat(M.arrive, function()
		for _, item in storm:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false -- nobody sees the rain from here on
			end
		end
	end)
	-- It shivers once. The shake that drops the first coins comes from the server.
	beat(M.rattle, function()
		Machine.shiver(film.lists.shakes[1][2])
	end)
	local step = Shot.beats(beats)

	black.Visible = true
	black.BackgroundTransparency = 1
	dress = function(t: number, row: Shot.Row)
		step(t)
		track(t)
		local back = between(M.stepBack, film.frames / film.fps, t)
		grade(1 - back)
		local below = row.car[1] == 1
		local car = if below then lower else upper
		Cars.setDoors(car, row.doors[1], row.doors[2])
		local power = 0.69 - 0.39 * between(M.shut, M.drop, t)
		Cars.setPower(car, row.power[1] * (power + (1 - power) * back))
		Cars.setInner(car, row.needle[1])
		Cars.sway(car, 0, row.swing[1], -row.swing[2])
		black.BackgroundTransparency = 1 - row.black[1]
		local bright = row.passingLight[1]
		passing.set(row.passing[1], bright)
		local shut = math.max(row.doors[1], row.doors[2])
		glare.Brightness = if below then 1.4 * row.glare[1] * (1 - shut) ^ 0.3 else 0
		local since = t - M.jam - 0.02
		spark.Brightness = if since >= 0 and since < 0.55
			then 4 * math.max(0, (1 - since / 0.55) * (0.55 + 0.45 * math.sin(since * 90)))
			else 0
		if below then
			throw.Brightness = 0
			return
		end
		for index, lamp in lamps do
			setLamp(lamp, row.lamps[index])
		end
		local level = row.lightning[1]
		flash(level)
		throw.Brightness = level ^ 1.3
		for _, bolt in bolts do
			bolt.Transparency = if row.bolt[1] == 1 then 0 else 1
		end
		local hop = row.receiver
		receiver.CFrame = CFrame.new(0, hop[1], 0)
			* CFrame.new(receiverRest.Position)
			* CFrame.Angles(math.rad(hop[3]) * 0.6, 0, math.rad(hop[2]))
			* receiverRest.Rotation
		local draught = row.draught[1]
		if #threads > 0 and shut < 0.999 then
			local parts: { BasePart }, places: { CFrame } = {}, {}
			local belly = draught * (0.7 + 0.3 * math.sin(t * 2.1))
			local ripple = draught * 0.55 * math.sin(t * 5.3 + 1)
			for index, thread in threads do
				local amount = thread.loose * (belly + ripple * thread.ripple)
				parts[index] = thread.part
				places[index] = thread.at + Vector3.new(0.16 * amount, 0, 0.62 * amount)
			end
			workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	began = os.clock()
	while os.clock() - (began :: number) < film.frames / film.fps do
		RunService.PreRender:Wait()
	end

	dress = nil
	Sounds.stop("openingFilm")
	grade(0)
	posing:Disconnect()
	arrivals:Disconnect()
	Cars.setDoors(lower, 0)
	Cars.reset(lower)
	Cars.reset(upper)
	receiver.CFrame = receiverRest
	handOver(0.3)
	set:Destroy()
end

while player:GetAttribute("ResumeFloor") == nil do
	player:GetAttributeChangedSignal("ResumeFloor"):Wait()
end
local resume = player:GetAttribute("ResumeFloor") :: number
local skipped = resume >= 0
if skipped then
	eye = EYE - LIFT * (resume - 1)
	Cars.setDoors(lower, 0)
	-- In a later run every floor has been reached before.
	local again = player:GetAttribute("Run") ~= 0
	if resume == 0 or again then
		Cars.setDoors(upper, 0)
	end
	if again or player:GetAttribute("Repaired") then
		Cars.setDoors(bottom, 0)
	end
	if again or ((player:GetAttribute("Highest") :: number?) or 1) >= 3 then
		Cars.setDoors(deepest, 0)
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

-- A repair, the ride down, and the first look at the next floor, from the moment it was paid for.
local function repairRide(ride: RepairRide.Ride, arrival: typeof(Balance.arrival), started: number)
	player:SetAttribute("InScene", true)
	hideScreens()
	camera.CameraType = Enum.CameraType.Scriptable
	local restoreLight = RepairRide.play(ride, started)
	stepBack(arrival.stepBackSeconds, restoreLight)
end

-- After a win the lobby is as it was before the opening put its lamps out and stopped the rain.
player:GetAttributeChangedSignal("Run"):Connect(function()
	flash(0)
	for _, lamp in lamps do
		setLamp(lamp, 1)
	end
	for _, item in storm:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = true
		end
	end
	for _, bolt in bolts do
		bolt.Transparency = 1
	end
end)

-- When the server says it was paid for.
local function paid(attribute: string): number
	while not player:GetAttribute(attribute) do
		player:GetAttributeChangedSignal(attribute):Wait()
	end
	return player:GetAttribute(attribute) :: number
end
-- Only the first way down has films. In later runs Travel.client shows every repair.
if player:GetAttribute("Run") == 0 then
	if not player:GetAttribute("Repaired") then
		local ride =
			{ film = require(shots:WaitForChild("RepairFirst")), from = lower, to = bottom }
		repairRide(ride, Balance.arrival, paid("RepairStarted"))
	end
	if ((player:GetAttribute("Highest") :: number?) or 1) < 3 then
		local ride =
			{ film = require(shots:WaitForChild("RepairLater")), from = bottom, to = deepest }
		repairRide(ride, Balance.laterArrival, paid("LaterRepairStarted"))
	end
	-- The last ride ends in black, and the Night Guard's entrance shows where it went.
	if ((player:GetAttribute("Highest") :: number?) or 1) < Balance.restart.floor then
		local started = paid("DeepRepairStarted")
		player:SetAttribute("InScene", true)
		hideScreens()
		camera.CameraType = Enum.CameraType.Scriptable
		local screen = Instance.new("ScreenGui")
		screen.Name = "RideCurtain"
		screen.DisplayOrder = 50
		screen.IgnoreGuiInset = true
		screen.ResetOnSpawn = false
		local curtain = Instance.new("Frame")
		curtain.Size = UDim2.fromScale(1, 1)
		curtain.BackgroundColor3 = Color3.new()
		curtain.BackgroundTransparency = 1
		curtain.BorderSizePixel = 0
		curtain.Parent = screen
		screen.Parent = player.PlayerGui
		local laterFilm = require(shots:WaitForChild("RepairLater"))
		local restoreLight = RepairRide.play(
			{ film = laterFilm, from = Cars.get(workspace:WaitForChild("FloorFour")), to = nil },
			started,
			curtain
		)
		-- Behind the black everything is as the player left it. His fight puts it away by itself.
		restoreLight(1)
		showCharacter("all")
		for _, other in hidden do
			other.Enabled = true
		end
		table.clear(hidden)
		camera.CameraType = Enum.CameraType.Custom
		local fight = player.PlayerGui:WaitForChild("NightGuard") :: ScreenGui
		local waited = os.clock()
		while not fight.Enabled and os.clock() - waited < 5 do
			RunService.PreRender:Wait()
		end
		RunService.PreRender:Wait()
		screen:Destroy()
	end
end
