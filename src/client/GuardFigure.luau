-- The Night Guard's body: the model from Blender, posed joint by joint by a script every frame.
local Storage = game:GetService("ReplicatedStorage")
local GuardJoints = require(script.Parent:WaitForChild("GuardJoints"))
local turn = GuardJoints.turn

export type Pose = {
	-- Where he floats, and which way he faces.
	at: CFrame,
	-- His speed in his own directions, in studs a second.
	drift: Vector3,
	-- 1 while he points his light.
	aiming: number,
	-- 1 while he bends down to the floor.
	bending: number,
	-- Where his left wrist is, and from 0 to 1 how much it is there instead of hanging.
	hand: Vector3,
	reaching: number,
	-- How far his left hand has closed over the punch clock.
	closing: number,
	-- Where his right hand lifts the flashlight to in a scene, to shine it at what he looks at.
	lamp: Vector3?,
	-- How far his head lies to one side, in radians.
	tilt: number,
	-- How far his head is turned from his body, instead of watching.
	head: number?,
	-- What he looks at.
	watching: Vector3,
	clock: number,
}

local GuardFigure = {}

local UPPER, LOWER = 4.7, 5.4
local HIPS = 6.4
local DOWN = Vector3.new(0, -1, 0)
local FINGERS = { "Index", "Middle", "Ring", "Little" }
-- How his left hand lies on top of the punch clock, seen from the way he faces.
local OVER = turn(math.rad(42), 0, 0)
	* GuardJoints.convert(
		CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.xAxis, Vector3.yAxis)
	)

-- This rotation, turned the shortest way until what hangs from it points along `along`.
local function swing(from: CFrame, along: Vector3): CFrame
	local rotation = from.Rotation
	return CFrame.fromRotationBetweenVectors(rotation * DOWN, along.Unit) * rotation
end
-- Where the elbow goes when the arm runs from the shoulder to this wrist, bending toward `out`.
local function elbowFor(shoulder: Vector3, wrist: Vector3, out: Vector3): Vector3
	local along = wrist - shoulder
	local reach = math.clamp(along.Magnitude, 1, UPPER + LOWER - 0.05)
	local straight = along.Unit
	local before = (UPPER ^ 2 - LOWER ^ 2 + reach ^ 2) / (2 * reach)
	local aside = (out - straight * out:Dot(straight)).Unit
	return shoulder + straight * before + aside * math.sqrt(math.max(UPPER ^ 2 - before ^ 2, 0))
end

-- Something loose that hangs: it lags behind, swings past and settles.
type Loose = { angle: Vector3, speed: Vector3 }
local function settle(loose: Loose, wish: Vector3, stiff: number, damp: number, dt: number)
	local steps = math.max(1, math.ceil(dt * 90))
	local slice = dt / steps
	for _ = 1, steps do
		loose.speed += ((wish - loose.angle) * stiff - loose.speed * damp) * slice
		loose.angle += loose.speed * slice
	end
end
local function loose(): Loose
	return { angle = Vector3.zero, speed = Vector3.zero }
end

