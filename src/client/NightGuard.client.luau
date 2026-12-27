-- The Night Guard's fight on the player's device, in plain gray shapes: him and his light, the pillars,
-- the punch clock, the giant clock and the hearts. The server decides everything; this only shows it.
-- Runs only with the attribute TestBoss on Workspace.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
if workspace:GetAttribute("TestBoss") ~= true then
	return
end
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local NightGuard = require(Storage.Shared:WaitForChild("NightGuard"))
local GuardMusic = require(script.Parent:WaitForChild("GuardMusic"))
local GuardFigure = require(script.Parent:WaitForChild("GuardFigure"))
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
local function build(): (MeshPart, MeshPart, (number) -> ())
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
	local function light(level: number)
		bezel.Color = Color3.new():Lerp(rgb(87, 73, 51), level)
		pin.Color = Color3.new():Lerp(rgb(228, 61, 32), level)
		highlight.Brightness = 0.88 * level
		-- Both tint and emission dim the dial. Split the fade between them so it starts to
		-- show behind him as he pulls the clock loose, before the room comes back.
		local dialPower = math.sqrt(level)
		dial.Color = Color3.new(dialPower, dialPower, dialPower)
		dial.EmissiveStrength = FACE_LIT * dialPower
	end
	light(1)
	return put("HourHand"), put("MinuteHand"), light
end
local hourHand, minuteHand, lightClock = build()
-- The walls end at the clock's rim.
local lightRoom = GuardRoom.new(folder, CENTER, { height = 62, radius = 64 })
local shownProgress = 0
local function turnClock(progress: number)
	local function set(hand: MeshPart, degrees: number)
		hand:PivotTo(FACE * CFrame.Angles(0, 0, -math.rad(degrees)))
	end
	set(hourHand, (5.75 + 0.25 * progress) * 30)
	set(minuteHand, 270 + 90 * progress)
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
local function placePieces(dt: number)
	local age = os.clock() - hitAt
	local wobble = math.sin(age * 34) * math.exp(-age * 8) * (0.7 + 0.6 * force)
	-- It hops with the blow and lands again.
	local hop = 0.3 * force * math.max(0, math.sin(age * 22)) * math.exp(-age * 9)
	local quick = math.min(1, dt * 18)
	lean += (1 - math.clamp(fixes, 0, 4) / 4 - lean) * quick
	open += (1 - math.clamp(fixes - 8, 0, 4) / 4 - open) * quick
	popped += (1 - math.clamp(fixes - 4, 0, 4) / 4 - popped) * quick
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
-- Just outside the case, to rake across the dial, open door and gears as it tilts.
local glowAt = Instance.new("Attachment")
glowAt.Parent = case
local GLOW = rgb(255, 197, 116)
local glow = Instance.new("PointLight")
glow.Parent = glowAt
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
-- Leaves out the entrance: a click, a tap, or B on a controller.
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
skipping.Name = "NightGuardEntrance"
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

-- What the server says -------------------------------------------------------------------------------
local phase: NightGuard.Phase? = nil
local startedAt = 0
local hurt = 0
-- The view has to be turned toward the giant clock, once the player stands there.
local facing = false
local HINTS = {
	calm = "Fix the punch clock",
	sweep = "Hide behind a pillar",
	circle = "Stay in the pillar's shadow",
	lost = "He found you",
	won = "6:00 AM. His shift is over.",
}
local function enter()
	gui.Enabled = true
	-- Start zoomed out, then give the zoom back.
	player.CameraMaxZoomDistance = 26
	player.CameraMinZoomDistance = 18
	task.delay(0.5, function()
		player.CameraMinZoomDistance = 0.5
	end)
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
		local entrance = newPhase.kind == "enter" or newPhase.kind == "reveal"
		skipButton.Visible, skipping.Enabled = entrance, entrance
		if newPhase.kind == "enter" then
			facing = true
		end
		if newPhase.kind == "lost" then
			GuardMusic.fade(rules.music.lost)
		elseif newPhase.kind == "sweep" or newPhase.kind == "circle" then
			Sounds.play("marks")
		elseif newPhase.kind == "won" then
			GuardMusic.finish("six")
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
local shownClock, shownStoreys = 1, math.huge
local held: Humanoid? = nil
local hidden = false
local walk, leap, jumpHeight, view = 16, 50, 7.2, 70
-- What has already sounded in this scene.
local cues: { [string]: boolean } = {}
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
local AMBIENT = rgb(101, 111, 132)
local ambient, outdoor = Lighting.Ambient, Lighting.OutdoorAmbient
local reflections = Lighting.EnvironmentSpecularScale
local inArena = false

