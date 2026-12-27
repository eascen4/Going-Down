-- The walls around the Night Guard's arena: floor one's staff door over and over, on balconies that
-- climb into the dark, until the giant clock interrupts them. Plain parts for now, without shadows.
local GuardRoom = {}

local rgb = Color3.fromRGB
local SIDES, AWAY = 24, 186
local STOREYS, STOREY = 6, 24
-- How much darker each storey is than the one under it.
local FADE = { 1, 0.82, 0.62, 0.42, 0.26, 0.14 }
local WIDE = 2 * AWAY * math.tan(math.pi / SIDES)
local DOORS, POSTS = 3, 6
local DEEP = 7 -- the balconies
-- A staff door is this much bigger than floor one's, so it can be read from the arena.
local DOOR = Vector3.new(7.4, 13.2, 0.6)

local TEAL, PLASTER, WOOD, FRAME =
	rgb(66, 96, 88), rgb(138, 122, 101), rgb(74, 50, 34), rgb(72, 56, 42)
local LEAF, EDGE, PLATE, BRASS =
	rgb(98, 116, 102), rgb(112, 130, 114), rgb(150, 132, 96), rgb(188, 140, 68)
local SIGN, RED, SLAB, IRON = rgb(236, 228, 206), rgb(140, 26, 20), rgb(60, 58, 54), rgb(70, 60, 50)
local GLOW, BULB, WARM = rgb(224, 164, 92), rgb(255, 200, 120), rgb(255, 190, 110)
local OUT = rgb(5, 4, 3)

-- What the walls need to know about the giant clock: its middle's height and its rim's radius.
export type Clock = { height: number, radius: number }

