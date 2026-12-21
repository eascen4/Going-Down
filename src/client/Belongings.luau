-- What flies out of a burst case: its broken pieces, and somebody's things fluttering down. All of it
-- is only for show, and there is a limit on how much is in the air so phones keep up.
local Balance =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Balance"))

local rgb = Color3.fromRGB
local FLOOR = Balance.floorThree.room.bottom
local LIMIT = 170 -- parts in the air at once
local Material, Shape = Enum.Material, Enum.PartType
local SIDE = CFrame.Angles(0, math.rad(90), 0)
local UP = CFrame.Angles(0, 0, math.rad(90))

type Thing = {
	parts: { BasePart },
	offsets: { CFrame },
	at: Vector3,
	speed: Vector3,
	turn: CFrame,
	spin: Vector3,
	-- How much the air holds it: cloth and paper sway down slowly, broken pieces drop.
	air: number,
	sway: number,
	age: number,
	life: number,
	landed: boolean,
}
local things: { Thing } = {}
local flying = 0

local folder = Instance.new("Folder")
folder.Name = "Belongings"
folder.Parent = workspace

type Piece = {
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
}
local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local CLOTH = { rgb(214, 205, 184), rgb(126, 62, 58), rgb(72, 104, 112), rgb(172, 136, 82) }
local function cloth(): Color3
	return CLOTH[math.random(#CLOTH)]
end

local make: { [string]: () -> { Piece } } = {
	shirt = function()
		local color = cloth()
		local fabric = Material.Fabric
		return {
			{ size = v(1.3, 0.1, 1.6), at = CFrame.new(), color = color, material = fabric },
			{
				size = v(0.95, 0.09, 0.5),
				at = CFrame.new(-0.95, 0, -0.45) * CFrame.Angles(0, 0.5, 0.15),
				color = color,
				material = fabric,
			},
			{
				size = v(0.95, 0.09, 0.5),
				at = CFrame.new(0.95, 0, -0.45) * CFrame.Angles(0, -0.5, -0.15),
				color = color,
				material = fabric,
			},
			{ size = v(0.5, 0.13, 0.22), at = CFrame.new(0, 0, -0.75), color = rgb(236, 228, 208) },
		}
	end,
	sock = function()
		local color = cloth()
		return {
			{
				size = v(0.32, 0.1, 0.8),
				at = CFrame.new(),
				color = color,
				material = Material.Fabric,
			},
			{
				size = v(0.6, 0.1, 0.32),
				at = CFrame.new(0.16, 0, 0.45),
				color = color,
				material = Material.Fabric,
			},
		}
	end,
	shoe = function()
		return {
			{ size = v(0.42, 0.2, 1.1), at = CFrame.new(), color = rgb(34, 24, 20) },
			{ size = v(0.42, 0.42, 0.5), at = CFrame.new(0, 0.28, 0.28), color = rgb(74, 46, 32) },
			{ size = v(0.4, 0.22, 0.6), at = CFrame.new(0, 0.16, -0.22), color = rgb(74, 46, 32) },
		}
	end,
	letter = function()
		return {
			{ size = v(0.95, 0.04, 0.65), at = CFrame.new(), color = rgb(228, 216, 184) },
			{ size = v(0.18, 0.07, 0.18), at = CFrame.new(), color = rgb(140, 40, 36) },
		}
	end,
	hat = function()
		local brown = rgb(94, 66, 46)
		return {
			{
				size = v(0.1, 1.7, 1.7),
				at = UP,
				color = brown,
				material = Material.Fabric,
				shape = Shape.Cylinder,
			},
			{
				size = v(0.7, 1, 1),
				at = CFrame.new(0, 0.38, 0) * UP,
				color = brown,
				material = Material.Fabric,
				shape = Shape.Cylinder,
			},
			{
				size = v(0.18, 1.06, 1.06),
				at = CFrame.new(0, 0.16, 0) * UP,
				color = rgb(120, 44, 40),
				shape = Shape.Cylinder,
			},
		}
	end,
	bandage = function()
		return {
			{
				size = v(0.5, 0.5, 0.5),
				at = UP,
				color = rgb(232, 226, 210),
				shape = Shape.Cylinder,
			},
			{
				size = v(0.46, 0.04, 1.5),
				at = CFrame.new(0, -0.22, 0.7),
				color = rgb(232, 226, 210),
			},
		}
	end,
	bottle = function()
		return {
			{
				size = v(0.65, 0.34, 0.34),
				at = UP,
				color = rgb(96, 58, 26),
				material = Material.Glass,
				shape = Shape.Cylinder,
			},
			{ size = v(0.16, 0.18, 0.16), at = CFrame.new(0, 0.4, 0), color = rgb(196, 176, 132) },
		}
	end,
	violin = function()
		local wood = rgb(140, 70, 32)
		return {
			{ size = v(0.26, 1, 1), at = UP, color = wood, shape = Shape.Cylinder },
			{
				size = v(0.26, 0.8, 0.8),
				at = CFrame.new(0, 0, -0.65) * UP,
				color = wood,
				shape = Shape.Cylinder,
			},
			{ size = v(0.16, 0.14, 1.5), at = CFrame.new(0, 0.08, -1.45), color = rgb(30, 22, 18) },
		}
	end,
	bow = function()
		return {
			{ size = v(0.07, 0.07, 2.3), at = CFrame.new(), color = rgb(110, 62, 34) },
			{ size = v(0.03, 0.05, 2.1), at = CFrame.new(0.1, 0, 0), color = rgb(228, 216, 184) },
		}
	end,
}

local clothes = { "shirt", "sock", "letter", "shoe", "shirt", "sock", "letter" }
-- A special bag always shows whose it was, first.
local special: { [string]: { string } } = {
	HatBox = { "hat" },
	DoctorsBag = { "bandage", "bottle", "bandage" },
	ViolinCase = { "violin", "bow" },
	CarpetBag = { "shirt", "shoe", "shoe" },
}
local drops = { shoe = true, bottle = true, violin = true }

local function throw(
	parts: { BasePart },
	offsets: { CFrame },
	at: Vector3,
	turn: CFrame,
	speed: Vector3,
	air: number,
	life: number
)
	flying += #parts
	table.insert(things, {
		parts = parts,
		offsets = offsets,
		at = at,
		speed = speed,
		turn = turn,
		spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* (if air > 1 then 7 else 18),
		air = air,
		sway = math.random() * 6,
		age = 0,
		life = life,
		landed = false,
	})
end

local Belongings = {}

-- `crowd` is how many cases burst in the same swing: each then throws less.
function Belongings.spill(look: string, at: Vector3, crowd: number, size: number)
	local names = table.clone(special[look] or {})
	local wanted = if look == "HeavyTrunk" then 12 else math.max(math.ceil(5 * size) - crowd, 2)
	while #names < wanted do
		table.insert(names, clothes[math.random(#clothes)])
	end
	for index = 1, wanted do
		local name = names[index]
		local pieces = make[name]()
		if flying + #pieces > LIMIT then
			return
		end
		local parts: { BasePart }, offsets: { CFrame } = {}, {}
		for _, piece in pieces do
			local part = Instance.new("Part")
			part.Size = piece.size
			part.Color = piece.color
			part.Material = piece.material or Material.SmoothPlastic
			part.Shape = piece.shape or Shape.Block
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			part.CFrame = CFrame.new(at) * piece.at
			part.Parent = folder
			table.insert(parts, part)
			table.insert(offsets, piece.at)
		end
		local angle = math.random() * math.pi * 2
		local out = 3 + math.random() * 5
		local heavy = drops[name] == true
		throw(
			parts,
			offsets,
			at + Vector3.new(0, 0.8, 0),
			CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Vector3.new(math.cos(angle) * out, 13 + math.random() * 7, math.sin(angle) * out),
			if heavy then 0.6 else 3.2,
			2.2 + math.random() * 0.6
		)
	end
end

-- One piece flying off, such as a lock.
function Belongings.fling(part: BasePart, away: Vector3)
	part.CanCollide = false
	part.CastShadow = false
	part.Parent = folder
	throw(
		{ part },
		{ CFrame.new() },
		part.Position,
		part.CFrame.Rotation,
		away * 5 + Vector3.new(math.random() * 6 - 3, 15, math.random() * 6 - 3),
		0.5,
		1.1
	)
end

-- Breaks the case itself into its straps, brass and leather.
function Belongings.shatter(model: Model, crowd: number)
	local middle = model:GetPivot().Position + Vector3.new(0, 1, 0)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local small = part.Size.Magnitude < 1.2
		-- Rivets and tag lines are too small to miss.
		if flying >= LIMIT or (small and math.random() < 0.3 + crowd * 0.12) then
			part:Destroy()
			continue
		end
		part.CanCollide = false
		part.CastShadow = false
		local away = part.Position - middle
		local out = Vector3.new(away.X, 0, away.Z)
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.new(math.random() - 0.5, 0, 0)
		part.Parent = folder
		throw(
			{ part },
			{ CFrame.new() },
			part.Position,
			part.CFrame.Rotation,
			out * (6 + math.random() * 9) + Vector3.new(0, 8 + math.random() * 9, 0),
			0.5,
			0.55 + math.random() * 0.45
		)
	end
	model:Destroy()
end

local moving: { BasePart }, places: { CFrame } = {}, {}
function Belongings.step(dt: number)
	for index = #things, 1, -1 do
		local thing = things[index]
		thing.age += dt
		if thing.age >= thing.life then
			for _, part in thing.parts do
				part:Destroy()
			end
			flying -= #thing.parts
			things[index] = things[#things]
			things[#things] = nil
			continue
		end
		if not thing.landed then
			local gravity = if thing.air > 1 and thing.speed.Y < 0 then 9 else 42
			local drag = math.exp(-thing.air * dt)
			thing.speed = Vector3.new(
				thing.speed.X * drag,
				math.max(thing.speed.Y - gravity * dt, if thing.air > 1 then -4.2 else -60),
				thing.speed.Z * drag
			)
			local drift = Vector3.zero
			if thing.air > 1 and thing.speed.Y < 0 then
				local wave = thing.age * 4 + thing.sway
				drift = Vector3.new(math.cos(wave), 0, math.sin(wave * 0.8)) * 2.4
			end
			thing.at += (thing.speed + drift) * dt
			local spin = thing.spin * dt
			thing.turn *= CFrame.Angles(spin.X, spin.Y, spin.Z)
			if thing.at.Y <= FLOOR + 0.12 then
				thing.at = Vector3.new(thing.at.X, FLOOR + 0.12, thing.at.Z)
				thing.landed = true
				if thing.air > 1 then
					-- Cloth and paper lie flat.
					local _, yaw = thing.turn:ToOrientation()
					thing.turn = CFrame.Angles(0, yaw, 0)
				end
			end
		end
		local left = thing.life - thing.age
		for number, part in thing.parts do
			if left < 0.35 then
				part.Transparency = math.max(part.Transparency, 1 - left / 0.35)
			end
			table.insert(moving, part)
			table.insert(places, CFrame.new(thing.at) * thing.turn * thing.offsets[number])
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
end

local KEY = rgb(236, 176, 74)
-- An old brass key: a ring, a shaft and two teeth. Lies along X.
function Belongings.key(): ({ BasePart }, { CFrame })
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	local pieces: { Piece } = {
		{ size = v(0.14, 0.62, 0.62), at = SIDE, color = KEY, shape = Shape.Cylinder },
		{ size = v(0.17, 0.3, 0.3), at = SIDE, color = rgb(70, 40, 12), shape = Shape.Cylinder },
		{ size = v(0.95, 0.15, 0.13), at = CFrame.new(0.72, 0, 0), color = KEY },
		{ size = v(0.13, 0.3, 0.12), at = CFrame.new(0.9, -0.2, 0), color = KEY },
		{ size = v(0.13, 0.36, 0.12), at = CFrame.new(1.12, -0.23, 0), color = KEY },
	}
	for index, piece in pieces do
		local part = Instance.new("Part")
		part.Size = piece.size
		part.Color = piece.color
		part.Shape = piece.shape or Shape.Block
		-- Bright enough to follow in the dark corners.
		part.Material = if index == 2 then Material.SmoothPlastic else Material.Neon
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = folder
		table.insert(parts, part)
		table.insert(offsets, piece.at)
	end
	return parts, offsets
end

return Belongings
