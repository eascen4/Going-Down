-- The walls around the Night Guard's arena: floor one's staff door over and over, on balconies that
-- climb into the dark, until the giant clock interrupts them. Put together from the modeled pieces in
-- ReplicatedStorage.NightGuardWalls. Each has its pivot on the floor line, at the front of the wall.
local Storage = game:GetService("ReplicatedStorage")
local GuardRoom = {}

local rgb = Color3.fromRGB
local SIDES, AWAY = 24, 186
local STOREYS, STOREY = 6, 24
-- How much darker each storey is than the one under it.
local FADE = { 1, 0.82, 0.62, 0.42, 0.26, 0.14 }
-- From this storey up the simpler pieces are enough.
local FAR = 3
local WIDE = 2 * AWAY * math.tan(math.pi / SIDES)
local DOORS = 3
local BAY = WIDE / DOORS
-- The one door that opens, in the Night Guard's ending: on this wall, on the floor, in the middle.
local OFFICE = 22
local GLOW, BULB, WARM = rgb(224, 164, 92), rgb(255, 200, 120), rgb(255, 190, 110)
local PIECES = {
	"BayNear",
	"BayFar",
	"BayNearThree",
	"BayFarThree",
	"BayBlank",
	"BalconyNear",
	"BalconyFar",
	"BalconyNearThree",
	"BalconyFarThree",
	"DoorLight",
	"LampArm",
	"LampBulb",
}
local WHITE, OUT = rgb(255, 255, 255), Color3.new()

-- What the walls need to know about the giant clock: its middle's height and its rim's radius.
export type Clock = { height: number, radius: number }

-- Builds the walls around `center`, and gives back a function that sets how lit they are, from 0 to 1,
-- and how many storeys from the floor up have their lights on, one that takes the office's closed door out
-- of its wall, and where that is.
function GuardRoom.new(
	parent: Instance,
	center: Vector3,
	clock: Clock
): ((number, number?) -> (), (boolean) -> (), CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "Walls"
	local glows: { { part: MeshPart | SurfaceAppearance, color: Color3, storey: number } } = {}
	local lights: { { light: PointLight, bright: number, storey: number } } = {}
	local pieces: { [string]: MeshPart } = {}
	local level, reached = 1, STOREYS
	local office: { MeshPart }, taken = {}, false
	local function shine(storey: number): number
		return level * math.clamp(reached - storey + 1, 0, 1)
	end
	-- At low graphics levels the light on a distant wall can linger for seconds. Take the
	-- wall itself to black with its lamps, including pieces still being built in the dark.
	local function glow(piece: MeshPart | SurfaceAppearance, color: Color3, storey: number)
		table.insert(glows, { part = piece, color = color, storey = storey })
		piece.Color = OUT:Lerp(color, shine(storey))
	end

	-- Puts down one piece, stretched to `width` studs if given, as dark as its storey.
	local function put(name: string, at: CFrame, storey: number, width: number?): MeshPart
		local piece = pieces[name]:Clone()
		if width then
			piece.Size = Vector3.new(width, piece.Size.Y, piece.Size.Z)
		end
		piece:PivotTo(at)
		local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			glow(surface, OUT:Lerp(WHITE, 0.59 * FADE[storey]), storey)
		end
		piece.Parent = folder
		return piece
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

	local function build()
		local templates = Storage:WaitForChild("NightGuardWalls")
		for _, name in PIECES do
			pieces[name] = templates:WaitForChild(name) :: MeshPart
		end
		local random = Random.new(545)
		for side = 0, SIDES - 1 do
			-- One flat stretch of wall: X runs along it, and Z points back into the room.
			local wall = CFrame.new(center)
				* CFrame.Angles(0, side * 2 * math.pi / SIDES, 0)
				* CFrame.new(0, 0, -AWAY)
			local front = side <= 1 or side == SIDES - 1
			for storey = 1, STOREYS do
				local floor, fade = (storey - 1) * STOREY, FADE[storey]
				local kind = if storey < FAR then "Near" else "Far"

				local open: { boolean }, all = {}, true
				for index = 1, DOORS do
					local at = wall * CFrame.new((index - (DOORS + 1) / 2) * BAY, floor, 0)
					local lit = random:NextNumber() < 0.6
					open[index] = not front
						or math.abs(at.X - center.X) >= covered(floor, floor + 14) + 5
					all = all and open[index]
					if open[index] and lit then
						local light = put("DoorLight", at, storey)
						glow(light, OUT:Lerp(GLOW, fade), storey)
						if side == OFFICE and storey == 1 and index == 2 then
							table.insert(office, light)
						end
					end
				end
				if side == OFFICE and storey == 1 then
					all = false
				end
				if all then
					put(`Bay{kind}Three`, wall * CFrame.new(0, floor, 0), storey, WIDE)
				else
					for index = 1, DOORS do
						local at = wall * CFrame.new((index - (DOORS + 1) / 2) * BAY, floor, 0)
						local bay =
							put(if open[index] then `Bay{kind}` else "BayBlank", at, storey, BAY)
						if side == OFFICE and storey == 1 and index == 2 then
							table.insert(office, bay)
						end
					end
				end

				if storey > 1 then
					local half = covered(floor - 1, floor + 4.5)
					for _, stretch in stretches(wall, front, half) do
						local from, long = stretch[1], stretch[2] - stretch[1]
						if long > WIDE - 0.01 then
							put(`Balcony{kind}Three`, wall * CFrame.new(0, floor, 0), storey, WIDE)
						elseif long >= 1 then
							-- What the clock leaves of it, in pieces close to their own width.
							local count = math.max(1, math.round(long / BAY))
							for index = 1, count do
								local x = from + long * (index - 0.5) / count
								local at = wall * CFrame.new(x, floor, 0)
								put(`Balcony{kind}`, at, storey, long / count)
							end
						end
					end
				end

				-- A lamp between two doors, on every other stretch.
				if storey <= 4 and (side + storey) % 2 == 0 then
					local at = wall * CFrame.new(BAY / 2, floor, 0)
					if
						not front
						or math.abs(at.X - center.X) > covered(floor + 14, floor + 20) + 5
					then
						put("LampArm", at, storey)
						local bulb = put("LampBulb", at, storey)
						glow(bulb, BULB, storey)
						local light = Instance.new("PointLight")
						local bright = 0.5 * fade
						light.Color, light.Range, light.Brightness =
							WARM, 32, bright * shine(storey)
						light.Parent = bulb
						table.insert(lights, { light = light, bright = bright, storey = storey })
					end
				end
			end
			-- A piece at a time, so the game never stutters.
			task.wait()
		end
	end
	folder.Parent = parent
	task.spawn(build)

	local function light(value: number, storeys: number?)
		if level == value and reached == (storeys or STOREYS) then
			return
		end
		level, reached = value, storeys or STOREYS
		for _, item in glows do
			item.part.Color = OUT:Lerp(item.color, shine(item.storey))
		end
		for _, item in lights do
			item.light.Brightness = item.bright * shine(item.storey)
		end
	end
	local function take(on: boolean)
		if on ~= taken then
			taken = on
			for _, piece in office do
				piece.Parent = if on then nil else folder
			end
		end
	end
	local at = CFrame.new(center)
		* CFrame.Angles(0, OFFICE * 2 * math.pi / SIDES, 0)
		* CFrame.new(0, 0, -AWAY)
	return light, take, at
end

return GuardRoom
