-- The Night Guard's fight on the player's device, in plain gray shapes: him and his light, the pillars,
-- the punch clock, the giant clock and the hearts. The server decides everything; this only shows it.
-- It gets ready once floor four's elevator can be repaired, and shows only while the player is there.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
do
	local player = Players.LocalPlayer
	local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
	local floor = Balance.restart.floor
	local function near(): boolean
		local highest = (player:GetAttribute("Highest") :: number?) or 1
		return highest >= floor
			or (highest == floor - 1 and BadgeBook.kinds() >= Balance.restart.badges)
	end
	while not near() do
		task.wait(0.5) -- the last badge only counts once its name has stopped sliding
	end
end
local NightGuard = require(Storage.Shared:WaitForChild("NightGuard"))
local GuardMusic = require(script.Parent:WaitForChild("GuardMusic"))
local GuardFigure = require(script.Parent:WaitForChild("GuardFigure"))
local GuardShot = require(script.Parent:WaitForChild("GuardShot"))
local Shot = require(Storage.Shared:WaitForChild("Shot"))
local GuardEntrance = require(script.Parent:WaitForChild("GuardEntrance"))
local GuardEnding = require(script.Parent:WaitForChild("GuardEnding"))
local GuardGlow = require(script.Parent:WaitForChild("GuardGlow"))
local clockShot = GuardShot.new(require(script.Parent:WaitForChild("ClockShot")))
local GuardRoom = require(script.Parent:WaitForChild("GuardRoom"))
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
-- How strongly the dial shines when it is fully lit.
local FACE_LIT = 1
local function build(): (MeshPart, MeshPart, (number, number?) -> ())
	local template = Storage:WaitForChild("GiantClock")
	local function put(name: string): MeshPart
		local piece = template:WaitForChild(name):Clone() :: MeshPart
		piece:PivotTo(FACE)
		piece.Parent = folder
		return piece
	end
	-- A broad light here would wash out the hands and light the balconies behind the rim.
	local bezel = put("Rim")
	bezel.Material = Enum.Material.Neon
	put("Marks")
	local pin = put("Pin")
	local at = Instance.new("Attachment")
	at.Parent = pin
	at.WorldPosition = pin.Position + Vector3.new(-2, 4, 6)
	local highlight = Instance.new("PointLight")
	highlight.Color, highlight.Range = rgb(255, 222, 187), 15
	highlight.Parent = at
	local dial = put("Dial"):FindFirstChildOfClass("SurfaceAppearance") :: SurfaceAppearance
	-- `warmth` takes the green out of the dial's cream when it is dimmed.
	local function light(level: number, warmth: number?)
		bezel.Color = Color3.new():Lerp(rgb(87, 73, 51), math.min(level, 1))
		pin.Color = Color3.new():Lerp(rgb(228, 61, 32), math.min(level, 1))
		highlight.Brightness = 0.88 * level
		-- Both tint and emission dim the dial. Split the fade between them so it starts to
		-- show behind him as he pulls the clock loose, before the room comes back.
		local dialPower = math.sqrt(level)
		local tint = math.min(dialPower, 1)
		local warm = warmth or 0
		dial.Color = Color3.new(tint, tint * (1 - 0.07 * warm), tint * (1 - 0.1 * warm))
		dial.EmissiveStrength = FACE_LIT * dialPower
	end
	light(1)
	return put("HourHand"), put("MinuteHand"), light
end
local hourHand, minuteHand, lightClock = build()
-- The walls end at the clock's rim.
local lightRoom, openWall, office = GuardRoom.new(folder, CENTER, { height = 62, radius = 64 })
local shownProgress = 0
local function setClock(hour: number, minute: number)
	local function set(hand: MeshPart, degrees: number)
		hand:PivotTo(FACE * CFrame.Angles(0, 0, -math.rad(degrees)))
	end
	set(hourHand, hour)
	set(minuteHand, minute)
end
local function turnClock(progress: number)
	setClock((5.75 + 0.25 * progress) * 30, 270 + 90 * progress)
end

-- The light on the floor -----------------------------------------------------------------------------
-- A fan of flat rays, cut off where a pillar stands, so what is dark is safe. It grows faint toward
-- its own edges, on the lit side only.
local FAR, SOFT = 118, math.rad(1.4)
local WIDEST, THINNEST, STEPS = math.rad(2.5), 0.0015, 14
-- How bright the light still is at its very edge: enough to see where it starts to hurt.
local EDGE = 0.19
type Ray = { beam: Beam, from: Attachment, to: Attachment }
local rays: { Ray } = {}
local used = 0
-- `clear` is how see-through a ray is, and `past` the same from `split` studs on, behind a pillar.
local function castRay(
	guard: Vector3,
	angle: number,
	half: number,
	long: number,
	clear: number,
	split: number,
	past: number,
	color: Color3
)
	used += 1
	local ray = rays[used]
	if not ray then
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = workspace.Terrain, workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Name = "Light"
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera = false
		beam.LightEmission, beam.LightInfluence = 0.6, 0
		beam.Segments = 24
		beam.Parent = folder
		ray = { beam = beam, from = from, to = to }
		rays[used] = ray
	end
	local along = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local across = along:Cross(Vector3.yAxis)
	local near = math.min(1.5, long * 0.5)
	-- A ray lies flat: it runs along its attachments' X, and its width along their Y.
	local flat = CFrame.fromMatrix(guard, along, across, -Vector3.yAxis)
	ray.from.WorldCFrame, ray.to.WorldCFrame = flat + along * near, flat + along * long
	ray.beam.Width0, ray.beam.Width1 = 2 * near * math.tan(half), 2 * long * math.tan(half)
	ray.beam.Color = ColorSequence.new(color)
	-- It begins softly at his feet, and fades where it leaves the arena.
	local at = math.clamp(split / long, 0.2, 0.7)
	ray.beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(math.min(0.12, 6 / long), clear),
		NumberSequenceKeypoint.new(at, clear),
		NumberSequenceKeypoint.new(at + 0.06, past),
		NumberSequenceKeypoint.new(0.8, past),
		NumberSequenceKeypoint.new(1, if long >= FAR then 1 else past),
	})
	ray.beam.Enabled = true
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
		local blockers: { { x: number, z: number, away: number, turn: number, side: number } } = {}
		-- Every direction where something changes, counted from the middle of the light.
		local cuts = { -beam.half, beam.half }
		local function edge(at: number, into: number)
			for step = 0, STEPS do
				local cut = at + into * SOFT * step / STEPS
				if math.abs(cut) < beam.half then
					table.insert(cuts, cut)
				end
			end
		end
		edge(-beam.half, 1)
		edge(beam.half, -1)
		for _, pillar in phase.pillars do
			if pillar.broken and t >= pillar.broken then
				continue
			end
			local dx, dz = pillar.x - guard.x, pillar.z - guard.z
			local away = math.sqrt(dx * dx + dz * dz)
			local turn = math.atan2(dz, dx) - beam.aim
			turn = (turn + math.pi) % (2 * math.pi) - math.pi
			local side = math.asin(rules.pillarRadius / away)
			table.insert(blockers, { x = dx, z = dz, away = away, turn = turn, side = side })
			edge(turn - side, -1)
			edge(turn + side, 1)
		end
		table.sort(cuts)
		local from = ground(guard, 0.08)
		local start = -beam.half
		for index = 2, #cuts do
			local wide = cuts[index] - start
			-- What is too thin to see goes with the next piece, so it never shows as a line.
			if wide < THINNEST then
				continue
			end
			local pieces = math.ceil(wide / WIDEST)
			for piece = 1, pieces do
				local middle = start + wide * (piece - 0.5) / pieces
				local angle = beam.aim + middle
				local dx, dz = math.cos(angle), math.sin(angle)
				local long = FAR
				local bright = math.clamp((beam.half - math.abs(middle)) / SOFT, 0, 1)
				local beyond, split = bright, FAR
				for _, pillar in blockers do
					local past = math.abs(middle - pillar.turn) - pillar.side
					if past >= SOFT then
						continue
					elseif past >= 0 then
						beyond = math.min(beyond, past / SOFT)
						split = math.min(split, pillar.away)
					else
						local along = pillar.x * dx + pillar.z * dz
						local inside = rules.pillarRadius ^ 2 - (pillar.away ^ 2 - along ^ 2)
						long = math.min(long, along - math.sqrt(math.max(inside, 0)))
					end
				end
				local shine = (1 - clear) * (EDGE + (1 - EDGE) * bright)
				local later = (1 - clear) * (EDGE + (1 - EDGE) * beyond)
				castRay(from, angle, wide / pieces / 2, long, 1 - shine, split, 1 - later, color)
			end
			start = cuts[index]
		end
	end
	for index = used + 1, #rays do
		rays[index].beam.Enabled = false
	end
