-- The Night Guard's ending, animated in Blender: the player's double, the restocker in the open office
-- door, and the light of every shot. The fight's script moves the camera, him and the clocks.
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local GuardShot = require(script.Parent:WaitForChild("GuardShot"))
local GuardDouble = require(script.Parent:WaitForChild("GuardDouble"))
local shot = require(script.Parent:WaitForChild("EndingShot"))

export type Moment = {
	frame: GuardShot.Frame,
	camera: CFrame,
	view: number,
	-- How far the arena and the giant clock are lit. The clock swells beyond 1.
	power: number,
	clock: number,
	white: number,
	black: number,
	-- His chest, or nil once he is gone, and the pieces of him with a place of their own.
	chest: CFrame?,
	free: { [string]: CFrame },
	punchClock: CFrame,
	-- How bright the punch clock shines by itself: hardly, among the silhouettes.
	glow: number,
	-- The giant clock's hands, in degrees from twelve.
	minute: number,
	hour: number,
}
local GuardEnding = {}

-- In Blender he faces the player's way; in the arena the giant clock is on the other side.
local ABOUT = CFrame.Angles(0, math.pi, 0)
local WARM, AMBER, COOL =
	Color3.new(1, 0.86, 0.68), Color3.new(1, 0.76, 0.5), Color3.new(0.7, 0.83, 1)
-- Where the player and the punch clock stand, in Blender's directions like every place below.
local YOU, PUNCH = Vector3.new(0, -20, 0), Vector3.new(-4.08, -19.78, 0)
local DAYLIGHT = Color3.fromRGB(240, 212, 176)
local GREEN, OAK = Color3.fromRGB(48, 79, 69), Color3.fromRGB(88, 65, 48)

-- The light: in which shots it burns, from where to where, and how. `follow` keeps it by one of his
-- joints. `by` is the number in the animation that dims it.
type Lamp = {
	shots: { number },
	from: Vector3,
	to: Vector3?,
	follow: string?,
	color: Color3,
	bright: number,
	angle: number,
	range: number,
	by: string?,
	shadows: boolean?,
}
local at3 = Vector3.new
local LAMPS: { Lamp } = {
	-- The giant clock on the floor.
	{
		shots = { 1, 3, 4, 5, 6, 7, 8, 9 },
		from = at3(0, 40, 36),
		to = at3(0, -18, 0),
		color = AMBER,
		bright = 0.7,
		angle = 62,
		range = 120,
		by = "clockLight",
		shadows = true,
	},
	-- Rush: his face and the hand that comes.
	{
		shots = { 1 },
		follow = "Head",
		from = at3(-5, -7, 1),
		color = COOL,
		bright = 1.1,
		angle = 37,
		range = 18,
		by = "guardLight",
	},
	{
		shots = { 1 },
		follow = "LeftPalm",
		from = at3(-3, -4, 2),
		color = Color3.new(0.96, 0.93, 0.87),
		bright = 0.55,
		angle = 52,
		range = 12,
		by = "guardLight",
	},
	-- Through his eyes: the glove, and the player far below.
	{
		shots = { 3 },
		follow = "LeftPalm",
		from = at3(-3, 4, 5),
		color = WARM,
		bright = 0.88,
		angle = 51,
		range = 14,
		by = "guardLight",
	},
	{
		shots = { 3 },
		from = YOU + at3(-7, 5, 10),
		to = YOU + at3(-1, 0, 2),
		color = WARM,
		bright = 1.65,
		angle = 53,
		range = 24,
		shadows = true,
	},
	-- The punch clock, the cap on it, and his bowed head.
	{
		shots = { 4 },
		from = PUNCH + at3(-5, 5, 6),
		to = PUNCH + at3(0, 0.8, 2.2),
		color = WARM,
		bright = 1.1,
		angle = 50,
		range = 18,
		shadows = true,
	},
	{
		shots = { 5 },
		from = PUNCH + at3(4, -7, 7),
		to = PUNCH + at3(0, 0, 5),
		color = WARM,
		bright = 1.1,
		angle = 42,
		range = 20,
	},
	{
		shots = { 5 },
		from = PUNCH + at3(-6, -3, 12),
		to = PUNCH + at3(-0.5, 2, 10),
		color = COOL,
		bright = 1.1,
		angle = 54,
		range = 20,
	},
	-- The first light on his face, and the player getting up behind him.
	{
		shots = { 6 },
		follow = "Head",
		from = at3(4, 20, 6),
		color = WARM,
		bright = 1.87,
		angle = 50,
		range = 40,
		by = "guardLight",
	},
	{
		shots = { 6 },
		from = YOU + at3(-8, 8, 11),
		to = YOU + at3(-2, 0, 3),
		color = WARM,
		bright = 1.1,
		angle = 60,
		range = 26,
		by = "playerLight",
	},
	-- From behind the player, and on their face.
	{
		shots = { 8 },
		from = at3(-3, -36, 14),
		to = at3(-1, -20, 3),
		color = WARM,
		bright = 0.88,
		angle = 60,
		range = 34,
		by = "playerLight",
	},
	{
		shots = { 9 },
		from = YOU + at3(6, 10, 7),
		to = YOU + at3(0, 0, 4),
		color = Color3.new(1, 0.87, 0.7),
		bright = 1.43,
		angle = 50,
		range = 22,
		by = "playerLight",
	},
	{
		shots = { 9 },
		from = YOU + at3(-6, -8, 9),
		to = YOU + at3(-2, 0, 4.5),
		color = COOL,
		bright = 0.55,
		angle = 50,
		range = 20,
		by = "playerLight",
	},
	-- On the restocker, from inside the arena.
	{
		shots = { 8 },
		from = at3(88.5, 154, 8),
		to = at3(94.2, 162.9, 3.4),
		color = Color3.new(1, 0.94, 0.86),
		bright = 0.88,
		angle = 60,
		range = 22,
		by = "doorLight",
	},
}

