-- The elevator cars, one on each floor and one in the lobby: their doors, lamps, needles and the glass of
-- the chandelier. None of them ever moves; scenes only change what is seen.
local rgb = Color3.fromRGB

export type Door = { model: Model, open: CFrame, side: number }
type Lamp = { light: Light, full: number }
type Glass = { part: BasePart, full: Color3 }
type Rest = { part: BasePart, at: CFrame }
export type Car = {
	floor: Instance,
	-- How high its floor is.
	height: number,
	doors: { Door },
	shut: number,
	lamps: { Lamp },
	glass: { Glass },
	power: number,
	-- The needle over the doors outside, and how it rests about its hub.
	needle: Rest,
	hub: CFrame,
	-- The small dial over the doors inside, and where its needle points when nothing happens.
	inner: { part: BasePart, at: CFrame },
	innerHub: CFrame,
	rest: number,
	-- What jolts with the cabin, and the chandelier's glass that swings as well.
	cabin: { Rest },
	hanging: { Rest },
	hook: CFrame,
}

local Cars = {}

-- How far around the small dial each stop is, in degrees from straight up, as in the opening's film.
local LOBBY, FIRST, STEP = -58, 30, 18
Cars.STEP = STEP

-- The dial has a twin inside, over the doors: the outer one's own pieces, smaller and turned around, in
-- a brass rim.
local SMALL = 0.68
local function twin(elevator: Instance, height: number): (Rest, CFrame, { BasePart })
	local outer = CFrame.new(0, height + 12.37, 18.95)
	local hub = CFrame.new(0, height + 8.75, 21.97)
	local turned = hub * CFrame.Angles(0, math.pi, 0)
	local parts: { BasePart } = {}
	local function put(part: BasePart, name: string)
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Parent = elevator
		table.insert(parts, part)
	end
	local needle: Rest? = nil
	for _, name in { "DialFace", "DialMarks", "DialHub", "DialArrow" } do
		local source = elevator:WaitForChild(name) :: BasePart
		local offset = outer:ToObjectSpace(source.CFrame)
		local part = source:Clone()
		part.Size *= SMALL
		part.CFrame = turned * CFrame.new(offset.Position * SMALL) * offset.Rotation
		put(part, "Inner" .. name)
		if name == "DialArrow" then
			-- Kept as if it pointed straight up.
			local at = hub:ToObjectSpace(part.CFrame)
			local angle = math.atan2(at.X, at.Y)
			needle = { part = part, at = CFrame.Angles(0, 0, angle) * at }
		end
	end
	local function brass(size: Vector3, at: CFrame)
		local part = Instance.new("Part")
		part.Size = size * SMALL
		part.CFrame = hub * CFrame.new(at.Position * SMALL) * at.Rotation
		part.Color = rgb(188, 140, 68)
		part.Material = Enum.Material.Metal
		put(part, "InnerDialRim")
	end
	local PIECES, RADIUS = 18, 1.24
	for index = 1, PIECES do
		local at = CFrame.Angles(0, 0, math.pi * (index - 0.5) / PIECES) * CFrame.new(RADIUS, 0, 0)
		brass(Vector3.new(0.16, 2 * 1.32 * math.tan(math.pi / PIECES / 2) + 0.01, 0.2), at)
	end
	brass(Vector3.new(2.7, 0.16, 0.24), CFrame.new(0, -0.08, -0.02))
	assert(needle, "The dial has no needle")
	return needle, hub, parts
end