end

-- Him ------------------------------------------------------------------------------------------------
local figure = GuardFigure.new(folder)
Sounds.fight(figure.lamp)
-- It shines from just in front of him, not from his hand, so a pillar's shadow falls exactly where
-- the rules say it is safe.
local spotAt = Instance.new("Attachment")
spotAt.Parent = workspace.Terrain
local spot = Instance.new("SpotLight")
spot.Face = Enum.NormalId.Front
spot.Range = 60
spot.Color = LIGHT
spot.Shadows = true
spot.Brightness = 0
spot.Parent = spotAt
-- A little cold light of his own, so he never disappears into the dark.
local rimSpot = Instance.new("Attachment")
rimSpot.Parent = workspace.Terrain
local rim = Instance.new("PointLight")
rim.Color, rim.Range, rim.Brightness = rgb(170, 200, 240), 26, 1.6
rim.Parent = rimSpot
-- The shaft of light in the air: several inside each other, so its edges are soft. It ends before it
-- can hang over a pillar's shadow.
local SHAFT = 30
local shaftFrom, shaftTo = Instance.new("Attachment"), Instance.new("Attachment")
shaftFrom.Parent = figure.lamp
shaftTo.Parent = workspace.Terrain
local SHAFTS = 10
local shafts: { Beam } = {}
for index = 1, SHAFTS do
	local shaft = Instance.new("Beam")
	shaft.Attachment0, shaft.Attachment1 = shaftFrom, shaftTo
	shaft.FaceCamera = true
	shaft.LightEmission, shaft.LightInfluence = 1, 0
	shaft.Width0 = 0.6 * index / SHAFTS
	shaft.Parent = folder
	shafts[index] = shaft
end

-- The pillars ----------------------------------------------------------------------------------------
-- Each is a stack of rings that comes up one ring at a time, inside a circle of marks like a dial's.
local RING = rules.pillarHeight / rules.pillarRings
local MARKS = 12
type Stack = { rings: { MeshPart }, marks: { Part }, dust: ParticleEmitter, foot: Attachment }
local stacks: { Stack } = {}
local pillarPieces = Storage:WaitForChild("GuardPillar")
-- From the top down. Each ring's pivot is the middle of its underside.
local ORDER = { "Top", "Wide", "Narrow", "Wide", "Foot" }
for index = 1, 5 do
	local stack = { rings = {}, marks = {} } :: Stack
	for step = 1, rules.pillarRings do
		local ring = pillarPieces:WaitForChild(ORDER[step]):Clone() :: MeshPart
		ring.Parent = folder
		stack.rings[step] = ring
	end
	for step = 1, MARKS do
		local mark = block("Mark", Vector3.new(0.35, 0.12, 1.1), AMBER)
		mark.Material = Enum.Material.Neon
		mark.CastShadow = false
		stack.marks[step] = mark
	end
	stack.foot = Instance.new("Attachment")
	stack.foot.Parent = workspace.Terrain
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(rgb(150, 150, 142))
	dust.Size = NumberSequence.new(1.2, 3.4)
	dust.Transparency = NumberSequence.new(0.55, 1)
	dust.Lifetime = NumberRange.new(0.5, 0.9)
	dust.Speed = NumberRange.new(6, 12)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Drag = 4
	dust.Rate = 0
	dust.Parent = stack.foot
	stack.dust = dust
	stacks[index] = stack
end
local function fling(at: NightGuard.Spot, piece: BasePart, height: number)
	piece.CFrame = CFrame.new(ground(at, 1 + math.random() * height))
		* CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		* CFrame.new(math.random() * 2.5, 0, 0)
	-- They land on the floor and lie there, but nobody can trip over them.
	piece.CollisionGroup = "GuardDebris"
	piece.CanCollide = true
	piece.Anchored = false
	piece.Parent = folder
	piece.AssemblyLinearVelocity =
		Vector3.new((math.random() - 0.5) * 26, math.random() * 16, (math.random() - 0.5) * 26)
	piece.AssemblyAngularVelocity = Vector3.new(
		math.random() - 0.5,
		math.random() - 0.5,
		math.random() - 0.5
	) * 16
	local debris = rules.debris
	TweenService:Create(
		piece,
		TweenInfo.new(
			debris.fade,
			Enum.EasingStyle.Linear,
			Enum.EasingDirection.Out,
			0,
			false,
			debris.lie
		),
		{ Transparency = 1 }
	):Play()
	task.delay(debris.lie + debris.fade, function()
		piece:Destroy()
	end)
end
-- Bits of the stone floor.
local function shatter(at: NightGuard.Spot, count: number, largest: number)
	for _ = 1, count do
		local size = largest * (0.3 + math.random() * 0.7)
		local chunk = block("Chunk", Vector3.new(size, size * 0.8, size), rgb(128, 134, 132))
		chunk.Material = Enum.Material.Concrete
		fling(at, chunk, 12)
	end
end
-- A pillar comes apart into planks, splinters and pieces of its hoops.
local DEBRIS: { [string]: number } = { Plank = 12, Shard = 14, Hoop = 5 }
local function splinter(at: NightGuard.Spot)
	for name, count in DEBRIS do
		for _ = 1, count do
			fling(at, pillarPieces:WaitForChild(name):Clone() :: MeshPart, 14)
		end
	end
