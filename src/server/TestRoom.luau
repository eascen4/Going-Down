-- A plain gray room that stands in for floor two in Studio tests until the real one is built.
-- `arrive` is where the player lands: outside a dark opening where the elevator will be.
type Spot = { read x: number, read y: number, read z: number }

return function(arrive: Spot)
	local room = Instance.new("Model")
	room.Name = "TestRoom"
	-- The floor's surface is 3 studs below the player's middle.
	local base = CFrame.new(arrive.x, arrive.y - 3, arrive.z - 15)
	local function wall(x: number, y: number, z: number, w: number, h: number, d: number): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = Vector3.new(w, h, d)
		part.CFrame = base * CFrame.new(x, y, z)
		part.Color = Color3.fromRGB(110, 112, 115)
		part.Material = Enum.Material.Concrete
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Parent = room
		return part
	end
	wall(0, -0.5, 5, 32, 1, 52)
	wall(0, 14.5, 5, 32, 1, 52)
	wall(-15.5, 7, 5, 1, 14, 52)
	wall(15.5, 7, 5, 1, 14, 52)
	wall(0, 7, -20.5, 32, 14, 1)
	-- The elevator's opening, 7 wide and 9 high, and the dark space behind it.
	wall(-9.5, 7, 20.5, 12, 14, 1)
	wall(9.5, 7, 20.5, 12, 14, 1)
	wall(0, 11.5, 20.5, 7, 5, 1)
	wall(0, 7, 30.5, 32, 14, 1)
	-- Something to walk toward, where the crank might stand.
	local block = wall(0, 2, -12, 6, 4, 4)
	block.Color = Color3.fromRGB(70, 82, 78)
	local lamp = wall(0, 13.6, -4, 3, 0.4, 3)
	lamp.Material = Enum.Material.Neon
	lamp.Color = Color3.fromRGB(255, 214, 150)
	local light = Instance.new("PointLight")
	light.Color = lamp.Color
	light.Range = 45
	light.Brightness = 1.5
	light.Parent = lamp
	room.Parent = workspace
end