-- Puts what Blender calls (x, y, z) into the scene's own directions.
local function turned(p: Vector3): Vector3
	return Vector3.new(-p.X, p.Z, p.Y)
end

-- `office` is the middle of the office's stretch of wall, on the floor, with +Z into the arena.
function GuardEnding.new(
	parent: Instance,
	center: Vector3,
	office: CFrame,
	openWall: (boolean) -> ()
)
	local at = GuardShot.new(shot :: any)
	local origin = CFrame.new(center) * ABOUT

	-- The open office: the wall with a hole in it, the door, and bright light behind it.
	local set = Instance.new("Folder")
	set.Name = "Ending"
	local walls = Storage:WaitForChild("NightGuardWalls")
	local function piece(name: string): MeshPart
		local part = walls:WaitForChild(name):Clone() :: MeshPart
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			-- As bright as the walls around it.
			surface.Color = Color3.new(0.59, 0.59, 0.59)
		end
		part.Parent = set
		return part
	end
	piece("BayOpen"):PivotTo(office)
	local leaf = piece("BayLeaf")
	local function plain(name: string, size: Vector3, place: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color = name, size, place, color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Parent = set
		return part
	end
	local back = plain("DoorBack", Vector3.new(7.38, 13.18, 0.1), office, GREEN)
	local daylight = plain(
		"Daylight",
		Vector3.new(7.5, 13.4, 0.1),
		office * CFrame.new(0, 6.6, -4.05),
		Color3.new()
	)
	daylight.Material = Enum.Material.Neon
	for side = -1, 1, 2 do
		plain(
			"Reveal",
			Vector3.new(0.05, 13.2, 4),
			office * CFrame.new(side * 3.72, 6.6, -2),
			GREEN
		)
	end
	plain("Lintel", Vector3.new(7.5, 0.05, 4), office * CFrame.new(0, 13.22, -2), GREEN)
	plain("Boards", Vector3.new(7.5, 0.1, 4.6), office * CFrame.new(0, -0.03, -1.9), OAK)
	local spill = Instance.new("SpotLight")
	local spillAt = Instance.new("Attachment")
	spillAt.Name = "EndingLight"
	spillAt.Parent = workspace.Terrain
	spillAt.WorldCFrame = CFrame.lookAt(
		(office * CFrame.new(0, 9, -3)).Position,
		(office * CFrame.new(0, 0, 22)).Position
	)
	spill.Face, spill.Angle, spill.Range = Enum.NormalId.Front, 60, 60
	spill.Color, spill.Brightness, spill.Shadows = WARM, 0, true
	spill.Parent = spillAt

	local lamps: { { item: Lamp, light: SpotLight, place: Attachment } } = {}
	for _, item in LAMPS do
		local place = Instance.new("Attachment")
		place.Name = "EndingLight"
		place.Parent = workspace.Terrain
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color, light.Angle, light.Range = item.color, item.angle, item.range
		light.Shadows = item.shadows == true
		light.Brightness = 0
		light.Parent = place
		if item.to then
			place.WorldCFrame =
				CFrame.lookAt(origin * turned(item.from), origin * turned(item.to :: Vector3))
		end
		table.insert(lamps, { item = item, light = light, place = place })
	end

	-- The two people. The animation gives the same numbers for both.
	local player: GuardDouble.Double? = nil
	local restocker = GuardDouble.new(Storage:WaitForChild("Restocker") :: Model, set)
	local face = restocker and restocker.model:FindFirstChildWhichIsA("FaceControls", true)
	if face then
		face.LeftLipCornerPuller, face.RightLipCornerPuller = 1, 1
		face.LeftInnerBrowRaiser, face.RightInnerBrowRaiser = 0.6, 0.6
	end
	local numbers: { [string]: number }? = nil
	local function bent(who: GuardDouble.Double, name: string, turn: CFrame)
		local x, y, z = turn:ToEulerAnglesXYZ()
		who.bend(name, math.deg(x), math.deg(y), math.deg(z))
	end
	local function pose(who: GuardDouble.Double, kind: string, n: { [string]: number })
		local function rad(name: string): number
			return math.rad(n[kind .. name])
		end
		who.bend("Waist", -n[kind .. "Lean"], 0, 0)
		bent(who, "Neck", CFrame.Angles(0, rad("HeadTurn"), 0) * CFrame.Angles(rad("HeadUp"), 0, 0))
		for side = -1, 1, 2 do
			local name = if side == -1 then "Left" else "Right"
			bent(
				who,
				name .. "Shoulder",
				CFrame.Angles(0, 0, side * rad(name .. "Out"))
					* CFrame.Angles(rad(name .. "Arm"), 0, 0)
			)
			who.bend(name .. "Elbow", n[`{kind}{name}Elbow`], 0, 0)
			who.bend(name .. "Hip", n[`{kind}{name}Leg`], 0, 0)
			who.bend(name .. "Knee", -n[`{kind}{name}Knee`], 0, 0)
		end
	end
	local function stand(who: GuardDouble.Double, kind: string, n: { [string]: number })
		-- What Blender's figure sinks into its knees, a taller or shorter avatar does by as much more or less.
		local sunk = n[kind .. "Z"] * who.ground / 3
		who.root.CFrame = origin
			* CFrame.new(-n[kind .. "X"], who.ground + sunk, n[kind .. "Y"])
			* CFrame.Angles(0, math.rad(n[kind .. "Facing"]), 0)
	end
	RunService.PreSimulation:Connect(function()
		local n = numbers
		if n then
			if player then
				pose(player, "player", n)
			end
			if restocker then
				pose(restocker, "restocker", n)
			end
		end
	end)

	local AWAY = CFrame.new(center - Vector3.new(0, 40, 0))
	local ending = { marks = shot.marks, steps = shot.steps }
	function ending.start(character: Model)
		if player then
			player.model:Destroy()
		end
		player = GuardDouble.new(character, set)
	end
	-- `where` says where one of his joints is.
	function ending.show(t: number, where: (string) -> Vector3): Moment
		local frame = at(t)
		local n = frame.numbers
		numbers = n
		local index = 1
		while index <= #shot.cuts and t >= (shot.cuts[index] + 1) / shot.fps do
			index += 1
		end
		set.Parent = parent
		openWall(true)
		if player then
			if n.playerSeen > 0.5 then
				stand(player, "player", n)
			else
				player.root.CFrame = AWAY
			end
		end
		if restocker then
			stand(restocker, "restocker", n)
		end
		-- He says his line with his mouth too.
		if face then
			local since = t - shot.marks.line
			face.JawDrop = if since > 0 and since < 1.3
				then 0.5 * math.abs(math.sin(since * 11))
				else 0
		end
		local hinge = office * CFrame.new(-3.7, 0, 0.14) * CFrame.Angles(0, -math.rad(n.door), 0)
		leaf:PivotTo(hinge)
		back.CFrame = hinge * CFrame.new(3.7, 6.6, -0.12)
		local open = n.door > 0.5
		daylight.Color = if open then DAYLIGHT else Color3.new()
		spill.Brightness = 2.5 * n.doorLight
		for _, lamp in lamps do
			local item = lamp.item
			local on = table.find(item.shots, index) ~= nil
			lamp.light.Brightness = if on
				then item.bright * (if item.by then n[item.by] else 1)
				else 0
			if on and item.follow then
				local target = where(item.follow)
				lamp.place.WorldCFrame =
					CFrame.lookAt(target + origin:VectorToWorldSpace(turned(item.from)), target)
			end
		end

		local free =
			{ Flashlight = origin * frame.places.flashlight, Cap = origin * frame.places.cap }
		if index == 3 then
			-- Through his own eyes, so not from inside his head.
			free.Neck, free.Head, free.Cap = AWAY, AWAY, AWAY
		end
		return {
			frame = frame,
			camera = origin * frame.places.camera,
			view = n.view,
			power = 0.12,
			clock = n.clockLight,
			white = math.clamp(n.white, 0, 1) ^ 0.4,
			black = math.clamp(n.black, 0, 1) ^ 0.55,
			chest = if n.guardSeen > 0.5 and frame.chest then origin * frame.chest else nil,
			free = free,
			punchClock = origin * frame.places.clock * ABOUT,
			glow = if index == 2 then 0.05 else 0.5,
			minute = n.giant,
			hour = if n.giant > 1 then 179 else 180,
		}
	end
	-- Says whether it was playing.
	function ending.stop(): boolean
		if not numbers then
			return false
		end
		numbers = nil
		set.Parent = nil
		openWall(false)
		spill.Brightness = 0
		for _, lamp in lamps do
			lamp.light.Brightness = 0
		end
		if player then
			player.model:Destroy()
			player = nil
		end
		return true
	end
	return ending
end

return GuardEnding
