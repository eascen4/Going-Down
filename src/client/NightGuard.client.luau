-- The Night Guard's fight on the player's device, in plain gray shapes: him and his light, the pillars,
-- the punch clock, the giant clock and the hearts. The server decides everything; this only shows it.
-- Runs only with the attribute TestBoss on Workspace.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
if workspace:GetAttribute("TestBoss") ~= true then
	return
end
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local NightGuard = require(Storage.Shared:WaitForChild("NightGuard"))
local GuardFigure = require(script.Parent:WaitForChild("GuardFigure"))
local RepairWrench = require(script.Parent:WaitForChild("RepairWrench"))
local rig = require(script.Parent:WaitForChild("Rig"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local rules = Balance.nightGuard

local rgb = Color3.fromRGB
local LIGHT, DANGER, AMBER, CREAM =
	rgb(226, 146, 66), rgb(235, 50, 34), rgb(255, 176, 70), rgb(240, 226, 198)
local CENTER = Vector3.new(rules.center.x, rules.center.y, rules.center.z)
local function ground(spot: NightGuard.Spot, height: number?): Vector3
	return CENTER + Vector3.new(spot.x, height or 0, spot.z)
end

local folder = Instance.new("Folder")
folder.Name = "NightGuard"
folder.Parent = workspace

local function block(name: string, size: Vector3, color: Color3, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = parent or folder
	return part
end

-- The giant clock ------------------------------------------------------------------------------------
-- Its hands show how far the repair is: 5:45 at the start, 6:00 when it is done.
local FACE = CFrame.new(CENTER + Vector3.new(0, 62, -170))
local function build(): (Part, Part)
	local face = block("ClockFace", Vector3.new(2, 116, 116), rgb(150, 98, 40))
	face.Shape = Enum.PartType.Cylinder
	face.Material = Enum.Material.Neon
	face.CFrame = FACE * CFrame.Angles(0, math.pi / 2, 0)
	local rim = block("ClockRim", Vector3.new(1.6, 126, 126), rgb(48, 38, 24))
	rim.Shape = Enum.PartType.Cylinder
	rim.CFrame = FACE * CFrame.new(0, 0, -1) * CFrame.Angles(0, math.pi / 2, 0)
	for hour = 1, 12 do
		local tick = block("Tick", Vector3.new(2.6, 9, 1), rgb(40, 30, 16))
		tick.CFrame = FACE * CFrame.Angles(0, 0, -math.rad(hour * 30)) * CFrame.new(0, 50, 1.2)
	end
	local hour = block("HourHand", Vector3.new(4, 30, 1), rgb(30, 22, 12))
	local minute = block("MinuteHand", Vector3.new(2.6, 46, 1), rgb(30, 22, 12))
	return hour, minute
end
local hourHand, minuteHand = build()
local shownProgress = 0
local function turnClock(progress: number)
	local function set(hand: Part, degrees: number)
		hand.CFrame = FACE
			* CFrame.Angles(0, 0, -math.rad(degrees))
			* CFrame.new(0, hand.Size.Y / 2 - 3, 1.8)
	end
	set(hourHand, (5.75 + 0.25 * progress) * 30)
	set(minuteHand, 270 + 90 * progress)
end

-- The light on the floor -----------------------------------------------------------------------------
-- A fan of thin triangles, cut off where a pillar stands, so what is dark is safe.
local FAR, EPS = 118, 0.0008
local sheets: { WedgePart } = {}
local used = 0
local function sheet(size: Vector3, at: CFrame)
	used += 1
	local wedge = sheets[used]
	if not wedge then
		wedge = Instance.new("WedgePart")
		wedge.Name = "Light"
		wedge.Material = Enum.Material.Neon
		wedge.Anchored = true
		wedge.CastShadow = false
		wedge.CanCollide, wedge.CanTouch, wedge.CanQuery = false, false, false
		wedge.Parent = folder
		sheets[used] = wedge
	end
	wedge.Size, wedge.CFrame = size, at
end
local function triangle(a: Vector3, b: Vector3, c: Vector3)
	local ab, ac, bc = b - a, c - a, c - b
	if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
		a, c = c, a
	elseif ac.Magnitude > bc.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local tall = math.abs(ab:Dot(up))
	if tall < 0.01 then
		return
	end
	sheet(
		Vector3.new(0.05, tall, math.abs(ab:Dot(back))),
		CFrame.fromMatrix((a + b) / 2, right, up, back)
	)
	sheet(
		Vector3.new(0.05, tall, math.abs(ac:Dot(back))),
		CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	)
end
local function drawLight(
	phase: NightGuard.Phase,
	t: number,
	guard: NightGuard.Spot,
	beam: NightGuard.Beam,
	color: Color3,
	clear: number
)
	used = 0
	if clear < 1 then
		local blockers: { { x: number, z: number, away: number } } = {}
		local angles = { beam.aim - beam.half, beam.aim + beam.half }
		local steps = math.ceil(beam.half * 2 / math.rad(4))
		for step = 1, steps - 1 do
			table.insert(angles, beam.aim - beam.half + step * 2 * beam.half / steps)
		end
		for _, pillar in phase.pillars do
			if pillar.broken and t >= pillar.broken then
				continue
			end
			local dx, dz = pillar.x - guard.x, pillar.z - guard.z
			local away = math.sqrt(dx * dx + dz * dz)
			table.insert(blockers, { x = dx, z = dz, away = away })
			local turn = math.atan2(dz, dx) - beam.aim
			turn = (turn + math.pi) % (2 * math.pi) - math.pi
			local side = math.asin(rules.pillarRadius / away)
			for _, edge in { turn - side, turn + side } do
				for _, nudge in { -EPS, EPS } do
					if math.abs(edge + nudge) < beam.half then
						table.insert(angles, beam.aim + edge + nudge)
					end
				end
			end
		end
		table.sort(angles)
		local function reach(angle: number): number
			local dx, dz = math.cos(angle), math.sin(angle)
			local nearest = FAR
			for _, pillar in blockers do
				local along = pillar.x * dx + pillar.z * dz
				local inside = rules.pillarRadius ^ 2 - (pillar.away ^ 2 - along ^ 2)
				if along > 0 and inside > 0 then
					nearest = math.min(nearest, along - math.sqrt(inside))
				end
			end
			return nearest
		end
		local from = ground(guard, 0.06)
		for index = 1, #angles - 1 do
			local a, b = angles[index], angles[index + 1]
			if b - a <= EPS * 2.5 then
				continue
			end
			-- Measured just inside the slice, so an edge belongs to one side only.
			local first, second = reach(a + EPS / 4), reach(b - EPS / 4)
			triangle(
				from,
				from + Vector3.new(math.cos(a), 0, math.sin(a)) * first,
				from + Vector3.new(math.cos(b), 0, math.sin(b)) * second
			)
		end
	end
	for index, wedge in sheets do
		wedge.Transparency = if index <= used then clear else 1
		wedge.Color = color
	end
end

-- Him ------------------------------------------------------------------------------------------------
local figure = GuardFigure.new(folder)
local spot = Instance.new("SpotLight")
spot.Face = Enum.NormalId.Front
spot.Range = 60
spot.Color = LIGHT
spot.Shadows = true
spot.Brightness = 0
spot.Parent = figure.lens
-- A little cold light of his own, so he never disappears into the dark.
local rimSpot = Instance.new("Attachment")
rimSpot.Parent = workspace.Terrain
local rim = Instance.new("PointLight")
rim.Color, rim.Range, rim.Brightness = rgb(170, 200, 240), 26, 3
rim.Parent = rimSpot
-- The shaft of light in the air.
local shaft = Instance.new("Beam")
local shaftFrom, shaftTo = Instance.new("Attachment"), Instance.new("Attachment")
shaftFrom.Parent = figure.lens
shaftTo.Parent = workspace.Terrain
shaft.Attachment0, shaft.Attachment1 = shaftFrom, shaftTo
shaft.FaceCamera = true
shaft.LightEmission = 1
shaft.LightInfluence = 0
shaft.Width0 = 1
shaft.Parent = folder

-- The pillars ----------------------------------------------------------------------------------------
local pillars: { Part } = {}
for index = 1, 5 do
	local pillar = block(
		"Pillar",
		Vector3.new(rules.pillarHeight, rules.pillarRadius * 2, rules.pillarRadius * 2),
		rgb(128, 134, 132)
	)
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Material = Enum.Material.Concrete
	pillar.Transparency = 1
	pillars[index] = pillar
end
local function shatter(at: NightGuard.Spot)
	for _ = 1, 14 do
		local size = 0.8 + math.random() * 1.8
		local chunk = block("Chunk", Vector3.new(size, size * 0.8, size), rgb(128, 134, 132))
		chunk.Material = Enum.Material.Concrete
		chunk.CFrame = CFrame.new(ground(at, 1 + math.random() * 12))
			* CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			* CFrame.new(math.random() * 2.5, 0, 0)
		chunk.Anchored = false
		chunk.AssemblyLinearVelocity =
			Vector3.new((math.random() - 0.5) * 26, math.random() * 16, (math.random() - 0.5) * 26)
		task.delay(1.6, function()
			chunk:Destroy()
		end)
	end
end

-- The punch clock ------------------------------------------------------------------------------------
local machine = Instance.new("Model")
machine.Name = "PunchClock"
local case = block("Case", Vector3.new(2.4, 3.6, 1.5), rgb(70, 92, 88), machine)
case.CFrame = CFrame.new(0, 2.6, 0)
local foot = block("Foot", Vector3.new(1.2, 0.9, 1), rgb(40, 44, 46), machine)
foot.CFrame = CFrame.new(0, 0.45, 0)
for side = -1, 1, 2 do
	local dial = block("Dial", Vector3.new(0.1, 1.5, 1.5), CREAM, machine)
	dial.Shape = Enum.PartType.Cylinder
	dial.Material = Enum.Material.Neon
	dial.CFrame = CFrame.new(0, 3.4, side * 0.76) * CFrame.Angles(0, math.pi / 2, 0)
	local slot = block("Slot", Vector3.new(1.3, 0.25, 0.1), rgb(20, 20, 22), machine)
	slot.CFrame = CFrame.new(0, 1.9, side * 0.76)
end
machine.WorldPivot = CFrame.identity
local glow = Instance.new("PointLight")
glow.Color, glow.Range, glow.Brightness = AMBER, 16, 2
glow.Parent = case
local sparks = Instance.new("ParticleEmitter")
sparks.Color = ColorSequence.new(rgb(255, 214, 130))
sparks.LightEmission = 1
sparks.Size = NumberSequence.new(0.25, 0)
sparks.Lifetime = NumberRange.new(0.3, 0.6)
sparks.Speed = NumberRange.new(5, 11)
sparks.SpreadAngle = Vector2.new(70, 70)
sparks.Rate = 0
sparks.Parent = case
machine.Parent = folder
-- A thin column of light above it, so it can be found from anywhere.
local column = block("Column", Vector3.new(60, 0.7, 0.7), AMBER)
column.Shape = Enum.PartType.Cylinder
column.Material = Enum.Material.Neon
column.CastShadow = false
local ring = Instance.new("CylinderHandleAdornment")
ring.Adornee = workspace.Terrain
ring.Color3 = AMBER
ring.Height = 0.05
ring.Radius = rules.workDistance
ring.InnerRadius = rules.workDistance - 0.25
ring.Transparency = 0.3
ring.Parent = folder
local BELOW = CFrame.new(CENTER - Vector3.new(0, 40, 0))

-- The screen -----------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "NightGuard"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local function cover(color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	return frame
end
local flash, black = cover(rgb(150, 16, 10)), cover(rgb(0, 0, 0))
local function label(y: number, size: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.fromScale(0.5, y)
	text.Size = UDim2.new(0.9, 0, 0, size + 6)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = size
	text.TextColor3 = color
	text.ZIndex = 3
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(12, 10, 8)
	stroke.Thickness = 2
	stroke.Parent = text
	return text
end
local timeText, heartText = label(0.07, 34, CREAM), label(0.13, 30, DANGER)
local hint = label(0.76, 24, CREAM)
heartText.RichText = true

-- What the server says -------------------------------------------------------------------------------
local phase: NightGuard.Phase? = nil
local startedAt = 0
local hurt = 0
local drone: AudioPlayer? = nil
local HINTS = {
	calm = "Fix the punch clock",
	sweep = "Hide behind a pillar",
	circle = "Stay in the pillar's shadow",
	lost = "He found you",
	won = "6:00 AM. His shift is over.",
}
local function enter()
	gui.Enabled = true
	drone = Sounds.loop("drone")
	-- Start zoomed out, then give the zoom back.
	player.CameraMaxZoomDistance = 26
	player.CameraMinZoomDistance = 18
	task.delay(0.5, function()
		player.CameraMinZoomDistance = 0.5
	end)
	Lighting.Ambient, Lighting.OutdoorAmbient = rgb(112, 122, 134), rgb(112, 122, 134)
	-- The other floors' buttons and boards stay out of the way.
	task.spawn(function()
		while true do
			player:SetAttribute("InScene", true)
			for _, other in (player.PlayerGui :: Instance):GetChildren() do
				if other:IsA("ScreenGui") and other ~= gui and other.Name ~= "TouchGui" then
					other.Enabled = other.Name == "LoadingCurtain"
				end
			end
			task.wait(0.5)
		end
	end)
end
local began = Storage:WaitForChild("GuardPhase") :: RemoteEvent
began.OnClientEvent:Connect(function(newPhase: NightGuard.Phase, started: number)
	if not gui.Enabled then
		enter()
	end
	local old = phase
	local fresh = not old or math.abs(started - startedAt) > 0.25 or old.kind ~= newPhase.kind
	phase, startedAt = newPhase, started
	if fresh then
		hint.Text = HINTS[newPhase.kind] or ""
		if newPhase.kind == "sweep" or newPhase.kind == "circle" then
			Sounds.play("land", 0.55, 2)
			Sounds.play("jam", 0.5, 0.4)
		elseif newPhase.kind == "turn" then
			Sounds.play("chill", 0.8, 1.6)
		elseif newPhase.kind == "won" then
			for strike = 0, 2 do
				task.delay(strike * 1.4, Sounds.play, "bell", 0.5, 1.4)
			end
		elseif newPhase.kind == "lost" then
			Sounds.play("gate", 0.6, 1)
		end
	end
	for index, pillar in newPhase.pillars do
		if pillar.broken then
			if old and old.pillars[index] and not old.pillars[index].broken then
				shatter(pillar)
				Sounds.play("crack", 0.7, 1)
			end
		end
	end
	if newPhase.done and not (old and old.done) then
		Sounds.play("bell", 0.8, 0.8)
	end
end)
local caught = Storage:WaitForChild("GuardCaught") :: RemoteEvent
caught.OnClientEvent:Connect(function()
	hurt = 1
	Sounds.play("jam", 0.6, 1)
	Sounds.play("breath", 0.8, 1)
end)

-- The player's wrench --------------------------------------------------------------------------------
local wrench = RepairWrench.build()
local actor: Model? = nil
local bend: ((string, number, number, number, number?) -> ())? = nil
local SWING = 0.75
local swing, struck, effort = 0, false, 0
local function smooth(a: number, b: number, t: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
RunService.PreSimulation:Connect(function(dt)
	local character = player.Character
	if not gui.Enabled or not character then
		return
	end
	if actor ~= character then
		actor, bend = character, rig(character)
	end
	local working = player:GetAttribute("GuardWorking") == true
	effort += ((if working then 1 else 0) - effort) * math.min(1, dt * 10)
	swing = if working or swing > 0 then swing + dt else 0
	if swing >= SWING then
		swing, struck = 0, false
	end
	local up, down = smooth(0, 0.3, swing), smooth(0.32, 0.46, swing) ^ 2
	local rest = smooth(0.52, SWING, swing)
	if working and swing > 0.45 and not struck then
		struck = true
		Sounds.play("press", 0.9 + math.random() * 0.2, 0.6)
		Sounds.play("clink", 0.6 + math.random() * 0.15, 0.7)
		sparks:Emit(9)
	end
	local pose = bend
	if pose then
		pose("RightShoulder", 24 + 110 * up - 86 * down - 24 * rest, 0, 0, 0.55 + 0.45 * effort)
		pose("RightElbow", 34 + 20 * up - 34 * down + 14 * rest, 0, 0, 0.55 + 0.45 * effort)
		if effort > 0.05 then
			pose("Waist", 6 * up - 22 * down + 16 * rest, 0, 0, effort)
		end
	end
end)

-- Every frame ----------------------------------------------------------------------------------------
local yaw = 0
local before = ground({ x = 0, z = -rules.ring })
local drift = Vector3.zero
local aiming, wasOn = 0, false

local function drawPillars(now: NightGuard.Phase, t: number)
	for index, part in pillars do
		local pillar = now.pillars[index]
		local up = if pillar then NightGuard.pillarUp(rules, now, pillar, t) else 0
		part.Transparency = if up > 0 then 0 else 1
		part.CanCollide = up > 0.35
		if pillar and up > 0 then
			local shake = if up < 1 then (math.random() - 0.5) * 0.25 else 0
			part.CFrame = CFrame.new(
				ground(pillar, (up - 0.5) * rules.pillarHeight) + Vector3.new(shake, 0, shake)
			) * CFrame.Angles(0, 0, math.pi / 2)
		else
			part.CFrame = BELOW
		end
	end
end

local function drawMachine(now: NightGuard.Phase, t: number, guard: NightGuard.Spot)
	local at = NightGuard.machineAt(rules, now, t)
	local taking = now.kind == "turn" and t >= rules.turn.glideIn + rules.turn.pick * 0.6
	local ready = at ~= nil and at.up >= 1 and not now.done and now.kind ~= "turn"
	column.Transparency = if ready then 0.55 else 1
	ring.Visible = ready
	glow.Enabled = at ~= nil
	if at then
		local face = CFrame.lookAt(ground(at), ground(guard)) -- its back to him
		machine:PivotTo(face * CFrame.new(0, (at.up - 1) * 5, 0))
		column.CFrame = CFrame.new(ground(at, 34)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.CFrame = workspace.Terrain.CFrame:ToObjectSpace(
			CFrame.new(ground(at, 0.1)) * CFrame.Angles(math.pi / 2, 0, 0)
		)
	elseif taking then
		machine:PivotTo(figure.leftHand * CFrame.new(0, -2.6, 0))
	else
		machine:PivotTo(BELOW)
	end
end

RunService.PreRender:Connect(function(dt)
	local now = phase
	if not now then
		return
	end
	local t = workspace:GetServerTimeNow() - startedAt
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local target = if root then root.Position else CENTER
	local guard = NightGuard.guardAt(rules, now, t)
	local beam = NightGuard.beamAt(rules, now, t)

	drawPillars(now, t)
	drawMachine(now, t, guard)

	-- Him.
	local place = ground(guard)
	local velocity = (place - before) / math.max(dt, 1 / 240)
	before = place
	if velocity.Magnitude > 200 then
		velocity = Vector3.zero -- a new fight moved him
	end
	drift = drift:Lerp(velocity, math.min(1, dt * 4))
	local attacking = beam.on or beam.warning ~= nil
	local wish = if attacking
		then math.atan2(-math.cos(beam.aim), -math.sin(beam.aim))
		else math.atan2(place.X - target.X, place.Z - target.Z)
	local turn = (wish - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw += turn * math.min(1, dt * (if beam.on then 14 else 5))
	aiming += ((if attacking then 1 else 0) - aiming) * math.min(1, dt * 5)
	local body = CFrame.new(place) * CFrame.Angles(0, yaw, 0)
	local bending = 0
	if now.kind == "turn" then
		local turnRules = rules.turn
		local pick = (t - turnRules.glideIn) / turnRules.pick
		bending = smooth(-0.3, 0.5, pick) * (1 - smooth(0.7, 1.3, pick))
	end
	figure.pose({
		at = body,
		drift = body:VectorToObjectSpace(drift),
		aiming = aiming,
		bending = bending,
		watching = target + Vector3.new(0, 1.5, 0),
		presence = 1 - math.clamp(drift.Magnitude / 90, 0, 0.55),
		clock = os.clock(),
	})

	rimSpot.WorldPosition = (body * CFrame.new(3, 17, -9)).Position

	-- His light.
	local warning = beam.warning or 0
	hurt = math.max(hurt - dt * 1.1, 0)
	local color = LIGHT:Lerp(DANGER, hurt)
	local clear = if beam.on then 0.52 elseif warning > 0 then 0.97 - 0.12 * warning else 1
	drawLight(now, t, guard, beam, color, clear)
	figure.lens.Color = if beam.on then LIGHT else rgb(90, 74, 48):Lerp(LIGHT, warning)
	spot.Angle = math.clamp(math.deg(beam.half) * 2, 10, 120)
	spot.Brightness = if beam.on then 8 else 0
	shaft.Enabled = beam.on or warning > 0
	shaft.Color = ColorSequence.new(color)
	local thin = if beam.on then 0.72 else 0.97
	shaft.Transparency = NumberSequence.new(thin, 1)
	shaft.Width1 = math.min(2 * math.tan(beam.half) * 70, 40)
	shaftTo.WorldPosition = place + Vector3.new(math.cos(beam.aim) * 70, 1, math.sin(beam.aim) * 70)
	if beam.on and not wasOn then
		Sounds.play("out", 0.7, 1.2)
	end
	wasOn = beam.on

	-- The clock and the screen.
	local progress = tonumber(player:GetAttribute("GuardProgress")) or 0
	shownProgress += (progress - shownProgress) * math.min(1, dt * 5)
	turnClock(shownProgress)
	local minutes = math.floor(45 + 15 * progress + 1e-6)
	timeText.Text = if minutes >= 60 then "6:00 AM" else `5:{minutes} AM`
	local hearts = tonumber(player:GetAttribute("GuardHearts")) or 0
	heartText.Text = string.rep("♥ ", hearts)
		.. `<font transparency="0.7">{string.rep("♥ ", rules.hearts - hearts)}</font>`
	flash.BackgroundTransparency = 1 - 0.55 * hurt
	local dark = 0
	if now.kind == "lost" then
		dark = smooth(rules.lostSeconds - 1.3, rules.lostSeconds - 0.3, t)
	elseif now.kind == "start" then
		dark = 1 - smooth(0.2, 1.6, t)
	elseif now.kind == "won" then
		dark = smooth(rules.wonSeconds - 1.3, rules.wonSeconds - 0.3, t)
	end
	black.BackgroundTransparency = 1 - dark
	if drone then
		drone.Volume = if attacking then 0.5 else 0.25
	end

	-- The wrench in the hand.
	local hand = character
		and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if hand and hand:IsA("BasePart") then
		local palm = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.2, 0)
		wrench:PivotTo(palm * CFrame.Angles(0, RepairWrench.carryYaw(effort), 0))
		wrench.Parent = folder
	else
		wrench.Parent = nil
	end
end)
