-- What flies out of a burst case: somebody's things, fluttering down. All of it is only for show, and
-- there is a limit on how much is in the air so phones keep up.
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Moves = require(Storage.Shared:WaitForChild("Moves"))
local PickupModels = require(script.Parent:WaitForChild("PickupModels"))
local Flutter = require(script.Parent:WaitForChild("moves"):WaitForChild("Flutter"))

local rgb = Color3.fromRGB
local FLOOR = Balance.floorThree.room.bottom
local LIMIT = 170 -- parts in the air at once
local Material, Shape = Enum.Material, Enum.PartType
local SIDE = CFrame.Angles(0, math.rad(90), 0)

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
	-- Cloth and paper play a recording instead, a track for each part.
	recorded: { Moves.Track }?,
	lands: number,
	-- How far its underside is below its own middle.
	low: number,
}
local things: { Thing } = {}
local flying = 0

local folder = Instance.new("Folder")
folder.Name = "Belongings"
folder.Parent = workspace

local CLOTH = { rgb(214, 205, 184), rgb(126, 62, 58), rgb(72, 104, 112), rgb(172, 136, 82) }

local flutters: { [string]: { lands: number, tracks: { [string]: Moves.Track } } } = {}
for name, thing in Flutter.things do
	local tracks = {}
	for part, text in thing.parts do
		tracks[part] = Moves.read(text, 7)
	end
	flutters[name] = { lands = thing.lands, tracks = tracks }
end

local clothes = { "Shirt", "Sock", "Letter", "Shoe", "Shirt", "Sock", "Letter" }
-- A special bag always shows whose it was, first.
local special: { [string]: { string } } = {
	HatBox = { "Hat" },
	DoctorsBag = { "Bandage", "Bottle", "Bandage" },
	ViolinCase = { "Violin", "Bow" },
	CarpetBag = { "Shirt", "Shoe", "Shoe" },
}
local drops = { Shoe = true, Bottle = true, Violin = true }

local function out(): Vector3
	local angle = math.random() * math.pi * 2
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local Belongings = {}

-- `at` is the floor under the case, and `crowd` how many cases burst in the same swing: each then
-- throws less.
function Belongings.spill(look: string, at: Vector3, crowd: number, size: number)
	local names = table.clone(special[look] or {})
	local wanted = if look == "HeavyTrunk" then 12 else math.max(math.ceil(5 * size) - crowd, 2)
	while #names < wanted do
		table.insert(names, clothes[math.random(#clothes)])
	end
	for index = 1, wanted do
		local name = names[index]
		if flying > LIMIT - 5 then
			return
		end
		local parts, offsets = PickupModels.make(name)
		local color = CLOTH[math.random(#CLOTH)]
		for _, part in parts do
			if part:GetAttribute("Cloth") then
				part.Color = color
			end
			part.Parent = folder
		end
		flying += #parts
		local low = 0
		for number, part in parts do
			low = math.max(low, part.Size.Y / 2 - offsets[number].Position.Y)
		end
		local thing: Thing = {
			parts = parts,
			offsets = offsets,
			at = at,
			speed = Vector3.zero,
			turn = CFrame.Angles(0, math.random() * math.pi * 2, 0),
			spin = Vector3.zero,
			air = 0,
			sway = math.random() * 6,
			age = 0,
			life = 0,
			landed = false,
			recorded = nil,
			lands = 0,
			low = low,
		}
		local flutter = flutters[name]
		if flutter then
			-- The recorded path, turned another way each time, and a little wider or narrower.
			local tracks: { Moves.Track } = {}
			for number, part in parts do
				tracks[number] = flutter.tracks[part.Name]
			end
			thing.recorded = tracks
			thing.lands = flutter.lands
			thing.speed = out() * math.random() * 0.8
			thing.life = flutter.lands + 0.6 + math.random() * 0.5
		else
			local heavy = drops[name] == true
			thing.at += Vector3.new(0, 1.8, 0)
			thing.turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			thing.speed = out() * (3 + math.random() * 5)
				+ Vector3.new(0, 13 + math.random() * 7, 0)
			thing.air = if heavy then 0.6 else 3.2
			thing.spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
				* (if heavy then 18 else 7)
			thing.life = 2.7 + math.random() * 0.6
		end
		table.insert(things, thing)
	end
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
		local recorded = thing.recorded
		if recorded then
			thing.at += thing.speed * (if thing.age < thing.lands then dt else 0)
		elseif not thing.landed then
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
			if thing.at.Y <= FLOOR + thing.low then
				thing.at = Vector3.new(thing.at.X, FLOOR + thing.low, thing.at.Z)
				thing.landed = true
				-- It comes to rest the right way up.
				local _, yaw = thing.turn:ToOrientation()
				thing.turn = CFrame.Angles(0, yaw, 0)
			end
		end
		local left = thing.life - thing.age
		for number, part in thing.parts do
			if left < 0.35 then
				part.Transparency = math.max(part.Transparency, 1 - left / 0.35)
			end
			table.insert(moving, part)
			local at = CFrame.new(thing.at) * thing.turn
			if recorded then
				local row = Moves.at(recorded[number], thing.age * Flutter.fps)
				at *= CFrame.new(row[1], row[2], row[3], row[4], row[5], row[6], row[7])
			end
			table.insert(places, at * thing.offsets[number])
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
end

-- The keys that fly to you: three shapes, each with its paper tag. Lies along X.
local KEYS = { "KeyOval", "KeyDiamond", "KeyRound" }
function Belongings.looseKey(): ({ BasePart }, { CFrame })
	local parts, offsets = PickupModels.make(KEYS[math.random(#KEYS)])
	for _, part in parts do
		part.Parent = folder
	end
	return parts, offsets
end

type Piece = { size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType? }
local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local KEY = rgb(236, 176, 74)
-- The key in the gate's scene: a ring, a shaft and two teeth. Lies along X.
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