end

-- The punch clock ------------------------------------------------------------------------------------
local machine = Instance.new("Model")
machine.Name = "PunchClock"
-- Each piece of the model turns around its own pivot: the door at its hinge, the lid at its underside,
-- the hands at the clock's middle, everything else at the foot.
local function clockPiece(name: string, parent: Instance?): MeshPart
	local piece = Storage:WaitForChild("RepairClock"):WaitForChild(name):Clone() :: MeshPart
	piece.Parent = parent or folder
	return piece
end
local case = clockPiece("Case", machine)
local dial = clockPiece("Dial", machine)
clockPiece("Marks", machine)
machine.WorldPivot = CFrame.identity
-- What the repair sets right. These move on the case, so they are placed after it every frame.
local door, lid, spring = clockPiece("Door"), clockPiece("Lid"), clockPiece("Spring")
local COIL = spring.Size
-- One pair of hands on the front and one on the back.
local shortHands = { clockPiece("HourHand"), clockPiece("HourHand") }
local longHands = { clockPiece("MinuteHand"), clockPiece("MinuteHand") }
-- Twelve things to set right: four for the leaning case, four for the lid, four for the door.
local FIXES = 12
-- The repair as far as the last hit, how many things that set right, and when the hit landed.
local mended, fixes, hitAt = 0, 0, 0
local spark = 0 -- how much brighter the last blow makes its light
-- 1 for a hit that sets something right, less for the others.
local force = 0
local lean, open, popped, hour = 1, 1, 1, 3.75
-- `shut` closes the lid for the scene, where his hand comes down on it.
local function placePieces(dt: number, shut: boolean)
	local age = os.clock() - hitAt
	local wobble = math.sin(age * 34) * math.exp(-age * 8) * (0.7 + 0.6 * force)
	-- It hops with the blow and lands again.
	local hop = 0.3 * force * math.max(0, math.sin(age * 22)) * math.exp(-age * 9)
	local quick = math.min(1, dt * 18)
	lean += (1 - math.clamp(fixes, 0, 4) / 4 - lean) * quick
	open += (1 - math.clamp(fixes - 8, 0, 4) / 4 - open) * quick
	popped += ((if shut then 0 else 1 - math.clamp(fixes - 4, 0, 4) / 4) - popped) * quick
	-- It stopped at a quarter to four, and catches up to six.
	hour += (3.75 + 2.25 * mended - hour) * quick
	local pivot = machine:GetPivot()
		* CFrame.new(0, hop, 0)
		* CFrame.Angles(0, 0, math.rad(13 * lean + wobble * (3.5 + 2.5 * lean)))
	machine:PivotTo(pivot)
	door:PivotTo(
		pivot
			* CFrame.new(-0.95, 1.75, 0.82)
			* CFrame.Angles(0, -math.rad(120 * open + wobble * 16 * math.min(open * 3, 1)), 0)
	)
	local height = 0.95 * popped + math.abs(wobble) * 0.25 * popped
	spring.Size = Vector3.new(COIL.X, height + 0.1, COIL.Z)
	spring.CFrame = pivot * CFrame.new(0, 4.35 + height / 2, 0)
	lid:PivotTo(
		pivot
			* CFrame.new(0, 4.4 + height, 0)
			* CFrame.Angles(0, 0, -math.rad(24 * popped + wobble * 8 * popped))
	)
	for side = 1, 2 do
		local face = pivot * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, side * math.pi, 0)
		shortHands[side]:PivotTo(face * CFrame.Angles(0, 0, -hour / 12 * 2 * math.pi))
		longHands[side]:PivotTo(face * CFrame.Angles(0, 0, -(hour % 1) * 2 * math.pi))
	end
	-- The dial comes on again bit by bit, brighter for a moment with every hit.
	local lit = 0.25 + 0.3 * mended + (0.2 + 0.25 * force) * math.exp(-age * 6)
	dial.Color = rgb(70, 48, 26):Lerp(CREAM, lit)
	spark = force * math.exp(-age * 9)
end
-- One light straight above it makes a round pool on the floor, centered on it. A small one in front of
-- each dial lights the case, and doesn't reach the floor.
local GLOW = rgb(255, 197, 116)
local function glowing(): (Attachment, PointLight)
	local at = Instance.new("Attachment")
	at.Name = "Glow"
	at.Parent = workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Parent = at
	return at, light
end
local poolAt, pool = glowing()
pool.Range = 9
local dials: { { at: Attachment, light: PointLight, side: number } } = {}
for side = -1, 1, 2 do
	local at, light = glowing()
	table.insert(dials, { at = at, light = light, side = side })
end
local sparks = Instance.new("ParticleEmitter")
sparks.Color = ColorSequence.new(rgb(255, 214, 130))
sparks.LightEmission = 1
sparks.Size = NumberSequence.new(0.25, 0)
sparks.Lifetime = NumberRange.new(0.3, 0.6)
sparks.Speed = NumberRange.new(5, 11)
sparks.SpreadAngle = Vector2.new(70, 70)
sparks.Rate = 0
sparks.Parent = case
-- Where the wrench lands.
local contact = Instance.new("Attachment")
contact.Parent = case
local blow = sparks:Clone()
blow.Speed = NumberRange.new(9, 20)
blow.Acceleration = Vector3.new(0, -45, 0)
blow.Parent = contact
machine.Parent = folder
-- A soft column of light above it, so it can be found from anywhere.
-- Faint layers, each wider than the last, give it soft edges. It fades out at both ends.
local COLUMN = { layers = 14, wide = 2.4, strength = 0.048, from = 3, to = 64 }
local columnFrom, columnTo = Instance.new("Attachment"), Instance.new("Attachment")
columnFrom.Parent, columnTo.Parent = workspace.Terrain, workspace.Terrain
local column: { Beam } = {}
for index = 1, COLUMN.layers do
	local layer = Instance.new("Beam")
	layer.Name = "Column"
	layer.Attachment0, layer.Attachment1 = columnFrom, columnTo
	layer.FaceCamera = true
	layer.Color = ColorSequence.new(AMBER)
	layer.LightEmission, layer.LightInfluence = 1, 0
	layer.Width0 = COLUMN.wide * index / COLUMN.layers
	layer.Width1 = layer.Width0
	layer.Segments = 20
	layer.Enabled = false
	layer.Parent = folder
	column[index] = layer
end
local shine = 0 -- how far the light has come up
local function lightColumn(ready: boolean, dt: number)
	local goal = math.clamp(shine + (if ready then dt / 0.6 else -dt / 0.3), 0, 1)
	if goal == shine then
		return
	end
	shine = goal
	local full = 1 - COLUMN.strength * shine
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, full),
		NumberSequenceKeypoint.new(0.5, full),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, layer in column do
		layer.Transparency = fade
		layer.Enabled = shine > 0
	end
