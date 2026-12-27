-- Puts recorded poses on a character: the only place that writes its joints for them, so two movements
-- can't pull at the same one. A new movement always starts from wherever the last one left the body.
local Storage = game:GetService("ReplicatedStorage")
local BodyMoves = require(Storage:WaitForChild("Shared"):WaitForChild("BodyMoves"))
local Clips = require(script.Parent:WaitForChild("Clips"))

local Skeleton = {}

-- What a hand has to touch, in the world, and how firmly, from 0 to 1.
export type Reach = { at: Vector3, amount: number }
export type Shape = {
	-- The movement. When it changes, the body eases over in `blend` seconds.
	key: any,
	blend: number?,
	pose: Clips.Pose,
	-- How much of the hips and legs, and of all above them, follows the pose. The rest keeps doing
	-- what Roblox's own animations do.
	lower: number,
	upper: number,
	right: Reach?,
	left: Reach?,
}

type Joint = Motor6D | AnimationConstraint
export type Skeleton = {
	-- How tall the body is next to the recorded one.
	size: number,
	-- Goes on with the movement, or eases back into Roblox's animations without one.
	show: (dt: number, shape: Shape?) -> (),
	-- Lets go at once.
	drop: () -> (),
	-- Where a hand holds things, or nil without such a hand.
	palm: (side: string) -> CFrame?,
}

local LOWER = {
	Root = true,
	LeftHip = true,
	LeftKnee = true,
	LeftAnkle = true,
	RightHip = true,
	RightKnee = true,
	RightAnkle = true,
}
-- Where the recorded body's middle is above the floor, and its palm below its wrist.
local STAND, PALM = 3.006, 0.244
local BLEND = 0.18

local function ends(joint: Joint): (BasePart?, CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.Part1, joint.C0, joint.C1
	end
	local from, to = joint.Attachment0, joint.Attachment1
	if from and to then
		return to.Parent :: BasePart, from.CFrame, to.CFrame
	end
	return nil, CFrame.identity, CFrame.identity
end
-- Classic bodies have turned joints.
local function basisOf(joint: Joint): CFrame
	return if joint:IsA("Motor6D") then joint.C0.Rotation else CFrame.identity
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- A turn whose Y runs along `along`, with X as close to `side` as it gets.
local function frame(along: Vector3, side: Vector3): CFrame
	local y = along.Unit
	local x = side - y * side:Dot(y)
	x = if x.Magnitude > 1e-4 then x.Unit else y:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y)
end