-- Builds the walls around `center`, and gives back a function that sets how lit they are, from 0 to 1,
-- and how many storeys from the floor up have their lights on.
function GuardRoom.new(parent: Instance, center: Vector3, clock: Clock): (number, number?) -> ()
	local folder = Instance.new("Folder")
	folder.Name = "Walls"
	local glows: { { part: BasePart, color: Color3, storey: number } } = {}
	local lights: { { light: PointLight, bright: number, storey: number } } = {}
	local level, reached = 1, STOREYS
	local function shine(storey: number): number
		return level * math.clamp(reached - storey + 1, 0, 1)
	end

	local function part(
		name: string,
		at: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material?
	): Part
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Size = size
		piece.CFrame = at
		piece.Color = color
		piece.Material = material or Enum.Material.SmoothPlastic
		piece.Anchored, piece.CastShadow = true, false
		piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
		piece.Parent = folder
		return piece
	end
	local function glow(piece: Part, storey: number)
		piece.Material = Enum.Material.Neon
		table.insert(glows, { part = piece, color = piece.Color, storey = storey })
		piece.Color = OUT:Lerp(piece.Color, shine(storey))
	end

	-- The clock covers this much to each side of its middle, between two heights.
	local function covered(low: number, high: number): number
		local nearest = math.clamp(clock.height, low, high) - clock.height
		return math.sqrt(math.max(clock.radius ^ 2 - nearest ^ 2, 0))
	end
	-- What is left of a stretch of balcony once the clock has its place.
	local function stretches(wall: CFrame, front: boolean, half: number): { { number } }
		if not front or half == 0 then
			return { { -WIDE / 2, WIDE / 2 } }
		end
		-- Across the room, `along` studs of wall are this many, and the wall's middle is here.
		local across, middle = wall.RightVector.X, wall.X - center.X
		local left, right = (-half - middle) / across, (half - middle) / across
		local found = {}
		if left > -WIDE / 2 then
			table.insert(found, { -WIDE / 2, math.min(left, WIDE / 2) })
		end
		if right < WIDE / 2 then
			table.insert(found, { math.max(right, -WIDE / 2), WIDE / 2 })
		end
		return found
	end

	local function door(at: CFrame, storey: number, lit: boolean)
		local fade = FADE[storey]
		local function tint(color: Color3): Color3
			return OUT:Lerp(color, fade)
		end
		local w, h = DOOR.X, DOOR.Y
		part(
			"Frame",
			at * CFrame.new(0, h / 2 + 0.35, 0.6),
			Vector3.new(w + 1.5, h + 0.8, 0.8),
			tint(FRAME),
			Enum.Material.Wood
		)
		part(
			"Door",
			at * CFrame.new(0, h / 2, 1),
			Vector3.new(w, h, 0.6),
			tint(LEAF),
			Enum.Material.Metal
		)
		part("DoorSign", at * CFrame.new(0, h * 0.77, 1.4), Vector3.new(4.6, 1.35, 0.1), tint(SIGN))
		if storey <= 3 then
			part(
				"SignRim",
				at * CFrame.new(0, h * 0.77, 1.35),
				Vector3.new(4.9, 1.65, 0.1),
				tint(RED)
			)
			part(
				"Panel",
				at * CFrame.new(0, h * 0.36, 1.32),
				Vector3.new(5.8, 3.5, 0.12),
				tint(EDGE)
			)
			part("Panel", at * CFrame.new(0, h * 0.74, 1.3), Vector3.new(5.8, 5.2, 0.1), tint(EDGE))
			part(
				"KickPlate",
				at * CFrame.new(0, 1.35, 1.32),
				Vector3.new(6.8, 2.1, 0.12),
				tint(PLATE),
				Enum.Material.DiamondPlate
			)
			part(
				"Knob",
				at * CFrame.new(3.2, h * 0.48, 1.7),
				Vector3.new(0.7, 0.7, 0.8),
				tint(BRASS)
			)
		end
		if lit then
			local strip = part(
				"LightUnderDoor",
				at * CFrame.new(0, 0.2, 1.25),
				Vector3.new(w - 0.2, 0.4, 0.5),
				tint(GLOW)
			)
			glow(strip, storey)
		end
	end

	local function build()
		local random = Random.new(545)
		for side = 0, SIDES - 1 do
			-- One flat stretch of wall: X runs along it, and Z points back into the room.
			local wall = CFrame.new(center)
				* CFrame.Angles(0, side * 2 * math.pi / SIDES, 0)
				* CFrame.new(0, 0, -AWAY)
			local front = side <= 1 or side == SIDES - 1
			for storey = 1, STOREYS do
				local floor, fade = (storey - 1) * STOREY, FADE[storey]
				local function tint(color: Color3): Color3
					return OUT:Lerp(color, fade)
				end
				local full = WIDE + 0.4
				part(
					"LowerWall",
					wall * CFrame.new(0, floor + 4, 0),
					Vector3.new(full, 8, 1),
					tint(TEAL),
					Enum.Material.Plaster
				)
				part(
					"UpperWall",
					wall * CFrame.new(0, floor + 16, 0),
					Vector3.new(full, 16, 1),
					tint(PLASTER),
					Enum.Material.Plaster
				)
				part(
					"Rail",
					wall * CFrame.new(0, floor + 8, 0.6),
					Vector3.new(full, 0.7, 0.8),
					tint(WOOD),
					Enum.Material.Wood
				)

				if storey > 1 then
					local half = covered(floor - 1, floor + 4.5)
					for _, stretch in stretches(wall, front, half) do
						local from, to = stretch[1], stretch[2]
						local long, middle = to - from, (from + to) / 2
						if long < 1 then
							continue
						end
						part(
							"Balcony",
							wall * CFrame.new(middle, floor - 0.6, DEEP / 2),
							Vector3.new(long + 0.8, 1.2, DEEP),
							tint(SLAB),
							Enum.Material.Concrete
						)
						part(
							"Handrail",
							wall * CFrame.new(middle, floor + 4, DEEP - 0.6),
							Vector3.new(long + 0.6, 0.35, 0.35),
							tint(BRASS),
							Enum.Material.Metal
						)
						local gaps = math.max(1, math.round(POSTS * long / WIDE))
						for post = 0, gaps do
							part(
								"Post",
								wall * CFrame.new(from + long * post / gaps, floor + 2, DEEP - 0.6),
								Vector3.new(0.3, 4, 0.3),
								tint(IRON),
								Enum.Material.Metal
							)
						end
					end
				end

				for index = 1, DOORS do
					local at = wall * CFrame.new((index - (DOORS + 1) / 2) * WIDE / DOORS, floor, 0)
					local lit = random:NextNumber() < 0.6
					if front and math.abs(at.X - center.X) < covered(floor, floor + 14) + 5 then
						continue
					end
					door(at, storey, lit)
				end

				-- A lamp between two doors, on every other stretch.
				if storey <= 4 and (side + storey) % 2 == 0 then
					local at = wall * CFrame.new(WIDE / DOORS / 2, floor + 17, 2.2)
					if
						not front
						or math.abs(at.X - center.X) > covered(floor + 14, floor + 20) + 5
					then
						part(
							"LampArm",
							at * CFrame.new(0, 0, -0.9),
							Vector3.new(0.4, 0.4, 1.8),
							tint(BRASS),
							Enum.Material.Metal
						)
						local bulb = part("Lamp", at, Vector3.new(1.7, 1.7, 1.7), BULB)
						bulb.Shape = Enum.PartType.Ball
						glow(bulb, storey)
						local light = Instance.new("PointLight")
						light.Color, light.Range, light.Brightness =
							WARM, 40, 1.6 * fade * shine(storey)
						light.Parent = bulb
						table.insert(
							lights,
							{ light = light, bright = 1.6 * fade, storey = storey }
						)
					end
				end
			end
			-- A piece at a time, so the game never stutters.
			task.wait()
		end
	end
	folder.Parent = parent
	task.spawn(build)

	return function(value: number, storeys: number?)
		level, reached = value, storeys or STOREYS
		for _, item in glows do
			item.part.Color = OUT:Lerp(item.color, shine(item.storey))
		end
		for _, item in lights do
			item.light.Brightness = item.bright * shine(item.storey)
		end
	end
end

return GuardRoom