end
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
local blinding = cover(rgb(255, 246, 224))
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
-- Leaves out the entrance or the ending: a click, a tap, or B on a controller.
local skipRequest = Storage:WaitForChild("GuardSkip") :: RemoteEvent
local skipButton = Instance.new("TextButton")
skipButton.Name = "Skip"
skipButton.AnchorPoint = Vector2.new(1, 1)
skipButton.Position = UDim2.new(1, -20, 1, -20)
skipButton.Size = UDim2.fromOffset(84, 44)
skipButton.BackgroundTransparency = 1
skipButton.Font = Enum.Font.GothamBold
skipButton.Text = "Skip"
skipButton.TextSize = 18
skipButton.TextColor3 = CREAM
skipButton.TextTransparency = 0.35
skipButton.ZIndex = 4
skipButton.Visible = false
skipButton.Parent = gui
local skipping = Instance.new("InputContext")
skipping.Name = "NightGuardScene"
skipping.Enabled = false
do
	local action = Instance.new("InputAction")
	action.Name = "Skip"
	action.Type = Enum.InputActionType.Bool
	action.Parent = skipping
	local press, controller = Instance.new("InputBinding"), Instance.new("InputBinding")
	press.UIButton = skipButton
	controller.KeyCode = Enum.KeyCode.ButtonB
	press.Parent, controller.Parent = action, action
	action.Pressed:Connect(function()
		skipRequest:FireServer()
	end)
	skipping.Parent = gui
end

-- During the fight itself the same corner leaves it, back up to floor four.
local leaveButton = skipButton:Clone()
leaveButton.Name, leaveButton.Text = "Leave", "Leave"
leaveButton.Parent = gui
leaveButton.Activated:Connect(function()
	(Storage:WaitForChild("LeaveFight") :: BindableEvent):Fire()
end)
-- It comes a moment after a scene, so a second press on Skip doesn't leave.
local LEAVE_AFTER = 2
local leaveFrom = 0

-- What somebody says in a scene, as in the opening.
local spoken = Instance.new("TextLabel")
spoken.AnchorPoint = Vector2.new(0.5, 1)
spoken.Position, spoken.Size = UDim2.fromScale(0.5, 0.92), UDim2.fromScale(0.86, 0.1)
spoken.BackgroundTransparency = 1
spoken.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
spoken.TextScaled = true
spoken.TextColor3, spoken.TextStrokeTransparency = rgb(244, 234, 212), 0
spoken.Text = ""
spoken.ZIndex = 3
spoken.Parent = gui
local spokenSize = Instance.new("UITextSizeConstraint")
spokenSize.MaxTextSize = 56
spokenSize.Parent = spoken

-- What the server says -------------------------------------------------------------------------------
local phase: NightGuard.Phase? = nil
local startedAt = 0
local hurt = 0
local HINTS = {
	calm = "Fix the punch clock",
	sweep = "Hide behind a pillar",
	circle = "Stay in the pillar's shadow",
	lost = "He found you",
}
local KEPT = {
	NightGuard = true,
	TouchGui = true,
	LoadingCurtain = true,
	TravelDoors = true,
	RideCurtain = true,
	-- Its button turns the fight's music off too.
	Music = true,
}
local put: { ScreenGui } = {}
local function enter()
	gui.Enabled = true
	-- The other floors' buttons and boards stay out of the way.
	task.spawn(function()
		while gui.Enabled and player:GetAttribute("Floor") == Balance.restart.floor do
			player:SetAttribute("InScene", true)
			for _, other in (player.PlayerGui :: Instance):GetChildren() do
				if other:IsA("ScreenGui") and other.Enabled and not KEPT[other.Name] then
					other.Enabled = false
					table.insert(put, other)
				end
			end
			task.wait(0.5)
		end
	end)
end
local began = Storage:WaitForChild("GuardPhase") :: RemoteEvent
began.OnClientEvent:Connect(function(newPhase: NightGuard.Phase, started: number)
	local old = phase
	local fresh = not old or math.abs(started - startedAt) > 0.25 or old.kind ~= newPhase.kind
	phase, startedAt = newPhase, started
	if fresh then
		if old and old.kind == "turn" and newPhase.kind == "enter" then
			Sounds.stop("blackout")
		end
		hint.Text = HINTS[newPhase.kind] or ""
		local scene = NightGuard.canSkip(newPhase.kind, tonumber(player:GetAttribute("Run")) or 0)
		skipButton.Visible, skipping.Enabled = scene, scene
		if newPhase.kind == "lost" then
			GuardMusic.fade(rules.music.lost)
		elseif newPhase.kind == "sweep" or newPhase.kind == "circle" then
			Sounds.play("marks")
		end
	end
	for index, pillar in newPhase.pillars do
		if pillar.broken then
			if old and old.pillars[index] and not old.pillars[index].broken then
				splinter(pillar)
				Sounds.play("split")
				GuardMusic.duck(3.1, 1.1)
			end
		end
	end
end)
local caught = Storage:WaitForChild("GuardCaught") :: RemoteEvent
caught.OnClientEvent:Connect(function()
	hurt = 1
	Sounds.play("caught")
	GuardMusic.duck(4.3, 0.8)
end)

-- The player's wrench --------------------------------------------------------------------------------
local wrench = RepairWrench.build()
local actor: Model? = nil
local bend: ((string, number, number, number, number?) -> ())? = nil
local SWING = 0.75
local swing, struck, effort = 0, false, 0
-- The wrench stops for a moment where it lands.
local STOP = 0.06
local jolt = 0 -- shakes the camera, and settles by itself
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
	local stopped = struck and os.clock() - hitAt < STOP
	swing = if stopped then swing elseif working or swing > 0 then swing + dt else 0
	if swing >= SWING then
		swing, struck = 0, false
	end
	local up, down = smooth(0, 0.3, swing), smooth(0.32, 0.46, swing) ^ 2
	local rest = smooth(0.52, SWING, swing)
	if working and swing > 0.45 and not struck then
		struck = true
		Sounds.play("wrench", 0.96 + math.random() * 0.08)
		-- The hit sets the punch clock right as far as the repair has come.
		hitAt = os.clock()
		mended = tonumber(player:GetAttribute("GuardProgress")) or 0
		local now = math.floor(mended * FIXES + 1e-3)
		force = if now > fixes then 1 else 0.4
		if now > fixes then
			Sounds.play("snap")
			GuardMusic.duck(1.4, 0.4)
		end
		local clock = machine:GetPivot().Position
		local side = (character:GetPivot().Position - clock) * Vector3.new(1, 0, 1)
		if side.Magnitude > 0.1 then
			contact.WorldPosition = clock + side.Unit * 1.1 + Vector3.new(0, 2.9, 0)
		end
		blow:Emit(if now > fixes then 34 else 14)
		jolt = math.max(jolt, if now > fixes then 0.6 else 0.25)
		fixes = now
	end
	local pose = bend
	if pose and phase and phase.kind == "back" then
		pose("Neck", 14, 0, 0) -- up at the clock
	elseif pose then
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
local aiming, wasOn, warned = 0, false, false
-- When he may breathe and brush past again.
local breathes, brushes = 0, 0
-- The pillar the punch clock came up behind, 0 in the open, or nil while it is gone.
local standing: number? = nil