function Skeleton.new(character: Model): Skeleton
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local joints: { [string]: Joint } = {}
	local function collect()
		table.clear(joints)
		for _, item in character:GetDescendants() do
			if item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
				joints[string.gsub(item.Name, " ", "")] = item
			end
		end
	end
	collect()

	local key: any = nil
	-- How far the body has eased from `from` into the movement, and how fast.
	local eased, blend = 1, BLEND
	local from: { [string]: CFrame } = {}
	local shown: { [string]: CFrame } = {}

	local skeleton: Skeleton

	-- Bends an arm so its palm touches something. The hand keeps its turn.
	local function reach(side: string, goal: Reach, amount: number)
		local waist, shoulder = joints.Waist, joints[side .. "Shoulder"]
		local elbow, wrist, hips = joints[side .. "Elbow"], joints[side .. "Wrist"], joints.Root
		if not (waist and shoulder and elbow and wrist and hips) then
			return
		end
		local _, hips0, hips1 = ends(hips)
		local _, waist0, waist1 = ends(waist)
		local _, shoulder0, shoulder1 = ends(shoulder)
		local _, elbow0, elbow1 = ends(elbow)
		local _, wrist0 = ends(wrist)
		local lowerTorso = root.CFrame * hips0 * hips.Transform * hips1:Inverse()
		local chest = lowerTorso * waist0 * waist.Transform * waist1:Inverse()
		local socket = chest * shoulder0
		local upper = socket * shoulder.Transform * shoulder1:Inverse()
		local bend = upper * elbow0
		local lower = bend * elbow.Transform * elbow1:Inverse()
		local cuff = lower * wrist0
		local hand = cuff * wrist.Transform
		local palm = hand * Vector3.new(0, -PALM * skeleton.size, 0)

		local a, b, c = socket.Position, bend.Position, cuff.Position
		local target = c + (goal.at - palm) * amount
		local line = target - a
		if line.Magnitude < 0.05 then
			return
		end
		local along, off = BodyMoves.elbow((b - a).Magnitude, (c - b).Magnitude, line.Magnitude)
		local ahead = line.Unit
		local out = (b - a) - ahead * (b - a):Dot(ahead)
		out = if out.Magnitude > 1e-3 then out.Unit else root.CFrame.RightVector
		local newB = a + ahead * along + out * off
		-- Out of reach, the arm points at it.
		local reached = (along ^ 2 + off ^ 2) ^ 0.5
		local forearm = (c - b).Magnitude
		local newC = newB + (target - newB).Unit * forearm
		if reached < 1e-3 then
			return
		end
		local was, now = (b - a):Cross(c - b), (newB - a):Cross(newC - newB)
		if was.Magnitude < 1e-3 then
			was = root.CFrame.RightVector
		end
		if now.Magnitude < 1e-3 or now:Dot(was) < 0 then
			now = was
		end
		local turnUpper = frame(newB - a, now) * frame(b - a, was):Inverse()
		local turnLower = frame(newC - newB, now) * frame(c - b, was):Inverse()
		local upperTurn = turnUpper * upper.Rotation
		local lowerTurn = turnLower * lower.Rotation
		shoulder.Transform = socket.Rotation:Inverse() * upperTurn * shoulder1.Rotation
		elbow.Transform = (upperTurn * elbow0.Rotation):Inverse() * lowerTurn * elbow1.Rotation
		wrist.Transform = (lowerTurn * wrist0.Rotation):Inverse() * hand.Rotation
	end

	-- GetScale doesn't know about the height a player gave their avatar.
	local function measure(): number
		local classic = humanoid.RigType == Enum.HumanoidRigType.R6
		return (root.Size.Y / 2 + (if classic then 2 else humanoid.HipHeight)) / STAND
	end

	skeleton = {
		size = measure(),
		show = function(dt: number, shape: Shape?)
			skeleton.size = measure()
			local new = if shape then shape.key else nil
			if new ~= key then
				-- A body that Roblox still animates starts from where that has it now.
				local free = key == nil and eased >= 1
				key, eased = new, 0
				blend = if shape and shape.blend then shape.blend else BLEND
				for _, joint in joints do
					if not joint.Parent then
						collect() -- a new outfit can replace the joints
						break
					end
				end
				for name, joint in joints do
					from[name] = if free then joint.Transform else shown[name] or joint.Transform
				end
			end
			if key == nil and eased >= 1 then
				return
			end
			eased = math.min(eased + dt / math.max(blend, 0.001), 1)
			local k = smooth(eased)
			for name, joint in joints do
				local goal = joint.Transform
				local pose = shape and shape.pose[name]
				if shape and pose then
					local basis = basisOf(joint)
					local turn = basis:Inverse()
						* (pose.Rotation + pose.Position * skeleton.size)
						* basis
					goal = goal:Lerp(turn, if LOWER[name] then shape.lower else shape.upper)
				end
				if k < 1 then
					goal = (from[name] or goal):Lerp(goal, k)
				end
				joint.Transform = goal
			end
			if shape then
				for side, hold in { Left = shape.left, Right = shape.right } :: { [string]: Reach } do
					if hold.amount > 0 then
						reach(side, hold, hold.amount * k)
					end
				end
			end
			for name, joint in joints do
				shown[name] = joint.Transform
			end
		end,
		drop = function()
			key, eased = nil, 1
		end,
		palm = function(side: string): CFrame?
			local hand = character:FindFirstChild(side .. "Hand")
			if hand and hand:IsA("BasePart") then
				return hand.CFrame * CFrame.new(0, -0.475 * hand.Size.Y, 0)
			end
			local arm = character:FindFirstChild(side .. " Arm")
			if arm and arm:IsA("BasePart") then
				return arm.CFrame * CFrame.new(0, -0.45 * arm.Size.Y, 0)
			end
			return nil
		end,
	}
	return skeleton
end

return Skeleton