function GuardFigure.new(parent: Instance)
	local template = Storage:WaitForChild("NightGuardFigure") :: Model
	local model = template:Clone()
	model.Name = "NightGuard"

	-- Every joint, and where its piece sits on it.
	local parts: { [string]: BasePart } = {}
	local offsets: { [string]: CFrame } = {}
	local world: { [string]: CFrame } = {}
	local places: { [string]: CFrame } = {}
	for _, joint in GuardJoints.list do
		local on = if joint.parent then world[joint.parent] else CFrame.identity
		world[joint.name] = on * CFrame.new(joint.place) * joint.rest
		places[joint.name] = CFrame.new(joint.place)
		local part = model:FindFirstChild(joint.name) :: BasePart
		parts[joint.name] = part
		offsets[joint.name] = world[joint.name]:Inverse() * part.CFrame
	end
	local lens = parts.Lens
	-- The light itself, at the lens and pointing out of it.
	local lamp = Instance.new("Part")
	lamp.Name = "Lamp"
	lamp.Size = Vector3.new(0.1, 0.1, 0.1)
	lamp.Transparency = 1
	lamp.Anchored = true
	lamp.CanCollide, lamp.CanTouch, lamp.CanQuery = false, false, false
	lamp.Parent = model
	model.Parent = parent

	-- How far his head is turned, bowed and laid to one side.
	local headTurn, headBow, headTilt = 0, 0, 0
	local coat, keys = loose(), loose()
	local singles: { [string]: Loose } =
		{ KeyMaster = loose(), KeyRoom = loose(), KeyService = loose() }
	local before = 0
	local figure = { model = model, lens = lens, lamp = lamp }

	function figure.pose(pose: Pose)
		local dt = math.clamp(pose.clock - before, 0, 0.1)
		before = pose.clock
		local clock, drift, bend = pose.clock, pose.drift, pose.bending
		-- Rotations set here replace a joint's own; the rest keep theirs.
		local set: { [string]: CFrame } = {}
		-- Whole places in the world, for what doesn't simply follow its parent.
		local fixed: { [string]: CFrame } = {}

		-- He leans into the way he moves, and everything loose trails behind.
		local leanX = math.clamp(drift.Z * 0.012, -0.4, 0.4)
		local leanZ = math.clamp(-drift.X * 0.01, -0.35, 0.35)
		local bob = math.sin(clock * 1.3) * 0.2 + 0.15
		local hips = pose.at * CFrame.new(0, HIPS + bob - bend * 1.6, 0)
		local body = hips * CFrame.Angles(leanX - bend * 1.15, 0, leanZ)
		fixed.Chest = body

		local trail = Vector3.new(
			math.clamp(drift.Z * 0.016, -0.6, 0.6),
			0,
			math.clamp(-drift.X * 0.014, -0.5, 0.5)
		)
		settle(coat, trail, 38, 5, dt)
		settle(keys, trail * 1.4, 60, 2.6, dt)
		local flare = 0.03 + math.min(drift.Magnitude * 0.003, 0.12)
		for index, name in
			{ "CoatTailFrontLeft", "CoatTailFrontRight", "CoatTailBackLeft", "CoatTailBackRight" }
		do
			local side = if index % 2 == 1 then -1 else 1
			local front = if index <= 2 then 1 else -1
			local ripple = math.sin(clock * 1.7 + index * 1.9) * (0.015 + flare * 0.25)
			fixed[name] = hips
				* CFrame.Angles(
					coat.angle.X + front * flare + ripple,
					0,
					coat.angle.Z + side * flare * 0.7
				)
		end
		for index, name in { "LeftLeg", "RightLeg" } do
			local sway = math.sin(clock * 1.1 + index) * 0.04
			fixed[name] = hips
				* places[name]
				* CFrame.Angles(coat.angle.X * 0.7 - bend * 0.9 + sway, 0, coat.angle.Z * 0.7)
		end
		-- The keys hang straight down whatever he does, but never into the coat.
		local ring = body * places.Keys
		local out = math.max(keys.angle.X, coat.angle.X + flare)
		fixed.Keys = CFrame.new(ring.Position)
			* pose.at.Rotation
			* CFrame.Angles(out, 0, keys.angle.Z)
		local stiff = 70
		for name, single in singles do
			settle(single, keys.angle - keys.speed * 0.05, stiff, 2, dt)
			stiff += 26
			local apart = single.angle - keys.angle
			set[name] = CFrame.Angles(math.max(apart.X, -0.05), 0, apart.Z)
		end

		-- The head turns a little later than the body, tilted to one side.
		local top = body * CFrame.new(0, 7.3, 0)
		local look = top:PointToObjectSpace(pose.watching)
		local yaw = math.clamp(math.atan2(-look.X, -look.Z), -1.5, 1.5)
		local pitch = math.clamp(math.atan2(look.Y, math.sqrt(look.X ^ 2 + look.Z ^ 2)), -0.7, 0.43)
		if pose.head then
			-- In his entrance it turns farther than a head can.
			headTurn, headBow, headTilt = pose.head, 0, pose.tilt
		else
			local step = 1 - math.exp(-dt * 4.4)
			headTurn += (yaw - headTurn) * step
			headBow += (pitch - headBow) * step
			headTilt += (pose.tilt - headTilt) * step
		end
		-- The round neck turns all the way with the head, and leans along with part of the rest. The model
		-- was tested with these shares, so that the jaw stays clear of it.
		local round = CFrame.Angles(0, headTurn, 0)
		set.Neck = round * CFrame.Angles(headBow * 0.5, 0, headTilt * 0.35)
		set.Head = set.Neck:Inverse() * round * CFrame.Angles(headBow, 0, headTilt)

		-- The arms hang and trail, until a hand has somewhere to be.
		for side = -1, 1, 2 do
			local name = if side == -1 then "Left" else "Right"
			local shoulder = body * places[name .. "UpperArm"]
			local idle = math.sin(clock * 0.9 + side) * 0.04
			local upper = shoulder
				* CFrame.Angles(
					idle + 0.21 * -1 + coat.angle.X * 0.5 - leanX + bend,
					0,
					side * (0.06 + flare) + coat.angle.Z * 0.6 - leanZ
				)
			local lower = upper * CFrame.new(0, -UPPER, 0) * CFrame.Angles(0.6 + idle, 0, 0)
			local wrist: Vector3?, held, toward = nil, 0, Vector3.zero
			if side == -1 then
				if pose.reaching > 0 then
					-- From above, elbow high.
					wrist, held = pose.hand, pose.reaching
					toward = body.UpVector - body.RightVector * 0.6
				end
			elseif pose.aiming > 0.001 then
				-- The arm stretches out with the light, elbow below the shoulder and to the side.
				wrist = pose.lamp or (shoulder * CFrame.new(1.1, -2.2, -6.4)).Position
				held = pose.aiming
				toward = body.RightVector - body.UpVector * 0.7
			end
			if wrist then
				local elbow = elbowFor(shoulder.Position, wrist, toward)
				local bent = swing(upper, elbow - shoulder.Position)
				upper = upper:Lerp(CFrame.new(shoulder.Position) * bent, held)
				local joint = (upper * CFrame.new(0, -UPPER, 0)).Position
				local fore = swing(lower, wrist - joint)
				lower = CFrame.new(joint) * lower.Rotation:Lerp(fore, held)
			end
			fixed[name .. "UpperArm"], fixed[name .. "LowerArm"] = upper, lower
			local palm = lower * places[name .. "Palm"]
			if side == -1 then
				local hang = palm * turn(0.087, 0, 0.401)
				local over = CFrame.new(palm.Position) * pose.at.Rotation * OVER
				fixed.LeftPalm = hang:Lerp(over, pose.reaching)
				for index, finger in FINGERS do
					local slow = math.sin(clock * 0.8 + index * 0.9) * 0.07
					local rest = turn((index - 2.5) * 0.06, 0.1 + index * 0.05 + slow, 0)
					local open = turn((index - 2.5) * 0.21, 0.02 * index - 0.12 + slow, 0)
					local shut = turn((index - 2.5) * 0.122, math.rad(34 + 2 * index), 0)
					set["Left" .. finger] = rest:Lerp(open, pose.reaching):Lerp(shut, pose.closing)
					set["Left" .. finger .. "Tip"] = turn(0, 0.24 + index * 0.05 + slow, 0)
				end
				set.LeftThumb = turn(-0.367, 0.419, 0):Lerp(
					turn(-0.94, 0.44, 0),
					math.max(pose.reaching, pose.closing)
				)
			else
				-- Hanging, his light lies loosely toward the floor; aiming, it points level.
				local hang = palm * turn(math.rad(71), 0, math.rad(-34)) * turn(0, math.rad(41), 0)
				local ahead = if pose.lamp
					then pose.watching - palm.Position
					else (pose.at.Rotation * CFrame.Angles(-0.1, 0, 0)).LookVector
				local level = CFrame.lookAlong(palm.Position, ahead, -(lower.Rotation * DOWN))
				fixed.RightPalm = hang:Lerp(level, pose.aiming)
			end
		end

		for _, joint in GuardJoints.list do
			local name = joint.name
			local at = fixed[name]
				or (world[joint.parent :: string] * places[name] * (set[name] or joint.rest))
			world[name] = at
			parts[name].CFrame = at * offsets[name]
		end
		lamp.CFrame = world.Lens * CFrame.new(0, 0, -0.15)
	end

	return figure
end

return GuardFigure