local ringsUp = 0
local function drawPillars(now: NightGuard.Phase, t: number)
	local most = 0
	for index, stack in stacks do
		local pillar = now.pillars[index]
		local up = if pillar then NightGuard.pillarUp(rules, now, pillar, t) else 0
		if pillar and not pillar.broken then
			most = math.max(most, math.ceil(up * rules.pillarRings - 0.01))
			stack.foot.WorldPosition = ground(pillar, 0.3)
		end
		for step, drum in stack.rings do
			local bottom = up * rules.pillarHeight - step * RING
			drum.CanCollide = up > 0.35
			drum:PivotTo(
				if pillar and bottom > -RING then CFrame.new(ground(pillar, bottom)) else BELOW
			)
		end
		-- The marks light up one after another, and go out as the pillar sinks.
		local shown = pillar ~= nil and not pillar.broken and t < now.seconds - 0.15
		for step, mark in stack.marks do
			if shown and pillar and t > step / MARKS * rules.markSeconds * 0.9 then
				mark.CFrame = CFrame.new(ground(pillar, 0.05))
					* CFrame.Angles(0, -step * 2 * math.pi / MARKS, 0)
					* CFrame.new(0, 0, -rules.pillarRadius - 1)
			else
				mark.CFrame = BELOW
			end
		end
	end
	if most > ringsUp then
		-- Every ring lands with a tick, tock.
		Sounds.play("ring")
		jolt = math.max(jolt, 0.22)
		for index in now.pillars do
			stacks[index].dust:Emit(9)
		end
	end
	ringsUp = most
end

-- He takes the punch clock ---------------------------------------------------------------------------
local camera = workspace.CurrentCamera :: Camera
-- 1 while the lights work, 0 in the dark.
local power, shownPower = 1, 1
-- The giant clock can be lit before the rest, and the doors light up storey by storey.
local clockPower: number?, storeys: number? = nil, nil
-- In the ending the lamps on the walls are dimmer, and the dark slowly turns warm.
type Mood = { walls: number, warmth: number }
local EVEN: Mood = { walls = 1, warmth = 0 }
local mood, shownMood = EVEN, EVEN
local shownClock, shownStoreys = 1, math.huge
local held: Humanoid? = nil
local hidden = false
local walk, leap, jumpHeight, view = 16, 50, 7.2, 70
-- What has already sounded in this scene, and when the scene began.
local cues: { [string]: boolean } = {}
local cuesFor = 0
local function cue(name: string, due: boolean): boolean
	if not due or cues[name] then
		return false
	end
	cues[name] = true
	return true
end
local lamps: { [PointLight]: number } = {}
-- Most of the floor light is even. Strong pools from the four lamps swallow the safe
-- shadow on low graphics settings, especially when he circles.
local AMBIENT, SAFE = rgb(101, 111, 132), rgb(140, 110, 82)
local ambient, outdoor = Lighting.Ambient, Lighting.OutdoorAmbient
local reflections = Lighting.EnvironmentSpecularScale
local inArena = false

local function setPower(value: number)
	local face, reached = clockPower or value, storeys or math.huge
	-- Keep the hotel's light outside the arena. Floor two also updates Ambient during travel.
	if (camera.CFrame.Position - CENTER).Magnitude < 190 then
		if not inArena then
			inArena = true
			ambient, outdoor = Lighting.Ambient, Lighting.OutdoorAmbient
			reflections = Lighting.EnvironmentSpecularScale
		end
		local fill = Color3.new():Lerp(AMBIENT:Lerp(SAFE, mood.warmth), value)
		Lighting.Ambient, Lighting.OutdoorAmbient = fill, fill
		-- A reflection of the sky would trace the balconies in blue even in a blackout.
		Lighting.EnvironmentSpecularScale = reflections * value
	elseif inArena then
		inArena = false
		Lighting.Ambient, Lighting.OutdoorAmbient = ambient, outdoor
		Lighting.EnvironmentSpecularScale = reflections
	end
	if
		value == shownPower
		and face == shownClock
		and reached == shownStoreys
		and mood.walls == shownMood.walls
		and mood.warmth == shownMood.warmth
	then
		return
	end
	shownPower, shownClock, shownStoreys, shownMood = value, face, reached, mood
	for _, lamp in workspace.Terrain:GetChildren() do
		local light = if lamp.Name == "GuardLamp"
			then lamp:FindFirstChildOfClass("PointLight")
			else nil
		if light then
			lamps[light] = lamps[light] or light.Brightness
			light.Brightness = lamps[light] * value
		end
	end
	lightClock(face, mood.warmth)
	lightRoom(if storeys then mood.walls else value, storeys)
end
-- Gives the camera back to the player exactly where a scene left it.
local settling, away, released = 0, 0, false
local function release(from: CFrame, focus: Vector3)
	away = (from.Position - focus).Magnitude
	player.CameraMaxZoomDistance, player.CameraMinZoomDistance = away, away
	camera.CFrame = from
	settling, released = os.clock() + 0.3, true
	task.delay(0.3, function()
		player.CameraMaxZoomDistance, player.CameraMinZoomDistance = Balance.farthestZoom, 0.5
	end)
end
-- The scene takes the camera and holds the player still. Nothing can hurt them during it.
-- Afterwards the player looks `toward` a place, or on from where the scene ended.
local function hold(on: boolean, toward: Vector3?, from: CFrame?)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if on and humanoid and held ~= humanoid then
		if not held then
			view = camera.FieldOfView
		end
		held = humanoid
		walk, leap, jumpHeight = humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight
		humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
		camera.CameraType = Enum.CameraType.Scriptable
	elseif not on and held then
		held.WalkSpeed, held.JumpPower, held.JumpHeight = walk, leap, jumpHeight
		held = nil
		camera.FieldOfView = view
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then
			camera.CameraSubject = humanoid
		end
		local root = humanoid and humanoid.RootPart
		if root and from then
			release(from, root.Position + Vector3.new(0, 1.5, 0))
		elseif root and toward then
			-- Give the view back facing him, wherever he went.
			local flat = (toward - root.Position) * Vector3.new(1, 0, 1)
			camera.CFrame =
				CFrame.lookAt(root.Position - flat.Unit * 16 + Vector3.new(0, 9, 0), root.Position)
		end
	end
	local plain = not on and not skipButton.Visible
	timeText.Visible, heartText.Visible, hint.Visible = plain, plain, plain
	if not plain then
		leaveFrom = os.clock() + LEAVE_AFTER
	end
	leaveButton.Visible = os.clock() >= leaveFrom
end