local function setPower(value: number)
	local face, reached = clockPower or value, storeys or math.huge
	-- Keep the hotel's light outside the arena. Floor two also updates Ambient during travel.
	if (camera.CFrame.Position - CENTER).Magnitude < 190 then
		inArena = true
		local fill = Color3.new():Lerp(AMBIENT, value)
		Lighting.Ambient, Lighting.OutdoorAmbient = fill, fill
		-- A reflection of the sky would trace the balconies in blue even in a blackout.
		Lighting.EnvironmentSpecularScale = reflections * value
	elseif inArena then
		inArena = false
		Lighting.Ambient, Lighting.OutdoorAmbient = ambient, outdoor
		Lighting.EnvironmentSpecularScale = reflections
	end
	if value == shownPower and face == shownClock and reached == shownStoreys then
		return
	end
	shownPower, shownClock, shownStoreys = value, face, reached
	for _, lamp in workspace.Terrain:GetChildren() do
		local light = if lamp.Name == "GuardLamp"
			then lamp:FindFirstChildOfClass("PointLight")
			else nil
		if light then
			lamps[light] = lamps[light] or light.Brightness
			light.Brightness = lamps[light] * value
		end
	end
	lightClock(face)
	lightRoom(if storeys then 1 else value, storeys)
end
-- The scene takes the camera and holds the player still. Nothing can hurt them during it.
local function hold(on: boolean, toward: Vector3?)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if on and not held and humanoid then
		held = humanoid
		walk, leap, jumpHeight = humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight
		humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
		view = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
	elseif not on and held then
		held.WalkSpeed, held.JumpPower, held.JumpHeight = walk, leap, jumpHeight
		held = nil
		camera.FieldOfView = view
		camera.CameraType = Enum.CameraType.Custom
		local root = humanoid and humanoid.RootPart
		if root and toward then
			-- Give the view back facing him, wherever he went.
			local flat = (toward - root.Position) * Vector3.new(1, 0, 1)
			camera.CFrame =
				CFrame.lookAt(root.Position - flat.Unit * 16 + Vector3.new(0, 9, 0), root.Position)
		end
	end
	local plain = not on and not skipButton.Visible
	timeText.Visible, heartText.Visible, hint.Visible = plain, plain, plain
end

-- His entrance ---------------------------------------------------------------------------------------
-- Just enough light on the player to see their own feet.
local footlight = Instance.new("PointLight")
footlight.Color, footlight.Range, footlight.Brightness = rgb(150, 175, 215), 13, 0
local footlightAt = Instance.new("Attachment")
footlightAt.Parent = workspace.Terrain
footlight.Parent = footlightAt
-- In the fight a light from behind picks the player out of the dark. It is level and narrow, so it
-- passes over the floor and the safe shadow stays dark.
local backlight = Instance.new("SpotLight")
backlight.Face, backlight.Angle, backlight.Range = Enum.NormalId.Front, 70, 8
backlight.Color, backlight.Brightness, backlight.Shadows = rgb(190, 205, 235), 0, false
local backlightAt = Instance.new("Attachment")
backlightAt.Parent = workspace.Terrain
backlight.Parent = backlightAt
local slowed: Humanoid? = nil
local usualSpeed = 16
local function slowDown(on: boolean, humanoid: Humanoid?)
	if on and humanoid and slowed ~= humanoid then
		slowed, usualSpeed = humanoid, humanoid.WalkSpeed
		humanoid.WalkSpeed = rules.enter.walkSpeed
	elseif not on and slowed then
		slowed.WalkSpeed = usualSpeed
		slowed = nil
	end
