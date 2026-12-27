-- Things that are only there during a cutscene: lamps of its own, the light of passing floors, and the
-- open hatch with the big nut that the player repairs.
local Storage = game:GetService("ReplicatedStorage")
local rgb = Color3.fromRGB

local ScenePieces = {}

-- Only the camera watching this film gets the softer highlights. Let the room's own
-- light show through as control returns, or remove the effect under black.
function ScenePieces.grade()
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "FilmLight"
	effect.Parent = workspace.CurrentCamera
	return function(amount: number)
		effect.Contrast = -0.12 * amount
		effect.Brightness = -0.055 * amount
		effect.Saturation = -0.22 * amount
		effect.TintColor = Color3.new(1, 1, 1):Lerp(rgb(190, 192, 198), amount)
		if amount == 0 then
			effect:Destroy()
		end
	end
end

-- One of the props that scripts/scene-props.luau puts into the place. A scene goes on without it.
function ScenePieces.prop(name: string): Model
	local props = Storage:FindFirstChild("SceneProps")
	local prop = props and props:FindFirstChild(name)
	if prop and prop:IsA("Model") then
		return prop:Clone()
	end
	warn(`{name} is missing: run scripts/scene-props.luau in this place`)
	return Instance.new("Model")
end

-- An unseen spot that holds a light. With `to` it is a spotlight aimed there.
function ScenePieces.lamp(
	parent: Instance,
	at: Vector3,
	color: Color3,
	range: number,
	to: Vector3?,
	angle: number?
): Light
	local part = Instance.new("Part")
	part.Name = "SceneLamp"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame = if to then CFrame.lookAt(at, to) else CFrame.new(at)
	part.Parent = parent
	local light: Light
	if to then
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = angle or 90
		spot.Range = range
		light = spot
	else
		local point = Instance.new("PointLight")
		point.Range = range
		light = point
	end
	light.Color = color
	light.Brightness = 0
	light.Parent = part
	return light
end

-- The light of passing floors in the crack between the doors. `at` runs from 0 at the bottom to 1 at
-- the top and starts again; the car goes down, so it goes up. `bright` is 1 at full strength.
export type Passing = { set: (at: number, bright: number) -> (), destroy: () -> () }
function ScenePieces.passing(parent: Instance, height: number, glow: number): Passing
	local strip = Instance.new("Part")
	strip.Name = "PassingLight"
	strip.Size = Vector3.new(0.035, 4.5, 0.04)
	strip.Material = Enum.Material.Neon
	strip.Color = rgb(255, 214, 150)
	strip.Anchored = true
	strip.CanCollide, strip.CanTouch, strip.CanQuery, strip.CastShadow = false, false, false, false
	strip.Transparency = 1
	strip.Parent = parent
	local light = ScenePieces.lamp(parent, Vector3.zero, rgb(255, 200, 140), 9)
	local source = light.Parent :: BasePart
	return {
		set = function(at, bright)
			local up = height - 2 + at % 1 * 13
			strip.Position = Vector3.new(0, up, 21.52)
			strip.Transparency = 1 - 0.75 * math.min(bright, 1)
			source.Position = Vector3.new(0, up, 21.8)
			light.Brightness = glow * bright
		end,
		destroy = function()
			strip:Destroy()
			source:Destroy()
		end,
	}
end