-- His entrance ---------------------------------------------------------------------------------------
-- Animated in Blender. The elevator, the player's double and the light are GuardEntrance's.
local entrance = GuardEntrance.new(folder, CENTER)
-- In the fight a light from behind picks the player out of the dark. It is level and narrow, so it
-- passes over the floor and the safe shadow stays dark.
local backlight = Instance.new("SpotLight")
backlight.Face, backlight.Angle, backlight.Range = Enum.NormalId.Front, 70, 8
backlight.Color, backlight.Brightness, backlight.Shadows = rgb(190, 205, 235), 0, false
local backlightAt = Instance.new("Attachment")
backlightAt.Parent = workspace.Terrain
backlight.Parent = backlightAt
local enteredFor = 0 -- how far the scene has come
local function playEntrance(t: number, character: Model?): GuardEntrance.Moment
	if character and cue("double", true) then
		entrance.start(character)
		GuardMusic.fade(0.3)
	end
	hold(true)
	local moment = entrance.show(t)
	power, clockPower, storeys = moment.power, moment.clock, moment.storeys
	if held then
		camera.CFrame = moment.camera
		camera.FieldOfView = moment.view
	end
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and cue("place", not moment.double) then
		-- Exactly where the double stopped, in case they had moved.
		root.CFrame = CFrame.new(CENTER.X, root.Position.Y, CENTER.Z + moment.frame.numbers.away)
	end
	if cue("recording", not player:GetAttribute("Loading")) then
		-- One recording for the whole scene, in step with it, also for someone who joins late.
		Sounds.join("entrance", t)
	end
	enteredFor = t
	local marks = entrance.marks
	if cue("thud", t >= marks.thud) and t < marks.thud + 0.5 then
		jolt = 0.6
	end
	if cue("lit", t >= marks.lit) and t < marks.lit + 0.5 then
		jolt = 0.25
	end
	return moment
end

-- His ending -----------------------------------------------------------------------------------------
-- Animated in Blender. The player's double, the restocker, the office and the light are GuardEnding's.
local ending = GuardEnding.new(folder, CENTER, office, openWall)
local LINE = "I won't forget this."
local spreadGlow = GuardGlow.new(gui, FACE.Position, 62)
local function playEnding(t: number, character: Model?): GuardEnding.Moment
	if cue("hush", true) then
		-- The recording goes on with the last lap's music by itself.
		GuardMusic.fade(rules.music.last)
		Sounds.hush()
	end
	if character and cue("double", true) then
		ending.start(character)
	end
	hold(true)
	local moment = ending.show(t, figure.where)
	power, clockPower, storeys, mood = moment.power, moment.clock, 6, moment
	if held then
		camera.CFrame = moment.camera
		camera.FieldOfView = moment.view
	end
	spreadGlow(moment.haze)
	blinding.BackgroundTransparency = 1 - moment.white
	local since = t - ending.marks.line
	spoken.Text = if since > 0 and t < ending.marks.nod - 1 then LINE else ""
	spoken.MaxVisibleGraphemes = math.floor(since / 0.05)

	if cue("recording", not player:GetAttribute("Loading")) then
		-- One recording for the whole scene, in step with it, also for someone who joins late.
		Sounds.join("ending", t)
	end
	local marks = ending.marks
	if cue("strike", t >= marks.strike) and t < marks.strike + 0.5 then
		jolt = 0.5
	end
	if cue("stamp", t >= marks.stamp) and t < marks.stamp + 0.5 then
		jolt = 0.15
	end
	return moment
end

-- The night runs backwards ----------------------------------------------------------------------------
-- After the ending: the player from behind, small under the giant clock, whose hands turn back from six
-- to ten, faster and faster, until its light covers everything. NewRun goes on from the white.
local YOU = CFrame.new(CENTER + Vector3.new(0, 0, -9))
local BEHIND = CFrame.lookAt(CENTER + Vector3.new(0, 3.4, 30), CENTER + Vector3.new(0, 44, -170))
local TICK_GAP = 0.05
local ticked, tickedAt = 0, 0
local function playBack(t: number, root: BasePart?)
	local back = rules.back
	hold(true)
	local minutes, glow = NightGuard.minutesBack(back, t)
	if cue("back", true) then
		GuardMusic.fade(0.3)
		Sounds.hush()
		ticked = 0
	end
	if root and cue("place", true) then
		root.CFrame = YOU + Vector3.yAxis * (root.Position.Y - CENTER.Y)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	power, clockPower, storeys = 0.35, 1 + 0.6 * glow, 6
	if held then
		camera.CFrame = BEHIND
		local size = camera.ViewportSize
		camera.FieldOfView = Shot.wide(46, size.X, size.Y)
	end
	spreadGlow(0.95 * glow)
	blinding.BackgroundTransparency = 1 - smooth(back.white - 0.7, back.white - 0.05, t)
	setClock(180 - minutes / 2, -minutes * 6)
	if t < back.white and minutes >= ticked + 0.5 and os.clock() - tickedAt >= TICK_GAP then
		-- One heavy tick for each jerk; then they run together and grow higher.
		ticked, tickedAt = math.max(ticked + 1, math.floor(minutes)), os.clock()
		local rush = math.clamp((t - back.run) / (back.white - back.run), 0, 1)
		Sounds.play("clockTick", 0.72 + 0.75 * rush, 1 - 0.35 * rush)
		jolt = math.max(jolt, if t < back.run then 0.5 else 0.12)
	elseif cue("hush", t >= back.white) then
		Sounds.stop("clockTick")
	end
end

-- The Blender scene has him facing -Z; here he faces the other way, toward the player.
local ABOUT = CFrame.Angles(0, math.pi, 0)

type Take = {
	aiming: number,
	-- The punch clock once it is his, and whether he is there at all.
	clock: CFrame?,
	seen: number,
	-- What the animation shows, until his flashlight blinds you.
	frame: GuardShot.Frame?,
}
local function playTake(now: NightGuard.Phase, t: number): Take
	local part, k = NightGuard.turnAt(rules, t)
	local base = ground(now.spot)
	local take: Take = { aiming = 0, clock = nil, seen = 1, frame = nil }
	blinding.BackgroundTransparency = 1
	if cue("scene", true) then
		-- One recording for the whole scene, in step with it.
		GuardMusic.fade(rules.music.lights)
		Sounds.hush()
		Sounds.join("blackout", t)
	end

	-- After the dark the lights come back slowly, the giant clock a little ahead of the room.
	local turn = rules.turn
	local back = t - turn.dark - turn.reach
	power = smooth(0.4, turn.rip + turn.loom + turn.blind, back)
	clockPower = smooth(0, turn.rip + turn.loom, back)

	if part == "dark" then
		-- The lights stutter and die. Then only the punch clock is left.
		power = if k < 0.06 then 0.25 elseif k < 0.12 then 0.9 elseif k < 0.18 then 0.15 else 0
		clockPower = power
		hold(k > 0.3)
	elseif part == "reach" then
		-- A long hand comes down out of the dark, stops, and closes over it.
		hold(true)
		if cue("clamp", k > 0.84) then
			jolt = 0.45
		end
	elseif part == "rip" then
		-- The giant clock begins to glow behind him as he tears it loose.
		hold(true)
		if cue("loose", k > 0.46) then
			jolt = 2
			sparks:Emit(60)
			shatter(now.spot, 16, 1.1)
		end
	elseif part == "loom" then
		-- He leans over you with it, head on one side, and lifts his flashlight.
		hold(true)
		take.aiming = 1
		blinding.BackgroundTransparency = 1 - smooth(0.88, 0.98, k)
		if cue("torch", k > 0.88) then
			jolt = 0.3
		end
	else
		hold(false, ground(NightGuard.guardAt(rules, now, t)))
		take.aiming = 1 - k
		take.seen = 0
		blinding.BackgroundTransparency = smooth(0.15, 1, k)
	end
	if part ~= "blind" then
		local frame = clockShot(t)
		local origin = CFrame.new(base) * ABOUT
		take.frame = frame
		if part == "rip" or part == "loom" then
			take.clock = origin * frame.places.clock * ABOUT
		end
		-- He is out there in the dark from the start, but nothing of him may show yet.
		take.seen = if part == "dark" then 0 else 1
		if held then
			camera.CFrame = origin * frame.places.camera
			camera.FieldOfView = frame.numbers.view
		end
	end
	return take