end
local ticks = -1
-- How far his head has turned, which way, and how much it leans.
type Reveal = { head: number, tilt: number, part: NightGuard.Showing }
local side = 1
local function playEnter(t: number, root: BasePart?)
	power, clockPower, storeys = 0, 0, 0
	local humanoid = root and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	hold(false)
	slowDown(true, humanoid)
	if root then
		if facing then
			facing = false
			camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 5, 18), root.Position)
		end
		footlightAt.WorldPosition = root.Position + Vector3.new(0, 5, 0)
		footlight.Brightness = 0.9 * smooth(0.4, 2, t)
	end
	-- The giant clock, ticking somewhere in the dark. A stand-in sound.
	local count = math.floor(t / rules.enter.tick)
	if count ~= ticks then
		ticks = count
		if count > 0 then
			Sounds.play("ring", if count % 2 == 0 then 0.5 else 0.44, 1.1)
		end
	end
end
local function playReveal(now: NightGuard.Phase, t: number, root: BasePart?): Reveal
	local part, k = NightGuard.revealAt(rules, t)
	local him = ground(NightGuard.guardAt(rules, now, t))
	local you = if root then root.Position else CENTER
	slowDown(false)
	hold(true)
	footlight.Brightness = 0
	ticks = -1
	local reveal: Reveal = { head = 0, tilt = 0, part = part }
	if cue("silence", true) then
		-- His head turns the same way his body will.
		side = if you.X >= him.X then -1 else 1
	end
	-- Behind the player, low, with him small in front of the giant clock.
	local toward = ((him - you) * Vector3.new(1, 0, 1)).Unit
	local from = you - toward * (11 - 2 * math.min(t / 5, 1)) + toward:Cross(Vector3.yAxis) * 7
	from = Vector3.new(from.X, CENTER.Y + 4.4, from.Z)
	local look, wide = him + Vector3.new(0, 25, 0), 74
	if part == "silence" then
		power, clockPower, storeys = 0, 0, 0
	elseif part == "light" then
		local on = k * rules.reveal.light
		if cue("light", true) then
			Sounds.play("beam", 0.55, 1)
			jolt = 0.25
		end
		clockPower = if on < 0.07
			then 0.5
			elseif on < 0.16 then 0.08
			elseif on < 0.24 then 0.7
			elseif on < 0.32 then 0.2
			else 1
		-- Then the doors, from the floor up, each storey with a clunk.
		local lit = math.clamp((on - 1) / 0.26, 0, 6)
		storeys = math.floor(lit)
		for storey = 1, 4 do
			if cue(`storey {storey}`, storeys >= storey) then
				Sounds.play("ring", 0.62 + storey * 0.05, 0.9)
			end
		end
		power = 0.6 * smooth(1, 2.4, on)
	else
		clockPower, storeys = 1, 6
		power = 0.6 + 0.4 * (if part == "look" then k else 0)
		local turned = if part == "head" then smooth(0.1, 0.92, k) else 1
		if part == "head" and cue("head", k > 0.1) then
			Sounds.play("guardBreath")
		end
		local eye = him + Vector3.new(-side * 1.6, 12.6, 15.5 - 3 * smooth(0, 1, (t - 4) / 4.1))
		from, look, wide = eye, him + Vector3.new(0, 14, 0), 40
		local across = eye - him
		-- All the way around, until his blank face is on you.
		local whole = math.pi - math.abs(math.atan2(across.X, across.Z)) - 0.02
		reveal.head = side * whole * turned
		reveal.tilt = side * (0.05 + 0.25 * smooth(0.6, 1, turned))
	end
	camera.CFrame = CFrame.lookAt(from, look)
	camera.FieldOfView = wide
	return reveal
end

-- From where the punch clock stood to where he holds it, out to his side.
local HELD = Vector3.new(3.5, 3.4, 0.4)
-- His left wrist when his hand lies on top of the punch clock, seen from its foot.
local GRIP = Vector3.new(-0.18, 5.3, 0.39)