local function new(floor: Instance): Car
	local elevator = floor:WaitForChild("Elevator")
	local hubPart = elevator:WaitForChild("DialHub") :: BasePart
	local height = math.round(hubPart.Position.Y - 12.37)
	local arrow = elevator:WaitForChild("DialArrow") :: BasePart
	local hub = CFrame.new(hubPart.Position)
	local needle, innerHub, dial = twin(elevator, height)
	local car: Car = {
		floor = floor,
		height = height,
		doors = {},
		shut = 0,
		lamps = {},
		glass = {},
		power = 1,
		needle = { part = arrow, at = hub:ToObjectSpace(arrow.CFrame) },
		hub = hub,
		inner = needle,
		innerHub = innerHub,
		-- Every floor is straight below the last, forty studs apart.
		rest = if height > 0 then LOBBY else FIRST - STEP * height / 40,
		cabin = {},
		hanging = {},
		hook = CFrame.new(0, height + 9.9, 26),
	}
	local sides: { [string]: number } = { DoorLeft = 1, DoorRight = -1 }
	for name, side in sides do
		-- Saved open; each leaf slides 3.25 studs to meet the other in the middle.
		local model = elevator:WaitForChild(name) :: Model
		table.insert(car.doors, { model = model, open = model:GetPivot(), side = side })
	end
	for _, item in elevator:GetDescendants() do
		if item:IsA("Light") then
			table.insert(car.lamps, { light = item, full = item.Brightness })
		elseif item:IsA("BasePart") and (item.Name == "Crystal" or item.Name == "LampGlow") then
			table.insert(car.glass, { part = item, full = item.Color })
		end
	end
	-- Only the cabin behind the doors jolts, not the frame around them.
	for _, item in elevator:GetChildren() do
		if item:IsA("BasePart") and item.Position.Z > 21.7 and not table.find(dial, item) then
			local list = if item.Name == "Crystal" then car.hanging else car.cabin
			table.insert(list, { part = item, at = item.CFrame })
		end
	end
	return car
end

-- One and the same car for every script that asks.
local known: { [Instance]: Car } = {}
function Cars.get(floor: Instance): Car
	local car = known[floor] or new(floor)
	if not known[floor] then
		known[floor] = car
		Cars.setInner(car, car.rest)
	end
	return car
end

-- 0 is open, 1 is shut. The leaves can stand apart from each other.
function Cars.setDoors(car: Car, left: number, right: number?)
	car.shut = left
	for _, door in car.doors do
		local shut = if door.side < 0 and right then right else left
		door.model:PivotTo(door.open + Vector3.new(3.25 * door.side * shut, 0, 0))
	end
end

-- 1 is as bright as the car stands in the place, 0 is dark.
function Cars.setPower(car: Car, power: number)
	car.power = power
	for _, lamp in car.lamps do
		lamp.light.Brightness = lamp.full * power
	end
	for _, glass in car.glass do
		glass.part.Color = rgb(26, 18, 12):Lerp(glass.full, math.min(power, 1))
	end
end

-- The needle outside, in degrees from where it rests.
function Cars.setNeedle(car: Car, degrees: number)
	car.needle.part.CFrame = car.hub * CFrame.Angles(0, 0, math.rad(degrees)) * car.needle.at
end

-- The small needle inside, in degrees from straight up, clockwise as the player sees it.
function Cars.setInner(car: Car, degrees: number)
	car.inner.part.CFrame = car.innerHub * CFrame.Angles(0, 0, -math.rad(degrees)) * car.inner.at
end

-- Jolts the cabin `up` studs, and swings the chandelier's glass forward and to the side, in degrees.
function Cars.sway(car: Car, up: number, forward: number, side: number)
	local parts, places = {}, {}
	for _, item in car.cabin do
		table.insert(parts, item.part)
		table.insert(places, item.at + Vector3.new(0, up, 0))
	end
	local swing = car.hook * CFrame.Angles(math.rad(forward), 0, math.rad(side))
	for _, item in car.hanging do
		table.insert(parts, item.part)
		table.insert(places, swing * car.hook:ToObjectSpace(item.at) + Vector3.new(0, up, 0))
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- As it stands in the place.
function Cars.reset(car: Car)
	Cars.setPower(car, 1)
	Cars.setNeedle(car, 0)
	Cars.setInner(car, car.rest)
	Cars.sway(car, 0, 0, 0)
end

return Cars
