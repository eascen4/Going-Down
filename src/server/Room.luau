local lighting = game:GetService("Lighting")
local v = Vector3.new
local rgb = Color3.fromRGB
local green = rgb(42, 74, 63)
local cream = rgb(225, 207, 167)
local wood = rgb(102, 57, 38)
local dark = rgb(44, 32, 29)
local brass = rgb(194, 145, 75)
local metal = rgb(103, 108, 107)
local slate = rgb(81, 92, 99)
local glow = rgb(222, 158, 80)
local depth = 32

local function model(name: string, parent: Instance)
	local group = Instance.new("Model")
	group.Name = name
	group.Parent = parent
	return group
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3
)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Position = position
	p.Color = color
	p.Parent = parent
	return p
end

local function lamp(
	parent: Instance,
	pos: Vector3,
	width: number,
	range: number,
	brightness: number
)
	block(parent, "Housing", v(width + 0.35, 0.26, 1.1), pos + v(0, 0.22, 0), dark)
	local bulb = block(parent, "Lamp", v(width, 0.24, 0.85), pos, glow)
	bulb.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 212, 157)
	light.Range = range
	light.Brightness = brightness
	light.Parent = bulb
end

local function room(name: string, y: number)
	local group = model(name, workspace)
	local function wall(x: number, z: number, w: number, d: number)
		block(group, "Panel", v(w, 4.6, d), v(x, y + 2.3, z), green)
		block(group, "Plaster", v(w, 9.4, d), v(x, y + 9.3, z), cream)
		for _, h in { 0.25, 4.6, 13.65 } do
			block(
				group,
				"Trim",
				v(w + 0.2, 0.32, d + 0.2),
				v(x, y + h, if z == -12.5 then z + 0.12 else z),
				dark
			)
		end
	end
	block(group, "Floor", v(36, 1, 30), v(0, y - 0.5, 3), slate)
	block(group, "Ceiling", v(36, 1, 30), v(0, y + 14.5, 3), rgb(159, 146, 122))
	wall(0, 18.5, 36, 1)
	for _, side in { -1, 1 } do
		wall(side * 18.5, 3, 1, 32)
		wall(side * 11, -12.5, 14, 1)
		for _, z in { -3, 10 } do
			lamp(group, v(side * 17.4, y + 9, z), 1, 9, 0.15)
		end
		for i, color in { dark, brass, wood } do
			local x = 4.25 + (3 - i) * 0.5
			local h = 10.3 + (3 - i) * 0.48
			block(group, "Jamb", v(0.5, h, 1), v(side * x, y + h / 2, -11.65), color)
			block(group, "Step", v(x, 0.48, 1), v(side * x / 2, y + h, -11.65), color)
		end
	end
	block(group, "Header", v(8, 4, 1), v(0, y + 12, -12.5), green)
	block(group, "Lintel", v(7.8, 1.65, 0.4), v(0, y + 12.55, -11.65), dark)
	block(group, "Threshold", v(8, 0.06, 1), v(0, y, -11.8), brass)
	lamp(group, v(0, y + 10, -10.8), 6, 13, 0.35)
	lamp(group, v(0, y + 13.55, 6), 4, 20, 0.1)
	return group
end

lighting.ClockTime = 0
lighting.GlobalShadows = true
lighting.Brightness = 0
lighting.Ambient = rgb(81, 84, 94)
lighting.OutdoorAmbient = lighting.Ambient
local lobby = room("Lobby", 0)
room("FloorTwo", -depth)
local spawnPad = Instance.new("SpawnLocation")
spawnPad.Anchored = true
spawnPad.Size = v(5, 1, 5)
spawnPad.Position = v(0, -0.5, 7)
spawnPad.Transparency = 1
spawnPad.Duration = 0
spawnPad.Parent = lobby

local windows = model("Windows", lobby)
for _, x in { -11, 0, 11 } do
	block(windows, "Frame", v(8, 6.5, 0.32), v(x, 8.5, 17.8), dark)
	for _, dx in { -1.9, 1.9 } do
		for _, dy in { -1.5, 1.5 } do
			block(windows, "Glass", v(3.6, 2.8, 0.12), v(x + dx, 8.5 + dy, 17.6), rgb(39, 58, 83))
		end
	end
	block(windows, "Sill", v(8.6, 0.24, 0.75), v(x, 5.2, 17.6), wood)
end
for _, x in { -5.5, 5.5 } do
	lamp(windows, v(x, 9, 17.5), 1, 9, 0.16)
end
local runner = block(lobby, "Runner", v(7, 0.04, 26), v(0, 0.021, 1), rgb(99, 42, 37))
runner.CanCollide = false
for _, x in { -3.15, 3.15 } do
	block(lobby, "Edging", v(0.1, 0.02, 26), v(x, 0.045, 1), brass).CanCollide = false
end
block(lobby, "Indicator", v(1, 2.1, 0.25), v(6.25, 4.4, -11.8), dark)
block(lobby, "Bezel", v(0.7, 0.7, 0.15), v(6.25, 4.4, -11.6), brass)
block(lobby, "Lens", v(0.45, 0.45, 0.12), v(6.25, 4.4, -11.5), glow).Material = Enum.Material.Neon