type Take = {
	-- His left hand, and how much it is there.
	hand: Vector3,
	reaching: number,
	closing: number,
	bending: number,
	aiming: number,
	-- The punch clock once it is his, and the light in its dial's surroundings.
	clock: CFrame?,
	seen: number,
}
local function playTake(now: NightGuard.Phase, t: number): Take
	local part, k = NightGuard.turnAt(rules, t)
	local base = ground(now.spot)
	local grip = base + GRIP
	local take: Take =
		{ hand = grip, reaching = 0, closing = 0, bending = 0, aiming = 0, clock = nil, seen = 1 }
	local from, look, wide = base, base, 50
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
		take.seen = 0
		hold(k > 0.3)
		from, look = base + Vector3.new(4.4, 3.6, 12 - 2 * k), base + Vector3.new(0, 3, 0)
	elseif part == "reach" then
		-- A long hand comes down out of the dark, stops, and closes over it.
		hold(true)
		local down = 0.62 * smooth(0.12, 0.5, k) + 0.38 * smooth(0.72, 0.86, k)
		local creep = Vector3.new(math.sin(t * 7) * 0.05, math.sin(t * 9) * 0.04, 0)
		take.hand = grip + Vector3.new(1.2, 5.2, -0.8) * (1 - down) + creep
		take.reaching = 1
		take.closing = smooth(0.76, 0.88, k)
		take.bending = 0.32 * smooth(0, 0.8, k)
		if cue("clamp", k > 0.84) then
			jolt = 0.45
		end
		from, look =
			base + Vector3.new(3.4 - k, 3.2, 10 - 2.6 * k), base + Vector3.new(0, 3.9 + 0.6 * k, 0)
		wide = 46
	elseif part == "rip" then
		-- The giant clock begins to glow behind him as he tears it loose.
		hold(true)
		local strain, loose = smooth(0, 0.42, k), smooth(0.46, 0.72, k)
		local shiver = Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5)
			* (0.35 * strain * (1 - loose))
		take.hand = grip + shiver + HELD * loose
		take.reaching, take.closing = 1, 1
		take.bending = 0.32 + 0.2 * strain - 0.52 * loose
		take.clock = CFrame.new(take.hand)
			* CFrame.Angles(shiver.X * 0.3, 0, shiver.Z * 0.4 - 0.25 * loose * (1 - k))
			* CFrame.new(-GRIP)
		if cue("loose", k > 0.46) then
			jolt = 2
			sparks:Emit(60)
			shatter(now.spot, 16, 1.1)
		end
		from, look = base + Vector3.new(1.8, 2.4, 15), base + Vector3.new(0, 7.5 + k, -4.5)
		wide = 72
	else
		-- He leans over you with it, head on one side, and lifts his flashlight.
		hold(part == "loom", ground(NightGuard.guardAt(rules, now, t)))
		take.hand = grip + HELD
		take.reaching, take.closing = 1, 1
		take.aiming = if part == "loom" then smooth(0.42, 0.72, k) else 1 - k
		-- He leans down toward you, so it is plain that he looks at you.
		take.bending = 0.34 * smooth(0, 0.4, if part == "loom" then k else 1)
		if part == "blind" then
			take.reaching, take.closing = 0, 0
			take.seen = 0
			blinding.BackgroundTransparency = smooth(0.15, 1, k)
		else
			take.clock = CFrame.new(take.hand)
				* CFrame.Angles(0, 0, math.sin(t * 2.4) * 0.06)
				* CFrame.new(-GRIP)
			blinding.BackgroundTransparency = 1 - smooth(0.88, 0.98, k)
			if cue("torch", k > 0.88) then
				jolt = 0.3
			end
		end
		from = base + Vector3.new(-0.6 + k, 4 + k, 14 - 3 * k)
		look = base + Vector3.new(0.6 * (1 - k), 11 + 1.5 * k, -4.5)
		wide = 54 - 12 * k
	end
	if held then
		camera.CFrame = CFrame.lookAt(from, look)
		camera.FieldOfView = wide
	end
	return take
end