end

local function drawMachine(
	now: NightGuard.Phase,
	t: number,
	dt: number,
	guard: NightGuard.Spot,
	shining: boolean,
	take: Take?,
	placed: CFrame?
)
	local progress = tonumber(player:GetAttribute("GuardProgress")) or 0
	if progress < mended or now.done or now.kind == "won" or now.kind == "turn" then
		-- A new fight, or a step finished between two hits.
		mended, fixes = progress, math.floor(progress * FIXES + 1e-3)
	end
	local at = NightGuard.machineAt(rules, now, t)
	local stands = if at then at.pillar or 0 else nil
	if stands and stands ~= standing and now.kind ~= "turn" then
		Sounds.play("rise")
	end
	standing = stands
	local taken = placed or (take and take.clock)
	local ready = at ~= nil and at.up >= 1 and not now.done and now.kind ~= "turn"
	lightColumn(ready, dt)
	ring.Visible = ready
	if at then
		-- Its back to him, or its face to the camera in the scene.
		local face = if take
			then CFrame.new(ground(at))
			else CFrame.lookAt(ground(at), ground(guard))
		machine:PivotTo(face * CFrame.new(0, (at.up - 1) * 5, 0))
		columnFrom.WorldPosition = ground(at, COLUMN.from)
		columnTo.WorldPosition = ground(at, COLUMN.to)
		ring.CFrame = workspace.Terrain.CFrame:ToObjectSpace(
			CFrame.new(ground(at, 0.1)) * CFrame.Angles(math.pi / 2, 0, 0)
		)
	elseif taken then
		machine:PivotTo(taken)
	else
		machine:PivotTo(BELOW)
	end
	placePieces(dt, take ~= nil or placed ~= nil)
	-- They stand still while the punch clock shakes, so the pool does too. In his light the pool goes out,
	-- so the shadow the punch clock stands in is as dark as the rest.
	pool.Enabled = at ~= nil and not take and not shining
	if at then
		poolAt.WorldPosition = ground(at, (at.up - 1) * 5 + 5.2)
	end
	for _, glow in dials do
		local light = glow.light
		if take then
			-- Only the side of the camera, just outside the case, to rake across the dial, the open door
			-- and the gears. Amber while it stands there alone. It turns white just before his hand
			-- comes into view, because in amber light his navy sleeve looks green.
			local dark = rules.turn.dark
			light.Enabled = glow.side == 1 and (at ~= nil or taken ~= nil)
			glow.at.WorldPosition = case.CFrame * Vector3.new(-0.9, 1.2, -3.7)
			light.Color = GLOW:Lerp(rgb(255, 215, 215), smooth(dark, dark + 0.5, t))
			light.Range = 7
		elseif at then
			light.Enabled = true
			glow.at.WorldPosition = (CFrame.lookAt(ground(at), ground(guard)) * CFrame.new(
				0,
				(at.up - 1) * 5 + 3.9,
				glow.side * 2.4
			)).Position
			light.Color, light.Range = GLOW, 3.9
		elseif placed then
			light.Enabled = glow.side == 1
			glow.at.WorldPosition = case.CFrame * Vector3.new(-0.9, 1.2, -3.7)
			light.Color, light.Range = GLOW, 7
		else
			light.Enabled = false
		end
	end
end

-- The player went back up: everything of his goes quiet, and the hotel gets its screen and light back.
local function leave()
	phase = nil
	entrance.stop()
	ending.stop()
	for _, name in { "entrance", "ending", "blackout" } do
		Sounds.stop(name)
	end
	Sounds.hush()
	GuardMusic.fade(0.3)
	hold(false)
	skipButton.Visible, skipping.Enabled = false, false
	spoken.Text = ""
	spreadGlow(0)
	blinding.BackgroundTransparency = 1
	gui.Enabled = false
	for _, other in put do
		other.Enabled = true
	end
	table.clear(put)
	wrench.Parent = nil
	backlight.Brightness = 0
	hurt, jolt, effort, swing, standing = 0, 0, 0, 0, nil
	if inArena then
		inArena = false
		Lighting.Ambient, Lighting.OutdoorAmbient = ambient, outdoor
		Lighting.EnvironmentSpecularScale = reflections
	end
	local character = player.Character
	for _, piece in if character then character:GetDescendants() else {} do
		if piece:IsA("BasePart") or piece:IsA("Decal") then
			piece.LocalTransparencyModifier = 0
		end
	end
	hidden = false
end

