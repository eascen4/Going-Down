-- The lost luggage on the player's device: cases sliding in, the wrench, the hits, the bursts and the
-- keys. The server decides what is hit and what it pays; this only shows it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local BodyMoves = require(Storage.Shared:WaitForChild("BodyMoves"))
local CaseMotion = require(Storage.Shared:WaitForChild("CaseMotion"))
local FloorThree = require(Storage.Shared:WaitForChild("FloorThree"))
local Moves = require(Storage.Shared:WaitForChild("Moves"))
local Belongings = require(script.Parent:WaitForChild("Belongings"))
local Bodies = require(script.Parent:WaitForChild("Bodies"))
local CaseModel = require(script.Parent:WaitForChild("CaseModel"))
local Clips = require(script.Parent:WaitForChild("Clips"))
local Popups = require(script.Parent:WaitForChild("Popups"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local arrived = Storage:WaitForChild("LuggageArrived") :: RemoteEvent
local swung = Storage:WaitForChild("LuggageSwing") :: RemoteEvent
local recorded = script.Parent:WaitForChild("moves")
local CaseHits = require(recorded:WaitForChild("CaseHits"))
local CaseBursts = require(recorded:WaitForChild("CaseBursts"))
local ChuteFlaps = require(recorded:WaitForChild("ChuteFlaps"))
local LampSwing = require(recorded:WaitForChild("LampSwing"))
local player = Players.LocalPlayer
local rules = Balance.floorThree

local rgb = Color3.fromRGB
local FLOOR = rules.room.bottom

local function here(): boolean
	return player:GetAttribute("Floor") == 3 and not player:GetAttribute("InScene")
end
local function rootNow(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end

local function place(row: { number }): CFrame
	return CFrame.new(row[1], row[2], row[3], row[4], row[5], row[6], row[7])
end
local function stretched(row: { number }): Vector3
	return Vector3.new(row[8], row[9], row[10])
end

-- Health bars -------------------------------------------------------------------------------------
-- One appears over a case at its first hit, and fades when you leave the case alone.
type Bar = {
	spot: Attachment,
	board: BillboardGui,
	gui: CanvasGroup,
	fill: Frame,
	lost: Frame,
	share: number,
	quiet: number,
}
local function strip(parent: Instance, color: Color3): Frame
	local item = Instance.new("Frame")
	item.Size = UDim2.fromScale(1, 1)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.Parent = parent
	return item
end
local function newBar(model: Model, wide: number): Bar
	local at, size = model:GetBoundingBox()
	local half = (
		math.abs(at.RightVector.Y) * size.X
		+ math.abs(at.UpVector.Y) * size.Y
		+ math.abs(at.LookVector.Y) * size.Z
	) / 2
	local spot = Instance.new("Attachment")
	spot.Parent = workspace.Terrain
	spot.WorldPosition = at.Position + Vector3.new(0, half + 0.8, 0)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(wide, 0.22 + 0.05 * wide)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Parent = spot
	local gui = Instance.new("CanvasGroup")
	gui.Size = UDim2.fromScale(1, 1)
	gui.BackgroundColor3 = rgb(84, 72, 60)
	gui.BorderSizePixel = 0
	gui.Parent = board
	local edge = Instance.new("UIPadding")
	local gap = UDim.new(0.16, 0)
	edge.PaddingTop, edge.PaddingBottom = gap, gap
	edge.PaddingLeft, edge.PaddingRight = UDim.new(0.02, 0), UDim.new(0.02, 0)
	edge.Parent = gui
	-- What the last hit took stays pale for a moment before it drains.
	local lost = strip(gui, rgb(255, 240, 208))
	local fill = strip(gui, rgb(232, 158, 58))
	return { spot = spot, board = board, gui = gui, fill = fill, lost = lost, share = 1, quiet = 0 }
end
local function drain(bar: Bar, left: number, dt: number)
	bar.quiet += dt
	bar.board.Enabled = here() -- they draw over walls, so also not from other floors
	bar.fill.Size = UDim2.fromScale(left, 1)
	if bar.quiet > 0.15 then
		bar.share += (left - bar.share) * math.min(1, dt * 12)
	end
	bar.lost.Size = UDim2.fromScale(bar.share, 1)
	bar.gui.GroupTransparency = math.clamp((bar.quiet - 3) / 0.5, 0, 1)
end

-- The cases --------------------------------------------------------------------------------------
type Bag = {
	case: CaseModel.Case,
	look: string,
	kind: string,
	-- Big suitcases are the ordinary ones, enlarged.
	size: number,
	-- Where its base stands, front towards +Z, and how it lies there.
	floor: CFrame,
	rest: CFrame,
	lying: boolean,
	since: number,
	sliding: boolean,
	inChute: boolean,
	-- 0 when whole, 1 when about to burst.
	hurt: number,
	-- Seconds since the last blow, and where the recorded one is played: its -Z is away from you.
	hit: number,
	struck: CFrame,
	gapes: boolean,
	bar: Bar?,
}
local bags: { [number]: Bag } = {}
local folder = Instance.new("Folder")
folder.Name = "Luggage"
folder.Parent = workspace

local top = Vector3.new(rules.chuteTop.x, rules.chuteTop.y, rules.chuteTop.z)
local foot = Vector3.new(rules.chuteEnd.x, rules.chuteEnd.y, rules.chuteEnd.z)

-- A golden case has its own model. It sparkles and lights the floor.
local GOLDEN = "GoldenCase"
local function gild(case: CaseModel.Case)
	local gold = case.model:FindFirstChild("Gold")
	Popups.sparkle:Clone().Parent = gold
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 208, 110)
	light.Range = 9
	light.Brightness = 1.6
	light.Parent = gold
end
-- The model for a bag as it is now.
local function dress(look: string, kind: string, gapes: boolean): CaseModel.Case
	local name = if kind == "golden" then GOLDEN else look
	local case = if gapes then CaseModel.gaping(name) else CaseModel.whole(name)
	if kind == "golden" then
		gild(case)
	end
	for _, item in case.items do
		-- You can walk through luggage, except the heavy trunk.
		item.part.CanCollide = item.piece == "Solid"
	end
	return case
end

-- `fresh` starts a new run: whatever lies here is gone.
arrived.OnClientEvent:Connect(function(list: { FloorThree.Case }, fresh: boolean?)
	if fresh then
		for _, bag in bags do
			bag.case.model:Destroy()
			if bag.bar then
				bag.bar.spot:Destroy()
				bag.bar.gui:Destroy()
				bag.bar.board:Destroy()
			end
		end
		table.clear(bags)
	end
	for _, arriving in list do
		local size = if arriving.kind == "big" then rules.bigSize else 1
		local floor = CFrame.new(arriving.x, FLOOR, arriving.z) * CFrame.Angles(0, arriving.turn, 0)
		local rest = floor
		if arriving.lying then
			rest *= CFrame.new(0, 0.7 * size, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(
				0,
				-1.1 * size,
				0
			)
		end
		local sliding = arriving.landsIn > 0
		local hurt = 1 - arriving.left / arriving.tough
		local gapes = CaseMotion.gapes(hurt)
		local case = dress(arriving.look, arriving.kind, gapes)
		bags[arriving.id] = {
			case = case,
			look = arriving.look,
			kind = arriving.kind,
			size = size,
			floor = floor,
			rest = rest,
			lying = arriving.lying,
			-- The later ones of a drop wait their turn behind the flaps.
			since = os.clock() + arriving.landsIn - rules.slideSeconds,
			sliding = sliding,
			inChute = sliding,
			hurt = hurt,
			hit = 9,
			struck = floor,
			gapes = gapes,
			bar = nil,
		}
		CaseModel.put(case, if sliding then CFrame.new(top) else rest, Vector3.one * size)
		CaseModel.flush()
		case.model.Parent = folder
	end
end)

-- The rubber flaps ---------------------------------------------------------------------------------
type Hanging = { part: BasePart, offset: CFrame, track: Moves.Track }
local flaps: { Hanging } = {}
local chute = workspace:WaitForChild("FloorThree"):WaitForChild("Chute") :: Model
for name, text in ChuteFlaps.tracks do
	local flap = chute:WaitForChild(name) :: BasePart
	table.insert(flaps, {
		part = flap,
		offset = flap:GetPivot():ToObjectSpace(flap.CFrame),
		track = Moves.read(text, 7),
	})
end
local flapRests: { CFrame } = {}
for index, flap in flaps do
	flapRests[index] = flap.part:GetPivot()
end
local FLAPS_LAST = (#flaps[1].track - 1) / ChuteFlaps.fps
local flapAge = FLAPS_LAST
local function swayFlaps(dt: number)
	if flapAge >= FLAPS_LAST then
		return
	end
	flapAge += dt
	for index, flap in flaps do
		flap.part.CFrame = flapRests[index]
			* place(Moves.at(flap.track, flapAge * ChuteFlaps.fps))
			* flap.offset
	end
end

local FALL = 0.42 -- the share of the slide spent on the chute
local function slide(bag: Bag, now: number)
	local k = math.clamp((now - bag.since) / rules.slideSeconds, 0, 1)
	local at: Vector3
	if k < FALL then
		local down = k / FALL
		at = top:Lerp(foot, down * down)
	else
		-- Off the end of the chute and across the floor, slowing down.
		local along = 1 - (1 - (k - FALL) / (1 - FALL)) ^ 2.4
		at = foot:Lerp(bag.rest.Position, along)
	end
	if bag.inChute and at.X < 24.4 then
		-- Out through the flaps.
		bag.inChute = false
		if here() then
			flapAge = 0
		end
	end
	if k == 1 then
		bag.sliding = false
		CaseModel.put(bag.case, bag.rest, Vector3.one * bag.size)
		if here() then
			Sounds.onFloor(
				3,
				"land",
				0.9 + math.random() * 0.25,
				if bag.kind == "trunk" then 1.8 else 0.7 * bag.size
			)
		end
		return
	end
	local slope = math.clamp(1 - (k - FALL * 0.8) / 0.12, 0, 1) * 0.5
	local spin = CFrame.Angles(0, (1 - k) ^ 2 * 7, slope)
	CaseModel.put(bag.case, CFrame.new(at) * spin * bag.rest.Rotation, Vector3.one * bag.size)
end

local blows: { [string]: Moves.Track } = {}
for kind, text in CaseHits.tracks do
	blows[kind] = Moves.read(text, 10)
end
local function blowsOf(bag: Bag): Moves.Track
	return if bag.kind == "trunk" then blows.trunk else blows.suitcase
end
-- One row of the recorded blows, played away from whoever struck it.
local function toss(bag: Bag, row: { number })
	local stretch = stretched(row)
	if bag.lying then
		-- What is up for the room is the side it lies on.
		stretch = Vector3.new(stretch.X, stretch.Z, stretch.Y)
	end
	local at = place(row)
	-- A big one jumps higher.
	at = at.Rotation + at.Position * bag.size
	CaseModel.put(
		bag.case,
		bag.struck * at * bag.struck:ToObjectSpace(bag.rest),
		stretch * bag.size
	)
end
local function react(bag: Bag)
	local from, to = CaseMotion.blow(bag.hurt)
	toss(bag, Moves.at(blowsOf(bag), math.min(from + bag.hit, to - 1 / 60) * CaseHits.fps))
end

-- The bursts ---------------------------------------------------------------------------------------
type Burst = {
	bag: Bag,
	age: number,
	kind: string,
	crowd: number,
	pieces: CaseModel.Case?,
	spilled: boolean,
}
type Break = {
	opens: number,
	spill: number,
	fps: number,
	middle: { [string]: Vector3 },
	tracks: { [string]: Moves.Track },
}
local breaks: { [string]: Break } = {}
for kind, burst in CaseBursts do
	local middle, tracks = {}, {}
	for piece, at in burst.middle do
		middle[piece] = Vector3.new(at[1], at[2], at[3])
		tracks[piece] = Moves.read(burst.pieces[piece], 10)
	end
	breaks[kind] = {
		opens = burst.opens,
		spill = burst.spill,
		fps = burst.fps,
		middle = middle,
		tracks = tracks,
	}
end
local bursts: { Burst } = {}
local LIMIT = 170 -- parts of broken cases at once
local broken = 0
local FADE = 0.35

local function burst(bag: Bag, crowd: number)
	table.insert(bursts, {
		bag = bag,
		age = 0,
		kind = if bag.kind == "trunk" then "trunk" else "suitcase",
		crowd = crowd,
		pieces = nil,
		spilled = false,
	})
end

local function scatter(item: Burst, case: CaseModel.Case, how: Break)
	local bag = item.bag
	local t = item.age - how.opens
	local frame = t * how.fps
	-- One that lay on its side rights itself as it flies apart.
	local lies = bag.floor:ToObjectSpace(bag.rest):Lerp(CFrame.new(), math.min(t / 0.4, 1))
	local settle = math.min(t / 0.6, 1)
	local done: { [string]: boolean } = {}
	for _, part in case.items do
		local name = part.piece
		if done[name] then
			continue
		end
		done[name] = true
		-- A hat box has a bow where a suitcase has its handle.
		local known = if how.tracks[name] then name else "Handle"
		local row = Moves.at(how.tracks[known], frame)
		local at = place(row)
		-- From this case's own middle, though it is another shape than the recorded one.
		local shift = part.middle - how.middle[known]
		shift = Vector3.new(shift.X, shift.Y * (1 - settle), shift.Z)
		local spot = (at.Position + shift) * bag.size
		CaseModel.put(
			case,
			bag.floor * lies * (at.Rotation + spot),
			stretched(row) * bag.size,
			name
		)
	end
	local left = CaseMotion.lies(item.crowd, item.kind == "trunk") - t
	if left < FADE then
		for _, part in case.items do
			part.part.Transparency = math.clamp(1 - left / FADE, 0, 1)
		end
	end
end

local function stepBursts(dt: number)
	for index = #bursts, 1, -1 do
		local item = bursts[index]
		local bag, how = item.bag, breaks[item.kind]
		local before = item.age
		item.age += dt
		if not item.spilled and item.age >= how.spill then
			item.spilled = true
			Belongings.spill(bag.look, bag.floor.Position, item.crowd, bag.size)
		end
		local case = item.pieces
		if not case and CaseMotion.opens(before, item.age, how.opens) then
			bag.case.model:Destroy()
			local fresh = CaseModel.pieces(if bag.kind == "golden" then GOLDEN else bag.look)
			if broken + #fresh.items <= LIMIT then
				broken += #fresh.items
				fresh.model.Parent = folder
				case, item.pieces = fresh, fresh
			else
				fresh.model:Destroy()
			end
		end
		if case then
			scatter(item, case, how)
		elseif item.age < how.opens then
			-- It swells and shakes until the locks give.
			toss(bag, Moves.at(blowsOf(bag), (4 * CaseMotion.BLOW + item.age) * CaseHits.fps))
		end
		if
			item.spilled
			and item.age - how.opens >= CaseMotion.lies(item.crowd, item.kind == "trunk")
		then
			if case then
				broken -= #case.items
				case.model:Destroy()
			end
			bursts[index] = bursts[#bursts]
			bursts[#bursts] = nil
		end
	end
end

-- Keys flying to the player ------------------------------------------------------------------------
type Key = {
	parts: { BasePart },
	offsets: { CFrame },
	at: Vector3,
	speed: Vector3,
	age: number,
	wait: number,
	from: Vector3?,
	spin: number,
}
local keys: { Key } = {}
local lastJingle = 0
local function throwKeys(at: Vector3, amount: number)
	-- A fixed number at most, however much they are worth.
	local count = math.min(amount, if amount >= 70 then 16 else 8, 40 - #keys)
	for index = 1, count do
		local parts, offsets = Belongings.looseKey()
		local angle = math.random() * math.pi * 2
		local out = 4 + math.random() * 6
		table.insert(keys, {
			parts = parts,
			offsets = offsets,
			at = at + Vector3.new(0, 1, 0),
			speed = Vector3.new(
				math.cos(angle) * out,
				14 + math.random() * 6,
				math.sin(angle) * out
			),
			age = 0,
			wait = 0.38 + index * 0.03,
			from = nil,
			spin = math.random() * 6,
		})
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}
local function flyKeys(dt: number, root: BasePart?)
	for index = #keys, 1, -1 do
		local key = keys[index]
		key.age += dt
		local size = 1
		if key.age < key.wait then
			key.speed -= Vector3.new(0, 38 * dt, 0)
			key.at += key.speed * dt
			key.at = Vector3.new(key.at.X, math.max(key.at.Y, FLOOR + 0.4), key.at.Z)
		else
			local from = key.from or key.at
			key.from = from
			local k = math.min((key.age - key.wait) / 0.26, 1)
			key.at = if root then from:Lerp(root.Position, k * k) else from
			size = 1 - 0.5 * k
			if k == 1 then
				for _, part in key.parts do
					part:Destroy()
				end
				keys[index] = keys[#keys]
				keys[#keys] = nil
				local now = os.clock()
				if now - lastJingle > 0.07 then
					lastJingle = now
					Sounds.onFloor(3, "keys", 1.05 + math.random() * 0.3, 0.8)
				end
				continue
			end
		end
		key.spin += dt * 13
		local cf = CFrame.new(key.at) * CFrame.Angles(key.spin * 0.6, key.spin, 0)
		for number, part in key.parts do
			table.insert(moving, part)
			local offset = key.offsets[number]
			table.insert(places, cf * CFrame.new(offset.Position * size) * offset.Rotation)
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
end

-- The hanging lamp, which swings when a trunk bursts -----------------------------------------------
local lamp =
	workspace:WaitForChild("FloorThree"):WaitForChild("Lights"):WaitForChild("HangingLamp") :: Model
local hook = lamp:GetPivot()
-- The shade hangs from a loop in the cable and swings a little later than it.
local LOOP = CFrame.new(0, -2.62, 0)
local swings =
	{ Cable = Moves.read(LampSwing.tracks.Cable, 7), Shade = Moves.read(LampSwing.tracks.Shade, 7) }
local lampParts: { { part: BasePart, offset: CFrame, shade: boolean } } = {}
for _, part in lamp:GetChildren() do
	if part:IsA("BasePart") and part.Name ~= "CeilingRose" then
		local shade = part.Name ~= "Cable"
		table.insert(lampParts, {
			part = part,
			offset = (if shade then hook * LOOP else hook):ToObjectSpace(part.CFrame),
			shade = shade,
		})
	end
end
local LAMP_LAST = (#swings.Cable - 1) / LampSwing.fps
local lampAge = LAMP_LAST
local function swingLamp(dt: number)
	if lampAge >= LAMP_LAST then
		return
	end
	lampAge += dt
	local frame = lampAge * LampSwing.fps
	local cable = hook * place(Moves.at(swings.Cable, frame))
	local shade = cable * LOOP * place(Moves.at(swings.Shade, frame))
	for _, item in lampParts do
		item.part.CFrame = (if item.shade then shade else cable) * item.offset
	end
end

-- The circle on the floor --------------------------------------------------------------------------
local anchor = Instance.new("Part")
anchor.Size = Vector3.one * 0.1
anchor.Transparency = 1
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Parent = folder
local function circle(transparency: number): CylinderHandleAdornment
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = anchor
	ring.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	ring.Height = 0.02
	ring.Color3 = rgb(255, 196, 96)
	ring.Transparency = transparency
	ring.Parent = anchor
	return ring
end
local fill, edge, wave = circle(0.93), circle(0.45), circle(1)
local circleSize, pulse, waveAge = rules.circle, 0, 9
-- The circle flashes when an upgrade is bought.
for _, upgrade in rules.upgrades do
	player:GetAttributeChangedSignal(upgrade.key):Connect(function()
		pulse = if (tonumber(player:GetAttribute(upgrade.key)) or 1) > 1 then 1 else 0
	end)
end

-- The wrench, held in the right hand ----------------------------------------------------------------
local RepairWrench = require(script.Parent:WaitForChild("RepairWrench"))
local standing, running = Clips.get("CarryIdle"), Clips.get("CarryWalk")
local swingClips = {
	Right = Clips.get("WrenchRight"),
	Overhead = Clips.get("WrenchOverhead"),
	Trunk = Clips.get("WrenchTrunk"),
}
-- Studs that the recorded run covers in one round of its frames.
local STRIDE = 16 * running.frames / running.fps
type Carrier = {
	wrench: Model,
	-- The wrench's turn in the hand, in degrees, and the last frame it was carried in.
	yaw: number,
	seen: number,
	stood: number,
	ran: number,
	-- From 0, standing, to 1, running; and how much the legs follow the recording.
	pace: number,
	legs: number,
	count: number,
	-- Seconds since the last swing began, which one it is, and how far to the left it goes, in degrees.
	age: number,
	clip: Clips.Clip,
	twist: number,
}
local carriers: { [Player]: Carrier } = {}
local tick = 0
local function carrierOf(whose: Player): Carrier
	local carrier = carriers[whose]
	if not carrier then
		carrier = {
			wrench = RepairWrench.build(),
			yaw = standing.yaw[1],
			seen = 0,
			stood = 0,
			ran = 0,
			pace = 0,
			legs = 0,
			count = 0,
			age = 9,
			clip = swingClips.Right,
			twist = 0,
		}
		carriers[whose] = carrier
	end
	return carrier
end
Players.PlayerRemoving:Connect(function(whose)
	if carriers[whose] then
		carriers[whose].wrench:Destroy()
		carriers[whose] = nil
	end
end)
local function swingAt(whose: Player, hits: { FloorThree.Hit })
	local who = Bodies.of(whose)
	if not who then
		return
	end
	local carrier, at = carrierOf(whose), who.root.Position
	local hit = BodyMoves.aim(hits, at.X, at.Z)
	if hit then
		carrier.count += 1
		carrier.clip = swingClips[BodyMoves.swing(carrier.count, hit.kind == "trunk")]
		carrier.age = 0
		local to = who.root.CFrame:PointToObjectSpace(Vector3.new(hit.x, at.Y, hit.z))
		carrier.twist = math.clamp(math.deg(math.atan2(-to.X, -to.Z)), -65, 65)
	end
end

local function ease(a: number, b: number, t: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
Bodies.add("carry", 40, function(who, dt)
	if who.floor ~= 3 then
		return nil
	end
	local carrier = carrierOf(who.player)
	carrier.seen = tick
	local quick = math.min(1, dt * 10)
	carrier.age += dt
	carrier.stood += dt
	carrier.ran += who.speed * dt / (STRIDE * who.skeleton.size)
	carrier.pace += (math.clamp(who.speed / 8, 0, 1) - carrier.pace) * quick
	-- In the air, or stepping sideways, the legs do what Roblox makes them do.
	local along = who.root.AssemblyLinearVelocity:Dot(who.root.CFrame.LookVector)
	local free = not who.grounded or (who.speed > 2 and along < who.speed * 0.7)
	carrier.legs += ((if free then 0 else 1) - carrier.legs) * quick
	local pose = Clips.mix(
		Clips.pose(standing, carrier.stood * standing.fps, true),
		Clips.pose(running, carrier.ran * running.frames, true),
		carrier.pace
	)
	carrier.yaw = standing.yaw[1]
	local clip, frame = carrier.clip, carrier.age * carrier.clip.fps
	local key, blend = "carry", 0.15
	if frame <= clip.frames - 1 then
		-- Running, only the upper body swings. It turns to what it hits, on top of the hips.
		local swing = Clips.pose(clip, frame, false)
		local hips = pose.Root:Lerp(swing.Root, 1 - carrier.pace).Rotation
		local turn = math.rad(carrier.twist)
			* ease(0, 0.12, carrier.age)
			* (1 - ease(0.36, 0.55, carrier.age))
		local mixed: Clips.Pose = {}
		for joint, at in pose do
			local upper = joint == "Waist"
				or joint == "Neck"
				or string.find(joint, "Shoulder") ~= nil
				or string.find(joint, "Elbow") ~= nil
				or string.find(joint, "Wrist") ~= nil
			mixed[joint] = at:Lerp(swing[joint], if upper then 1 else 1 - carrier.pace)
		end
		mixed.Waist = hips:Inverse() * CFrame.Angles(0, turn, 0) * hips * mixed.Waist
		pose = mixed
		carrier.yaw = Clips.number(clip.yaw, frame)
		key, blend = `swing{carrier.count}`, 0.05
	end
	return { key = key, blend = blend, pose = pose, lower = carrier.legs, upper = 1 }
end)

-- After the bodies have moved, so it never trails behind the hand.
local function drawWrenches()
	tick += 1
	for whose, carrier in carriers do
		local who = Bodies.of(whose)
		local palm = who and carrier.seen >= tick - 1 and who.skeleton.palm("Right")
		if palm then
			carrier.wrench:PivotTo(palm * CFrame.Angles(0, math.rad(carrier.yaw), 0))
		end
		carrier.wrench.Parent = if palm then folder else nil
	end
end

-- Hits --------------------------------------------------------------------------------------------
local function strike(hits: { FloorThree.Hit })
	local root = rootNow()
	local from = if root then root.Position else Vector3.zero
	local crowd, trunkBurst = 0, false
	for _, hit in hits do
		crowd += if hit.keys and bags[hit.id] then 1 else 0
	end
	waveAge = 0
	local ordinary, big, trunk = false, false, false
	for _, hit in hits do
		local bag = bags[hit.id]
		if not bag then
			continue
		end
		local away = bag.rest.Position - from
		away = Vector3.new(away.X, 0, away.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		bag.struck = CFrame.lookAlong(bag.floor.Position, away)
		bag.hurt = 1 - hit.left / hit.tough
		bag.hit = 0
		bag.sliding = false
		local bar = bag.bar
			or newBar(bag.case.model, if hit.kind == "trunk" then 5.5 else 2.4 * bag.size)
		bag.bar = bar
		bar.quiet = 0
		if hit.kind == "trunk" then
			trunk = true
		else
			ordinary = true
			big = big or hit.kind == "big"
		end
		local pay = hit.keys
		if not pay and not bag.gapes and CaseMotion.gapes(bag.hurt) then
			-- The lock gives up first: the lid stands open, with the light of the keys inside.
			bag.gapes = true
			local before = bag.case.model
			bag.case = dress(bag.look, bag.kind, true)
			CaseModel.put(bag.case, bag.rest, Vector3.one * bag.size)
			bag.case.model.Parent = folder
			before:Destroy()
			Sounds.onFloor(3, "clink", 0.7, 0.8)
		end
		if pay then
			bags[hit.id] = nil
			bar.spot:Destroy()
			local at = bag.floor.Position + Vector3.yAxis
			trunkBurst = trunkBurst or hit.kind == "trunk"
			throwKeys(at, pay)
			burst(bag, crowd)
			local golden = hit.kind == "golden"
			Popups.show(
				at + Vector3.new(0, 1.6, 0),
				if golden then `GOLDEN! +{pay}` else `+{pay}`,
				golden or hit.kind == "trunk"
			)
		end
	end
	if ordinary then
		Sounds.onFloor(3, "thump", (if big then 0.55 else 0.72) + math.random() * 0.16, 1)
	end
	if trunk then
		Sounds.onFloor(3, "jam", 0.75 + math.random() * 0.1, 0.45)
		Sounds.onFloor(3, "keys", 0.7, 0.35) -- something rattles inside
	end
	if crowd > 0 then
		-- The locks snap, then the cloth.
		Sounds.onFloor(3, "press", 1.5 + math.random() * 0.2, 0.7)
		Sounds.onFloor(3, "rip", 0.85 + math.random() * 0.25, 1)
	end
	if trunkBurst then
		Sounds.onFloor(3, "crack", 0.8, 1)
		Sounds.onFloor(3, "bell", 0.75, 0.5)
		lampAge = 0
	end
end

swung.OnClientEvent:Connect(function(hits: { FloorThree.Hit })
	swingAt(player, hits)
	task.delay(rules.windUp, strike, hits)
end)

RunService.PreRender:Connect(function(dt)
	local root = if here() then rootNow() else nil
	drawWrenches()

	pulse = math.max(0, pulse - dt * 1.2)
	waveAge += dt
	fill.Visible, edge.Visible = root ~= nil, root ~= nil
	wave.Visible = root ~= nil and waveAge < 0.3
	if root then
		anchor.CFrame = CFrame.new(root.Position.X, FLOOR + 0.1, root.Position.Z)
		fill.Radius, edge.Radius = circleSize, circleSize
		fill.Transparency = 0.93 - 0.35 * pulse
		edge.InnerRadius = circleSize - 0.1 - 0.35 * pulse
		-- The shock of the blow runs out to the edge, so you see what it reaches.
		local k = math.min(waveAge / 0.3, 1)
		wave.Radius = math.max(circleSize * k, 0.7)
		wave.InnerRadius = math.max(wave.Radius - 0.6, 0)
		wave.Transparency = 0.35 + 0.65 * k
	end

	local now = os.clock()
	for _, bag in bags do
		if bag.bar then
			drain(bag.bar, 1 - bag.hurt, dt)
		end
		if bag.sliding then
			slide(bag, now)
		elseif bag.hit < CaseMotion.BLOW then
			bag.hit += dt
			react(bag)
		end
	end
	stepBursts(dt)
	CaseModel.flush()
	flyKeys(dt, root)
	Belongings.step(dt)
	swingLamp(dt)
	swayFlaps(dt)
end)