local function drawMachine(
	now: NightGuard.Phase,
	t: number,
	dt: number,
	guard: NightGuard.Spot,
	shining: boolean,
	take: Take?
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
	local taken = take and take.clock
	local ready = at ~= nil and at.up >= 1 and not now.done and now.kind ~= "turn"
	lightColumn(ready, dt)
	ring.Visible = ready
	glow.Enabled = at ~= nil or taken ~= nil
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
	placePieces(dt)
	if take then
		-- Amber while it stands there alone. It turns white just before his hand comes into view,
		-- because in amber light his navy sleeve looks green.
		local dark = rules.turn.dark
		glowAt.Position = Vector3.new(-0.9, 1.2, -3.7)
		glow.Color = GLOW:Lerp(rgb(255, 215, 215), smooth(dark, dark + 0.5, t))
		glow.Range = 7
	elseif at then
		-- The case has a dial on either side. Light the side the player sees. While his light is
		-- on, stay so close to the case that the shadow it stands in is as dark as the rest.
		local toward = (camera.CFrame.Position - case.Position).Unit
		glowAt.WorldPosition = case.Position
			+ toward * (if shining then 2.6 else 3.8)
			+ Vector3.yAxis * (if shining then 1.6 else 1)
		glow.Color, glow.Range = GLOW, if shining then 5.5 else 10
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
	local take: Take? = nil
	local reveal: Reveal? = nil
	clockPower, storeys = nil, nil
	if now.kind == "turn" then
		take = playTake(now, t)
	elseif now.kind == "enter" then
		table.clear(cues)
		playEnter(t, root)
	elseif now.kind == "reveal" then
		reveal = playReveal(now, t, root)
	else
		slowDown(false)
		footlight.Brightness = 0
		hold(false, ground(guard))
		table.clear(cues)
		power = 1
		blinding.BackgroundTransparency = 1
	end
	setPower(power)
	backlight.Brightness = if root and not held and now.kind ~= "enter" then 1.4 * power else 0
	if root then
		local back = camera.CFrame.RightVector:Cross(Vector3.yAxis)
		backlightAt.WorldCFrame =
			CFrame.lookAlong(root.Position + back * 4.6 - Vector3.yAxis * 1.3, -back)
	end
	drawMachine(now, t, dt, guard, beam.on, take)
	if jolt > 0.01 then
		local shake = jolt * 0.35
		camera.CFrame *= CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
	end
	jolt *= math.exp(-dt * 7)
	if character and (held or hidden) then
		-- The player's own character stays out of the picture.
		hidden = held ~= nil and (take ~= nil or (reveal ~= nil and reveal.part ~= "light"))
		for _, piece in character:GetDescendants() do
			if piece:IsA("BasePart") then
				piece.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	if held then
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
	elseif now.kind == "enter" or now.kind == "reveal" then
		yaw, aiming = 0, 0 -- his back to the player, looking at the giant clock
	end
	local body = CFrame.new(place) * CFrame.Angles(0, yaw, 0)
	figure.pose({
		at = body,
		drift = body:VectorToObjectSpace(drift),
		aiming = aiming,
		bending = if take then take.bending else 0,
		hand = if take then take.hand else target,
		reaching = if take then take.reaching else 0,
		closing = if take then take.closing else 0,
		lamp = if take and take.reaching > 0
			then ground(now.spot) + Vector3.new(-3.2, 9.6, -0.6)
			else nil,
		tilt = if reveal then reveal.tilt elseif take and take.reaching > 0 then 0.24 else 0.16,
		head = if reveal then reveal.head elseif now.kind == "enter" then 0 else nil,
		-- In the scene he looks right into the camera.
		watching = target + Vector3.new(0, if take then 0 else 1.5, 0),
		clock = os.clock(),
	})

	rim.Brightness = 1.6 * (if take then shownClock else shownPower)
	rimSpot.WorldPosition = (body * CFrame.new(3, 17, if reveal then 9 else -9)).Position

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
	glow.Brightness = if beam.on
		then 0.28 + 0.65 * spark
		else (if take then 1.55 else 0.95) + 4 * spark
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
	elseif now.kind == "enter" then
		dark = 1 - smooth(0.3, 1.6, t)
	elseif now.kind == "won" then
		dark = smooth(rules.wonSeconds - 1.3, rules.wonSeconds - 0.3, t)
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
