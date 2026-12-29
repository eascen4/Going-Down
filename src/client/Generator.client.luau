-- Floor two on the player's device: the dark, the handles and the body turning them, and the
-- bulbs flying to their sockets. The server decides what is found; this only shows it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local BodyMoves = require(Storage.Shared:WaitForChild("BodyMoves"))
local BulbFlight = require(Storage.Shared:WaitForChild("BulbFlight"))
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local GeneratorMotion = require(Storage.Shared:WaitForChild("GeneratorMotion"))
local Moves = require(Storage.Shared:WaitForChild("Moves"))
local Bodies = require(script.Parent:WaitForChild("Bodies"))
local Boosts = require(script.Parent:WaitForChild("Boosts"))
local BulbModel = require(script.Parent:WaitForChild("BulbModel"))
local Clips = require(script.Parent:WaitForChild("Clips"))
local pop = require(script.Parent:WaitForChild("moves"):WaitForChild("BulbPop"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local found = Storage:WaitForChild("BulbFound") :: RemoteEvent
local player = Players.LocalPlayer
local rules = Balance.floorTwo

local rgb = Color3.fromRGB
local room = workspace:WaitForChild("FloorTwo")
local machine = room:WaitForChild("Generator") :: Model

local function rootNow(): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid.RootPart, humanoid
	end
	return nil, nil
end

-- The sockets ---------------------------------------------------------------------------------
type Socket = {
	name: string,
	seat: CFrame,
	-- The bulb that sits in it: a dead one until the first of its kind is found.
	bulb: BulbModel.Bulb,
	light: Light,
	full: number,
	color: Color3,
	-- Found already, and burning steadily: the flight and the lighting are over.
	lit: boolean,
	steady: boolean,
}
local sockets: { [string]: Socket } = {}
for _, bulb in rules.bulbs do
	local name = string.upper(string.sub(bulb.key, 1, 1)) .. string.sub(bulb.key, 2)
	local model = room:WaitForChild("Sockets"):WaitForChild(name)
	local part = model:WaitForChild("Bulb") :: BasePart
	local light = part:WaitForChild("PointLight") :: PointLight
	local lamp = BulbModel.wrap(name, model:WaitForChild("Lamp") :: Model)
	sockets[bulb.key] = {
		name = name,
		seat = lamp.seat,
		bulb = lamp,
		light = light,
		full = light.Brightness,
		color = part:GetAttribute("LitColor") :: Color3,
		lit = false,
		steady = false,
	}
end
local SPENT = rgb(150, 138, 118)

-- `onRoom` is how much of it falls on the room, when that is not the same.
local function setSocket(socket: Socket, power: number, onRoom: number?)
	local falls = onRoom or power
	socket.light.Enabled = falls > 0
	socket.light.Brightness = socket.full * falls
	BulbModel.glow(socket.bulb, power)
end

-- What comes out of the machine -----------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "FoundBulbs"
folder.Parent = workspace
local TOP = Vector3.new(rules.zone.x, rules.zone.y + 3, rules.zone.z)

-- Seconds into the flight, and how it moves: recorded for each bulb, from the machine's cup.
local marks, FPS = pop.marks, pop.fps
local glow = Moves.read(pop.glow, 1)
local flights: { [string]: { bulb: Moves.Track, dead: Moves.Track } } = {}
for _, socket in sockets do
	flights[socket.name] = {
		bulb = Moves.read(pop.tracks[socket.name], 7),
		dead = Moves.read(pop.dead[socket.name], 8),
	}
end

-- A rarer bulb flashes brighter. Several at once share one label per kind.
-- An amount of 0 is one more than you can have: dim, with no bonus.
local function show(rank: number, amount: number, new: boolean): (BulbModel.Bulb, BasePart, Light)
	local bulb = rules.bulbs[rank]
	local socket = sockets[bulb.key]
	local lamp = BulbModel.make(socket.name)
	if amount == 0 then
		local glass = lamp.model:FindFirstChild("Glass") :: BasePart
		glass.Color = SPENT
	end
	lamp.model.Parent = folder
	-- The label and the flash stay upright beside the bulb, which turns over as it flies.
	local mark = Instance.new("Part")
	mark.Name = "Mark"
	mark.Size = Vector3.one * 0.2
	mark.Transparency = 1
	mark.Anchored = true
	mark.CanCollide, mark.CanTouch, mark.CanQuery, mark.CastShadow = false, false, false, false
	mark.Position = TOP
	mark.Parent = folder
	local flash = Instance.new("PointLight")
	flash.Color = if amount > 0 then socket.color else SPENT
	flash.Range = 8 + 4 * rank
	flash.Brightness = 0
	flash.Parent = mark
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(320, 84)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	gui.LightInfluence = 0
	gui.Parent = mark
	local function line(text: string, y: number, size: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(0, y)
		label.Size = UDim2.new(1, 0, 0, size + 8)
		label.Font = Enum.Font.GothamBlack
		label.TextSize = size
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = rgb(30, 20, 12)
		stroke.Parent = label
	end
	local coins, luck = math.round(amount * bulb.value * 100), math.round(amount * bulb.luck * 100)
	line(
		(if new then `NEW! {bulb.name}` else bulb.name)
			.. (if amount > 1 then `  x{amount}` else ""),
		0,
		if new then 30 else 22,
		socket.color
	)
	line(
		if amount > 0 then `+{coins}% coins   +{luck}% luck` else "MAX",
		if new then 40 else 32,
		18,
		rgb(255, 244, 205)
	)
	return lamp, mark, flash
end

local pace = rules.upgrades[1]
local function findSeconds(): number
	return pace.values[tonumber(player:GetAttribute(pace.key)) or 1] / Boosts.value("shopBulbs")
end

local sinceFind, wait = 0, rules.firstFindSeconds
local motion = GeneratorMotion.new()

-- Runs `change` every frame with the seconds since the start, until `seconds` have passed.
local function during(seconds: number, change: (number) -> ())
	local started = os.clock()
	local t = 0
	repeat
		t = math.min(os.clock() - started, seconds)
		change(t)
		RunService.PreRender:Wait()
	until t >= seconds
end

local function fly(rank: number, amount: number, side: number, lift: number)
	local socket = sockets[rules.bulbs[rank].key]
	local flight = flights[socket.name]
	local new = not socket.lit
	socket.lit = true
	local bulb, mark, flash = show(rank, amount, new)
	-- Deeper for rarer bulbs, with a bell under the rarest.
	Sounds.onFloor(
		2,
		"clink",
		(if new then 1.1 else 1.6) - 0.13 * rank,
		if new then 1.4 elseif amount > 0 then 0.8 else 0.35
	)
	if rank >= 4 and amount > 0 then
		Sounds.onFloor(2, "bell", 0.95 - 0.08 * rank, 0.5)
	end
	local row = Vector3.new(side, lift, 0)
	local burst = 0.3 + 0.12 * rank
	local bright = if amount > 0 then 0.6 + 0.7 * rank else 0
	-- One you have already goes no further than the top.
	during(if new then marks.seated else marks.shoot, function(t)
		local frame = t * FPS
		local place = socket.seat * BulbModel.place(Moves.at(flight.bulb, frame))
		place += row * BulbFlight.aside(t, marks)
		if not new then
			bulb.model:ScaleTo(math.max(BulbFlight.size(t, marks), 0.02))
		end
		bulb.model:PivotTo(place)
		mark.Position = place.Position
		flash.Brightness = bright * math.max(0, 1 - t / burst)
		if amount > 0 then
			BulbModel.glow(bulb, Moves.at(glow, frame)[1])
		end
		if new then
			-- The dead one works loose and drops out of the way.
			local dead = Moves.at(flight.dead, frame)
			socket.bulb.model:ScaleTo(math.max(dead[8], 0.02))
			socket.bulb.model:PivotTo(socket.seat * BulbModel.place(dead))
		end
	end)
	if new then
		-- From here the socket's own bulb takes over, in the same place.
		socket.bulb.model:ScaleTo(1)
		socket.bulb.model:PivotTo(socket.seat)
		bulb.model:Destroy()
		local clicked = false
		during((#glow - 1) / FPS - marks.seated, function(t)
			t += marks.seated
			local power = Moves.at(glow, t * FPS)[1]
			if power > 0.5 and not clicked then
				clicked = true
				Sounds.onFloor(2, "press", 0.8, 0.8)
			end
			setSocket(socket, power, if t < marks.seated + 0.05 then 0 else power)
			if t >= marks.on and mark.Name == "Mark" then
				mark.Name = "Lit"
				Sounds.onFloor(2, "bell", if socket.name == "Window" then 0.8 else 1.1, 0.6)
			end
		end)
		setSocket(socket, 1)
		socket.steady = true
	end
	bulb.model:Destroy()
	mark:Destroy()
end

local function restoreSockets()
	for key, socket in sockets do
		-- Found in this run or an earlier one: those stay lit.
		local again = player:GetAttribute("Repaired")
			and ((player:GetAttribute("bulb_" .. key) :: number?) or 0) > 0
		if not socket.lit and (again or player:GetAttribute("lit_" .. key)) then
			socket.lit, socket.steady = true, true
			setSocket(socket, 1)
		end
	end
end
player:GetAttributeChangedSignal("Run"):Connect(restoreSockets)
player:GetAttributeChangedSignal("Repaired"):Connect(restoreSockets)
restoreSockets()

found.OnClientEvent:Connect(function(keys: { string }, extras: { string })
	sinceFind, wait = 0, findSeconds()
	motion:found()
	local amounts, kinds = {} :: { [number]: number }, 0
	for rank, bulb in rules.bulbs do
		for _, key in keys do
			amounts[rank] = if key == bulb.key then (amounts[rank] or 0) + 1 else amounts[rank]
		end
		if table.find(extras, bulb.key) then
			amounts[rank] = amounts[rank] or 0
		end
		kinds += if amounts[rank] then 1 else 0
	end
	-- They burst out side by side, every other one higher, so the labels stay apart.
	local place = 0
	for rank = 1, #rules.bulbs do
		local amount = amounts[rank]
		if amount then
			local side = if kinds == 1
				then (math.random() - 0.5) * 2.5
				else (place - (kinds - 1) / 2) * 4.2
			task.spawn(fly, rank, amount, side, if place % 2 == 1 then 1.1 else 0)
			place += 1
		end
	end
end)

-- The handles -----------------------------------------------------------------------------------
-- Where the body stands from a handle's arm: back from it, and left so the right hand is in line.
local STAND, LEFT = 1.95, 1.1
type Handle = {
	rest: CFrame,
	-- The middle of the grip, from the handle's own middle.
	grip: Vector3,
	stand: Vector3,
}
local handles: { Handle } = {}
for _, name in { "CrankFront", "CrankBack", "CrankLeft", "CrankRight" } do
	local model = machine:WaitForChild(name) :: Model
	local rest = model:GetPivot()
	table.insert(handles, {
		rest = rest,
		grip = rest:PointToObjectSpace((model:WaitForChild("Grip") :: BasePart).Position),
		stand = rest.Position - rest.LookVector * STAND - rest.RightVector * LEFT,
	})
end
-- What shakes: everything you see. The boxes you stand on and bump into stay still.
-- Each part keeps its place from the point it turns about, and that point's place in the machine.
type Moving = { part: BasePart, offset: CFrame, about: CFrame, handle: Model?, name: string }
local base = machine:GetPivot()
local moving: { Moving } = {}
local movingParts: { BasePart }, places: { CFrame } = {}, {}
for _, part in machine:GetDescendants() do
	if part:IsA("BasePart") and part.Name ~= "Solid" then
		local parent = part.Parent :: Instance
		local handle = if parent ~= machine then parent :: Model else nil
		local about = if handle then handle:GetPivot() else part:GetPivot()
		table.insert(moving, {
			part = part,
			offset = about:ToObjectSpace(part.CFrame),
			about = base:ToObjectSpace(about),
			handle = handle,
			name = part.Name,
		})
		table.insert(movingParts, part)
		table.insert(places, part.CFrame)
	end
end
-- The gauges lean back; their needles turn about the way the faces look.
local FACE = Vector3.new(0, math.sin(math.rad(35)), math.cos(math.rad(35)))
local function drawMachine(pose: GeneratorMotion.Pose)
	local body = base
		* CFrame.new(pose.x, pose.y, pose.z)
		* CFrame.Angles(math.rad(pose.tipX), math.rad(pose.tipY), math.rad(pose.tipZ))
	for index, item in moving do
		local at = body * item.about
		if item.handle then
			at *= CFrame.Angles(0, 0, -pose.turn)
		elseif item.name == "Drum" or item.name == "DrumCopper" then
			at *= CFrame.Angles(-pose.drum, 0, 0)
		elseif item.name == "Cup" then
			at *= CFrame.new(0, pose.cup, 0)
		elseif string.sub(item.name, 1, 6) == "Needle" then
			local which = tonumber(string.sub(item.name, 7)) :: number
			at *= CFrame.fromAxisAngle(FACE, math.rad(-120 * pose.needles[which]))
		end
		places[index] = at * item.offset
	end
	workspace:BulkMoveTo(movingParts, places, Enum.BulkMoveMode.FireCFrameChanged)
end
local line: { BasePart } = {}
for _, mark in room:WaitForChild("CrankZone"):GetChildren() do
	table.insert(line, mark :: BasePart)
end
local MARK, MARK_LIT = rgb(140, 104, 52), rgb(255, 208, 120)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Where the player pushes the stick or keys, so they can always walk off.
local walk = game:GetService("StarterPlayer")
	:WaitForChild("PlayerModule")
	:WaitForChild("InputContexts")
	:WaitForChild("CharacterContext")
	:WaitForChild("MoveAction") :: InputAction
local function steering(): boolean
	local push = walk:GetState()
	return typeof(push) == "Vector2" and push.Magnitude > 0.05
end

local inZone = false
local stillFor = 0
local nearest: Handle? = nil
-- After the controls have set the walk direction for this frame.
RunService:BindToRenderStep("CrankWalk", Enum.RenderPriority.Input.Value + 1, function(dt)
	local root, humanoid = rootNow()
	inZone = root ~= nil
		and humanoid ~= nil
		and player:GetAttribute("Floor") == 2
		and not player:GetAttribute("InScene")
		and FloorTwo.inZone(rules, root.Position.X, root.Position.Y, root.Position.Z)
	stillFor = if inZone and not steering() then stillFor + dt else 0
	if not root or not humanoid or stillFor < 0.15 then
		nearest = nil
		return
	end
	if not nearest then
		local best = math.huge
		for _, handle in handles do
			local away = flat(handle.stand - root.Position).Magnitude
			if away < best then
				nearest, best = handle, away
			end
		end
	end
	local target = nearest :: Handle
	local gap = flat(target.stand - root.Position)
	-- Step up to the handle, but don't push against the machine forever.
	if gap.Magnitude > 0.25 and stillFor < 1.6 then
		humanoid:Move(gap.Unit * math.clamp(gap.Magnitude / 1.6, 0.25, 1), false)
	end
end)

-- The body ----------------------------------------------------------------------------------------
local slow, fast = Clips.get("CrankSlow"), Clips.get("CrankFast")
-- How far the handles have turned, and how fast they do, in radians.
local turned, turning, speed = 0, 0, 0
-- The seconds between bulbs of someone else who cranks here, while there is one.
local otherWait: number? = nil
local crank = rules.upgrades[1]

-- Where a handle's grip will be when this frame is drawn: the handles turn after the bodies.
local function gripAt(handle: Handle, dt: number): Vector3
	return handle.rest * CFrame.Angles(0, 0, -(turned + turning * dt)) * handle.grip
end

Bodies.add("crank", 30, function(who, dt)
	local at = who.root.Position
	if who.floor ~= 2 or not FloorTwo.inZone(rules, at.X, at.Y, at.Z) then
		return nil
	end
	local target = if who.own then nearest else nil
	if not who.own and who.speed < 2 then
		for _, handle in handles do
			if flat(handle.stand - at).Magnitude < 1.4 then
				target = handle
			end
		end
	end
	if not target or flat(target.stand - at).Magnitude >= 1.4 then
		return nil
	end
	local level = tonumber(who.player:GetAttribute(crank.key)) or 1
	local due = crank.values[level] or crank.values[1]
	if who.own then
		-- Face the machine.
		local look = CFrame.lookAt(at, at + flat(target.rest.LookVector))
		who.root.CFrame = who.root.CFrame:Lerp(look, math.min(1, dt * 10))
	else
		otherWait = due
	end
	local angle = turned + turning * dt
	local function poseOf(clip: Clips.Clip): Clips.Pose
		return Clips.pose(clip, BodyMoves.crankFrame(clip.handle, clip.turns, angle), true)
	end
	return {
		key = "crank",
		blend = 0.25,
		pose = Clips.mix(poseOf(slow), poseOf(fast), BodyMoves.crankPace(due)),
		lower = 1,
		upper = 1,
		right = { at = gripAt(target, dt), amount = 1 },
	}
end)

-- Every frame: the handles, the needle, the marked line, the sound and the dark -------------------
local motor: AudioPlayer? = nil
local lastTurn = 0
local bright = Lighting.Ambient
local DARK = rgb(38, 45, 48)
local depth, lineLit = 0, 0
local others = 0
RunService.PreRender:Connect(function(dt)
	speed += ((if inZone then 1 else 0) - speed) * math.min(1, dt * (if inZone then 3 else 1.6))
	if inZone then
		sinceFind = math.min(sinceFind + dt, wait)
	end
	-- When someone else cranks, you see the machine turn under their hands, without its sound.
	local shared = otherWait
	otherWait = nil
	others += ((if shared then 1 else 0) - others) * math.min(1, dt * (if shared then 3 else 1.6))
	turning = 0
	if speed > 0.01 or others > 0.01 or not motion:resting() then
		-- A faster crank turns faster.
		local mine = inZone or not shared
		local pose = motion:step(
			dt,
			math.max(speed, others),
			if mine then sinceFind / wait else 0,
			if mine then findSeconds() else shared :: number
		)
		turning = (pose.turn - turned) / math.max(dt, 0.001)
		turned = pose.turn
		drawMachine(pose)
		local turn = math.floor(turned / math.pi)
		if turn > lastTurn then
			lastTurn = turn
			if speed > 0.01 then
				Sounds.onFloor(2, "press", 0.5 + 0.1 * (turn % 2), 0.18 * speed)
			end
		end
	end

	local voice = motor
	if inZone and not voice then
		voice = Sounds.motor()
		motor = voice
	end
	if voice then
		voice.Volume = if player:GetAttribute("Floor") == 2 then 0.3 * speed else 0
		voice.PlaybackSpeed = 0.3 + 0.16 * speed * math.sqrt(pace.values[1] / findSeconds())
	end

	local lit = math.clamp(lineLit + (if inZone then dt else -dt) * 4, 0, 1)
	if lit ~= lineLit then
		lineLit = lit
		for _, mark in line do
			mark.Color = MARK:Lerp(MARK_LIT, lit)
		end
	end

	-- The life in the lit bulbs, only while you are on their floor.
	local height = workspace.CurrentCamera.CFrame.Position.Y
	if height < -10 and height > -45 then
		local now = os.clock()
		for _, socket in sockets do
			if socket.steady then
				BulbModel.live(socket.bulb, now)
				if socket.name == "Switchboard" then
					setSocket(socket, BulbModel.flicker(now))
				end
			end
		end
	end

	-- Floor two is darker than the others. It fades, so a view that jumps between cars doesn't.
	local down = workspace.CurrentCamera.CFrame.Position.Y < -10
	local goal = math.clamp(depth + (if down then dt else -dt) * 1.2, 0, 1)
	if goal ~= depth then
		depth = goal
		Lighting.Ambient = bright:Lerp(DARK, depth)
	end
end)