RunService.PreRender:Connect(function(dt)
	if player:GetAttribute("Floor") ~= Balance.restart.floor then
		if gui.Enabled then
			leave()
		end
		GuardMusic.step(dt)
		return
	end
	local now = phase
	if not now then
		return
	end
	if not gui.Enabled then
		enter()
	end
	local t = workspace:GetServerTimeNow() - startedAt
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local target = if root then root.Position else CENTER
	local guard = NightGuard.guardAt(rules, now, t)
	local beam = NightGuard.beamAt(rules, now, t)

	drawPillars(now, t)
	local take: Take? = nil
	local moment: GuardEntrance.Moment? = nil
	local finale: GuardEnding.Moment? = nil
	clockPower, storeys, mood = nil, nil, EVEN
	if math.abs(startedAt - cuesFor) > 0.25 then
		cuesFor = startedAt
		table.clear(cues)
	end
	if now.kind ~= "won" and ending.stop() then
		spoken.Text = ""
		blinding.BackgroundTransparency = 1
		spreadGlow(0)
		Sounds.stop("ending")
	end
	local turning = now.kind == "back"
	if now.kind == "turn" then
		take = playTake(now, t)
	elseif now.kind == "enter" then
		moment = playEntrance(t, character)
	elseif now.kind == "won" then
		finale = playEnding(t, character)
	elseif turning then
		playBack(t, root)
	else
		-- After the entrance the view goes on from its last picture, also when it was skipped.
		local ended = entrance.stop()
		if ended and enteredFor < rules.enter.seconds - 0.5 then
			Sounds.stop("entrance") -- skipped; otherwise its last echo rings out
		end
		hold(false, ground(guard), if ended then entrance.ending else nil)
		power = 1
		blinding.BackgroundTransparency = 1
	end
	setPower(power)
	backlight.Brightness = if root and (turning or not held or (moment and moment.last))
		then 1.4 * power
		else 0
	if root then
		local back = camera.CFrame.RightVector:Cross(Vector3.yAxis)
		backlightAt.WorldCFrame =
			CFrame.lookAlong(root.Position + back * 4.6 - Vector3.yAxis * 1.3, -back)
	end
	if released then
		released = false -- its focus is still from before the scene
	elseif os.clock() < settling and not held then
		-- Roblox's camera glides to its new distance; keep it there from the start.
		local turn = camera.CFrame.Rotation
		camera.CFrame = turn + camera.Focus.Position - turn.LookVector * away
	end
	drawMachine(now, t, dt, guard, beam.on, take, finale and finale.punchClock)
	if jolt > 0.01 then
		local shake = jolt * 0.35
		camera.CFrame *= CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
	end
	jolt *= math.exp(-dt * 7)
	if character and (held or hidden) then
		-- The player's own character stays out of the picture.
		hidden = held ~= nil and (take ~= nil or finale ~= nil or (moment ~= nil and moment.double))
		for _, piece in character:GetDescendants() do
			if piece:IsA("BasePart") or piece:IsA("Decal") then
				piece.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	if held and not moment then
		target = camera.CFrame.Position -- he looks at you, wherever you watch from
	end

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
	if take and take.seen == 1 then
		yaw, aiming = math.pi, take.aiming
	end
	local entering = if moment and moment.frame.chest
		then CFrame.new(CENTER) * ABOUT * moment.frame.chest
		else nil
	if entering then
		-- The fight goes on from where the scene leaves him, his back to the player.
		local _, faced = entering:ToEulerAnglesYXZ()
		yaw, aiming = faced, 0
	end
	local body = CFrame.new(place) * CFrame.Angles(0, yaw, 0)
	local frame = take and take.frame
	if finale then
		figure.show(finale.chest or BELOW, finale.frame.turns, finale.free)
	elseif moment then
		figure.show(entering or BELOW, moment.frame.turns)
	elseif turning then
		figure.show(BELOW, {})
	elseif frame and frame.chest and take and take.seen == 1 then
		figure.show(CFrame.new(ground(now.spot)) * ABOUT * frame.chest, frame.turns)
	else
		figure.pose({
			at = body,
			drift = body:VectorToObjectSpace(drift),
			aiming = aiming,
			tilt = 0.16,
			watching = target + Vector3.new(0, 1.5, 0),
			clock = os.clock(),
		})
	end

	rim.Brightness = if finale or turning
		then 0
		else 1.6 * (if take then shownClock else shownPower)
	rimSpot.WorldPosition = (body * CFrame.new(3, 17, if moment then 9 else -9)).Position

	-- His light.
	local warning = beam.warning or 0
	hurt = math.max(hurt - dt * 1.1, 0)
	local color = LIGHT:Lerp(DANGER, hurt)
	local clear = if beam.on then 0.38 elseif warning > 0 then 0.97 - 0.12 * warning else 1
	drawLight(now, t, guard, beam, color, clear)
	local lit = if take and blinding.BackgroundTransparency < 0.9 then 1 else warning
	figure.lens.Color = if beam.on
		then LIGHT
		else Color3.new():Lerp(rgb(90, 74, 48):Lerp(LIGHT, lit), shownPower)
	spot.Angle = math.clamp(math.deg(beam.half) * 2, 10, 120)
	spot.Brightness = if beam.on then 4 else 0
	-- The punch clock dims in his light, so the shadow it stands in stays dark.
	local lampPower = if finale then finale.glow else 1
	pool.Brightness = lampPower + 3 * spark
	for _, glow in dials do
		glow.light.Brightness = (if take then 1.55 elseif beam.on then 0.9 else 1.4 * lampPower)
			+ 3 * spark
	end
	local strong = if beam.on then 0.05 else 0.008
	for index, shaft in shafts do
		shaft.Enabled = beam.on or warning > 0
		shaft.Color = ColorSequence.new(color)
		shaft.Transparency = NumberSequence.new(1 - strong, 1)
		shaft.Width1 = math.min(2 * math.tan(beam.half) * SHAFT, 18) * index / SHAFTS
	end
	local along = Vector3.new(math.cos(beam.aim), 0, math.sin(beam.aim))
	local lamp = figure.lamp.Position
	shaftTo.WorldPosition = Vector3.new(place.X, lamp.Y * 0.6 + place.Y * 0.4, place.Z)
		+ along * SHAFT
	local from = Vector3.new(place.X, lamp.Y, place.Z) + along * 3
	spotAt.WorldCFrame = CFrame.lookAlong(from, along - Vector3.yAxis * 0.14)
	if beam.on and not wasOn then
		Sounds.play("beam")
		GuardMusic.duck(2.6, 0.5)
	end
	wasOn = beam.on
	if beam.warning and not warned then
		Sounds.play("warning")
		GuardMusic.duck(2.4, 1.2)
	end
	warned = beam.warning ~= nil

	-- The music, and what he makes himself.
	local track = NightGuard.trackAt(rules, now, t)
	if track then
		GuardMusic.play(track)
	end
	GuardMusic.step(dt)
	local clock = os.clock()
	if now.kind == "calm" or now.kind == "circle" or now.kind == "sweep" then
		if drift.Magnitude > 6 and clock > brushes then
			brushes = clock + 3.4 + math.random()
			Sounds.play("glide")
		end
		if clock > breathes and not warned then
			breathes = clock + 8 + math.random() * 4
			Sounds.play("guardBreath")
		end
	end

	-- The clock and the screen.
	local progress = tonumber(player:GetAttribute("GuardProgress")) or 0
	shownProgress += (progress - shownProgress) * math.min(1, dt * 5)
	if finale then
		setClock(finale.hour, finale.minute)
	elseif not turning then
		turnClock(shownProgress)
	end
	local minutes = math.floor(45 + 15 * progress + 1e-6)
	timeText.Text = if minutes >= 60 then "6:00 AM" else `5:{minutes} AM`
	local hearts = tonumber(player:GetAttribute("GuardHearts")) or 0
	heartText.Text = string.rep("♥ ", hearts)
		.. `<font transparency="0.7">{string.rep("♥ ", rules.hearts - hearts)}</font>`
	flash.BackgroundTransparency = 1 - 0.55 * hurt
	local dark = 0
	if now.kind == "lost" then
		dark = smooth(rules.lostSeconds - 1.3, rules.lostSeconds - 0.3, t)
	elseif moment then
		dark = moment.black
	elseif finale then
		dark = finale.black
	end
	black.BackgroundTransparency = 1 - dark

	-- The wrench in the hand.
	local hand = character
		and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if hand and hand:IsA("BasePart") and not held then
		local palm = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.2, 0)
		wrench:PivotTo(palm * CFrame.Angles(0, RepairWrench.carryYaw(effort), 0))
		wrench.Parent = folder
	else
		wrench.Parent = nil
	end
end)