local desk = model("Reception", lobby)
block(desk, "Counter", v(9, 3.5, 3), v(-12, 1.75, -4), wood)
block(desk, "Top", v(9.6, 0.35, 3.5), v(-12, 3.65, -4), dark)
for x = -15, -9, 3 do
	block(desk, "Inset", v(2.65, 2.5, 0.1), v(x, 1.75, -2.46), dark)
	block(desk, "Panel", v(2.45, 2.3, 0.1), v(x, 1.75, -2.4), wood)
end
block(desk, "Stand", v(0.2, 1.5, 0.2), v(-10, 4.5, -4), brass)
block(desk, "Foot", v(1, 0.15, 0.8), v(-10, 3.9, -4), brass)
lamp(desk, v(-10, 5.2, -4), 1.5, 9, 0.26)
local mail = model("Mail slots", lobby)
block(mail, "Case", v(9, 5.4, 1), v(-12, 6.6, -11.4), wood)
for x = -15, -9, 2 do
	for y = 5, 8 do
		block(mail, "Slot", v(1.8, 0.78, 0.12), v(x, y, -10.85), dark)
		block(mail, "Label", v(0.6, 0.16, 0.14), v(x, y - 0.3, -10.77), brass)
	end
end
lamp(mail, v(-12, 9.55, -11.35), 3, 9, 0.13)

local machine = model("Vending machine", lobby)
local red = rgb(152, 52, 38)
block(machine, "Cabinet", v(7, 9, 4), v(11, 4.5, -9), red)
block(machine, "Display", v(5.9, 4, 0.25), v(11, 6, -7), dark)
for _, y in { 4.35, 6.05 } do
	block(machine, "Shelf", v(5.6, 0.14, 0.5), v(11, y, -6.75), metal)
	for i, color in { red, cream, green, brass, red } do
		block(machine, "Can", v(0.72, 1.1, 0.45), v(8 + i, y + 0.63, -6.73), color)
	end
end
lamp(machine, v(11, 8.1, -6.5), 5.6, 13, 0.29)
block(machine, "Slot", v(4, 1, 0.4), v(11, 2.5, -7), dark)
block(machine, "Tray", v(4, 0.16, 0.8), v(11, 1.94, -6.8), metal)
local bench = model("Bench", lobby)
block(bench, "Seat", v(3, 0.5, 6), v(16, 1.7, 3), wood)
block(bench, "Back", v(0.4, 2, 6), v(17.3, 3, 3), wood)
for _, z in { 0.6, 5.4 } do
	block(bench, "Leg", v(2.6, 1.5, 0.5), v(16, 0.75, z), dark)
end

local car = model("Elevator", workspace)
local deck = block(car, "Deck", v(8, 1, 9), v(0, -0.5, -16.5), dark)
car.PrimaryPart = deck
block(car, "Back", v(8, 10, 1), v(0, 5, -21), wood)
block(car, "Roof", v(8, 1, 9), v(0, 10.5, -16.5), dark)
lamp(car, v(0, 9.55, -16.5), 5, 14, 0.38)
block(car, "Panel", v(1.6, 3, 0.25), v(0, 4, -20.35), dark)
local button = block(car, "Button", v(1, 1, 0.4), v(0, 4, -20.15), glow)
button.Material = Enum.Material.Neon
local doors = {}
for _, side in { -1, 1 } do
	block(car, "Wall", v(1, 10, 8), v(side * 4.5, 5, -17), wood)
	block(car, "Rail", v(0.22, 0.22, 7), v(side * 3.8, 3, -17), brass)
	block(car, "Trim", v(0.18, 10, 0.18), v(side * 3.83, 5, -20.3), brass)
	local door = block(car, "Door", v(4, 9.95, 0.36), v(side * 5.25, 5, -12.35), metal)
	door.Material = Enum.Material.Metal
	door.CanCollide = false
	doors[side] = door
end

local origin = car:GetPivot()
local function move(progress: number, closed: number)
	car:PivotTo(origin - v(0, depth * progress, 0))
	for side, door in doors do
		door.Position = v(side * (5.25 - 3.25 * closed), 5 - depth * progress, -12.35)
	end
end
local function arrive()
	spawnPad.Position -= v(0, depth, 0)
end
local function coinDrop()
	local coin = block(lobby, "Coin", v(0.3, 1, 1), v(11, 2.5, -6.4), rgb(255, 205, 55))
	coin.Shape = Enum.PartType.Cylinder
	coin.Orientation = v(0, 0, 90)
	coin.Material = Enum.Material.SmoothPlastic
	coin.CanCollide = false
	return coin
end
return {
	button = button,
	move = move,
	arrive = arrive,
	depth = depth,
	coinDrop = coinDrop,
	lobby = lobby,
	rideStart = CFrame.lookAt(v(0, 3.5, -17), v(0, 3.5, -12)),
}