-- What the player works on: an open hatch under the floor buttons with a pipe and one big nut. It
-- stands on the wall's face, so the wall needs no hole.
export type Hatch = { set: (up: number, nut: number) -> (), destroy: () -> () }
function ScenePieces.hatch(parent: Instance, height: number): Hatch
	local model = Instance.new("Model")
	model.Name = "ServiceHatch"
	local places: { { part: BasePart, at: CFrame, turns: boolean? } } = {}
	local metal, wood, dark = Enum.Material.Metal, Enum.Material.Wood, rgb(58, 54, 49)
	local brass = rgb(188, 140, 68)
	local function block(size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Size = size
		part.Color = color
		part.Material = material
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Parent = model
		table.insert(places, { part = part, at = at + Vector3.new(0, height, 0) })
		return part
	end
	-- A round bar along X, Y or Z.
	local function bar(size: Vector3, at: Vector3, color: Color3, axis: string)
		local along = if axis == "X" then size.X elseif axis == "Y" then size.Y else size.Z
		local wide = if axis == "X" then size.Y else size.X
		local turn = if axis == "X"
			then CFrame.identity
			elseif axis == "Y" then CFrame.Angles(0, 0, math.pi / 2)
			else CFrame.Angles(0, math.pi / 2, 0)
		local part = block(Vector3.new(along, wide, wide), CFrame.new(at) * turn, color, metal)
		part.Shape = Enum.PartType.Cylinder
	end
	local y, z = 1.6, 22.75
	block(
		Vector3.new(0.03, 2.1, 1.5),
		CFrame.new(-4.372, y, z),
		rgb(20, 17, 15),
		Enum.Material.SmoothPlastic
	)
	for _, side in { -1, 1 } do
		block(Vector3.new(0.2, 0.13, 1.76), CFrame.new(-4.29, y + 1.08 * side, z), brass, metal)
		block(Vector3.new(0.2, 2.03, 0.13), CFrame.new(-4.29, y, z + 0.815 * side), brass, metal)
		for _, up in { -1.08, 1.08 } do
			local at = Vector3.new(-4.18, y + up, z + 0.815 * side)
			bar(Vector3.new(0.05, 0.1, 0.1), at, rgb(118, 82, 38), "X")
		end
	end
	bar(Vector3.new(0.09, 2, 0.09), Vector3.new(-4.3, y, z - 0.55), rgb(122, 47, 34), "Y")
	bar(Vector3.new(0.07, 2, 0.07), Vector3.new(-4.32, y, z - 0.4), rgb(138, 122, 74), "Y")
	-- The pipe comes up out of the floor, bends, and ends in the nut.
	local rust = rgb(122, 74, 48)
	bar(Vector3.new(0.42, 1.5, 0.42), Vector3.new(-3.72, 0.72, 23.42), rust, "Y")
	block(Vector3.new(0.5, 0.5, 0.5), CFrame.new(-3.72, 1.45, 23.42), rgb(138, 86, 54), metal)
	bar(Vector3.new(0.42, 0.42, 0.5), Vector3.new(-3.72, 1.45, 23.12), rust, "Z")
	bar(Vector3.new(0.6, 0.14, 0.6), Vector3.new(-3.72, 0.62, 23.42), rgb(74, 70, 64), "Y")
	block(Vector3.new(0.66, 0.2, 0.24), CFrame.new(-4.1, 0.95, 23.42), dark, metal)
	local bulb = block(
		Vector3.new(0.18, 0.22, 0.22),
		CFrame.new(-4.2, 2.42, z + 0.1),
		rgb(232, 184, 120),
		Enum.Material.Neon
	)
	local glow = Instance.new("PointLight")
	glow.Color = rgb(255, 194, 122)
	glow.Brightness = 0.5
	glow.Range = 5
	glow.Parent = bulb
	block(Vector3.new(0.24, 0.14, 0.32), CFrame.new(-4.22, 2.58, z + 0.1), dark, metal)
	-- Its cover leans on the back wall.
	local cover = CFrame.new(2.6, 1.17, 29.6) * CFrame.Angles(0, math.rad(90), 0)
	cover *= CFrame.Angles(0, 0, math.rad(-8))
	block(Vector3.new(0.1, 2.2, 1.6), cover, rgb(108, 58, 36), wood)
	block(Vector3.new(0.08, 0.14, 0.5), cover * CFrame.new(0.08, 0.3, 0), brass, metal)

	-- The nut: three blocks, a third of a half turn apart, make its six sides.
	local center = CFrame.new(-3.72, height + 1.45, z)
	local turning: { { part: BasePart, at: CFrame } } = {}
	for index = 0, 2 do
		local part = block(Vector3.new(0.53, 0.918, 0.46), center, rgb(143, 106, 52), metal)
		table.remove(places)
		table.insert(turning, { part = part, at = CFrame.Angles(0, 0, math.pi / 3 * index) })
	end
	local collar = block(Vector3.new(0.12, 0.8, 0.8), center, rgb(199, 154, 82), metal)
	collar.Shape = Enum.PartType.Cylinder
	table.remove(places)
	table.insert(turning, {
		part = collar,
		at = CFrame.new(0, 0, -0.27) * CFrame.Angles(0, math.pi / 2, 0),
	})

	local function set(up: number, nut: number)
		local rise = Vector3.new(0, up, 0)
		for _, item in places do
			item.part.CFrame = item.at + rise
		end
		for _, item in turning do
			item.part.CFrame = (center + rise) * CFrame.Angles(0, 0, math.rad(nut)) * item.at
		end
	end
	set(0, 0)
	model.Parent = parent
	return {
		set = set,
		destroy = function()
			model:Destroy()
		end,
	}
end

return ScenePieces
