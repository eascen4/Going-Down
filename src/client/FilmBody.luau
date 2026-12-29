-- Puts a body from a filmed cutscene onto the player's own avatar, whatever its size. The films use
-- Roblox's standard body: the joints turn the same way here, the root stands as high as this avatar
-- does, and a hand that holds something is brought to the same place with the arm solved again.
local Storage = game:GetService("ReplicatedStorage")
local Film = require(script.Parent:WaitForChild("Film"))
local Shot = require(Storage:WaitForChild("Shared"):WaitForChild("Shot"))

-- Where the standard body's joints are, seen from the middle of its root part. Each hangs on the one before.
local STAND = 3.006
local WAIST, NECK = Vector3.new(0, -0.6, 0), Vector3.new(0, 1.049, 0)
local SHOULDER, ELBOW = Vector3.new(0.972, 0.798, 0), Vector3.new(1.5, 0.014, 0)
local WRIST, PALM = Vector3.new(1.5, -0.756, 0), Vector3.new(1.5, -0.85, 0)
local HIPS = Vector3.new(0, -1, 0)

export type Grips = { left: number, right: number }
export type Fit = {
	-- The height of the floor it stands on.
	ground: number,
	-- Where the film stands, seen from its own coordinates.
	offset: Vector3?,
	-- How far each hand holds on to something, from 0 to 1. A hand that isn't there just hangs free.
	grips: Grips?,
	-- 1 puts the neck where the film has it, for a view through the player's own eyes.
	eyes: number?,
	-- How far from the film's own place a hand holds on, where the game's room differs from the film's.
	nudge: { left: Vector3?, right: Vector3? }?,
}
export type Body = {
	character: Model,
	root: BasePart,
	-- How much higher its neck is than the film's, standing up. A close view goes up by this much.
	rise: number,
	-- Puts it as the film has it. `name` is the figure's name in the film.
	pose: (row: Shot.Row, name: string, fit: Fit) -> (),
	-- "all", "headless" for the view from inside, only the right "arm", or "none".
	show: (what: string) -> (),
}

type Link = { joint: Motor6D | AnimationConstraint, before: CFrame, after: CFrame }

local function linkOf(joint: Motor6D | AnimationConstraint): Link?
	if joint:IsA("Motor6D") then
		return { joint = joint, before = joint.C0, after = joint.C1:Inverse() }
	end
	local a, b = joint.Attachment0, joint.Attachment1
	return if a and b then { joint = joint, before = a.CFrame, after = b.CFrame:Inverse() } else nil
end

-- The shortest turn from one direction to another.
local function between(a: Vector3, b: Vector3): CFrame
	local axis, dot = a:Cross(b), a:Dot(b)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, dot))
end

local FilmBody = {}

-- How a joint turns. A few also move a little, such as a raised shoulder.
local function turnOf(row: Shot.Row, name: string, joint: string): CFrame
	local q, at = row[`{name}.{joint}`], row[`{name}@{joint}`]
	local x, y, z = 0, 0, 0
	if at then
		x, y, z = at[1], at[2], at[3]
	end
	return CFrame.new(x, y, z, q[1], q[2], q[3], q[4])
end

-- Where the film's figure has the middle of a hand, and how it is turned. `side` is "Left" or "Right".
function FilmBody.palm(row: Shot.Row, name: string, side: string): CFrame
	local flip = if side == "Left" then Vector3.new(-1, 1, 1) else Vector3.one
	return Film.place(row, name)
		* CFrame.new(HIPS)
		* turnOf(row, name, "Root")
		* CFrame.new(WAIST - HIPS)
		* turnOf(row, name, "Waist")
		* CFrame.new(SHOULDER * flip - WAIST)
		* turnOf(row, name, side .. "Shoulder")
		* CFrame.new((ELBOW - SHOULDER) * flip)
		* turnOf(row, name, side .. "Elbow")
		* CFrame.new((WRIST - ELBOW) * flip)
		* turnOf(row, name, side .. "Wrist")
		* CFrame.new((PALM - WRIST) * flip)
end

local function make(character: Model, humanoid: Humanoid, root: BasePart): (Body, boolean)
	local links: { [string]: Link } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			local link = linkOf(item)
			if link then
				links[string.gsub(item.Name, " ", "")] = link
			end
		end
	end
	local classic = humanoid.RigType == Enum.HumanoidRigType.R6
	local whole = not classic
	for _, name in { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder" } do
		whole = whole and links[name] ~= nil
	end

	local function set(name: string, turn: CFrame)
		local link = links[name]
		if not link then
			return
		end
		local joint = link.joint
		if joint:IsA("Motor6D") then
			-- Classic rigs have rotated joint axes.
			local basis = joint.C0.Rotation
			turn = basis:Inverse() * turn * basis
		end
		joint.Transform = turn
	end
	local function follow(from: CFrame, name: string, turn: CFrame): CFrame
		local link = links[name]
		return from * link.before * turn * link.after
	end

	type Arm = { shoulder: CFrame, elbow: CFrame, wrist: CFrame, miss: Vector3 }
	-- Bends one arm so that its hand comes to `palm`, starting from how the film holds it.
	local function reach(
		chest: CFrame,
		side: string,
		turns: { [string]: CFrame },
		palm: CFrame
	): Arm
		local s, e, w = links[side .. "Shoulder"], links[side .. "Elbow"], links[side .. "Wrist"]
		local wrist = (palm * w.after:Inverse()).Position
		local raised = turns[side .. "Shoulder"].Position
		local base = chest * s.before * CFrame.new(raised)
		local shoulder = turns[side .. "Shoulder"].Rotation
		-- From the shoulder to the wrist, for some bend of the elbow.
		local upper = s.after * e.before
		local lower = e.after * w.before.Position
		local film = turns[side .. "Elbow"]
		local bend = math.atan2(film.LookVector.Y, -film.LookVector.Z)
		local side0 = film * CFrame.Angles(-bend, 0, 0)
		local function arm(angle: number): Vector3
			return upper * (side0 * CFrame.Angles(angle, 0, 0) * lower)
		end
		local want = (wrist - base.Position).Magnitude
		local low, high = 0, math.rad(150)
		for _ = 1, 18 do
			local middle = (low + high) / 2
			if arm(middle).Magnitude > want then
				low = middle
			else
				high = middle
			end
		end
		local elbow = side0 * CFrame.Angles((low + high) / 2, 0, 0)
		local now = base.Rotation * shoulder * arm((low + high) / 2)
		local swing = between(now, wrist - base.Position)
		local turned = base.Rotation:Inverse() * swing * base.Rotation * shoulder
		local forearm = base * turned * upper * elbow * e.after
		local hand = (forearm * w.before).Rotation:Inverse() * (palm * w.after:Inverse()).Rotation
		return {
			shoulder = CFrame.new(raised) * turned.Rotation,
			elbow = elbow,
			wrist = hand,
			miss = wrist - (forearm * w.before).Position,
		}
	end

	local function pose(row: Shot.Row, name: string, fit: Fit)
		local offset = fit.offset or Vector3.zero
		local at = Film.place(row, name) + offset
		local height = root.Size.Y / 2 + (if classic then 2 else humanoid.HipHeight)
		local turns: { [string]: CFrame } = {}
		for joint in links do
			if row[name .. "." .. joint] then
				turns[joint] = turnOf(row, name, joint)
			end
		end
		local lift = Shot.lift(at.Y, fit.ground, offset.Y, height / STAND)
		local eyes = fit.eyes or 0
		if eyes > 0 and whole then
			local hips = follow(CFrame.identity, "Root", turns.Root)
			local neck = (follow(hips, "Waist", turns.Waist) * links.Neck.before).Position
			local filmed = (CFrame.new(HIPS) * turns.Root * CFrame.new(WAIST - HIPS) * turns.Waist)
				* (NECK - WAIST)
			lift += ((at.Rotation * filmed).Y - (at.Rotation * neck).Y - lift) * eyes
		end
		local place = CFrame.new(0, lift, 0) * at

		local grips = fit.grips
		if whole and grips and (grips.left > 0 or grips.right > 0) then
			local holds: { [string]: number } = { Left = grips.left, Right = grips.right }
			-- An arm that is too short brings the body along; a second time over, both hands agree.
			for try = 1, 3 do
				local chest = follow(follow(place, "Root", turns.Root), "Waist", turns.Waist)
				local shift, sum = Vector3.zero, 0
				for side, hold in holds do
					if hold > 0 and links[side .. "Elbow"] and links[side .. "Wrist"] then
						local palm = FilmBody.palm(row, name, side) + offset
						local nudge = fit.nudge
						if nudge then
							palm += (if side == "Left" then nudge.left else nudge.right) or Vector3.zero
						end
						local arm = reach(chest, side, turns, palm)
						shift += arm.miss * hold
						sum += hold
						if try == 3 then
							local solved: { [string]: CFrame } =
								{ Shoulder = arm.shoulder, Elbow = arm.elbow, Wrist = arm.wrist }
							for part, turn in solved do
								turns[side .. part] = turns[side .. part]:Lerp(turn, hold)
							end
						end
					end
				end
				if try < 3 and sum > 0 then
					place = CFrame.new(shift / math.max(sum, 1)) * place
				end
			end
		end
		root.CFrame = place
		for joint, turn in turns do
			set(joint, turn)
		end
	end

	-- What belongs to the head goes with it: the face, hair and hats.
	local head = character:FindFirstChild("Head")
	local function onHead(part: Instance): boolean
		if part == head or (head and part:IsDescendantOf(head)) then
			return true
		end
		local accessory = part:FindFirstAncestorOfClass("Accessory")
		if accessory and head then
			for _, item in accessory:GetDescendants() do
				local on: Instance? = nil
				if item:IsA("Weld") or item:IsA("WeldConstraint") then
					on = if item.Part0 == head then item.Part0 else item.Part1
				elseif item:IsA("RigidConstraint") then
					on = item.Attachment1
				end
				if on and (on == head or on:IsDescendantOf(head)) then
					return true
				end
			end
		end
		return false
	end
	local ARM =
		{ RightUpperArm = true, RightLowerArm = true, RightHand = true, ["Right Arm"] = true }
	local function show(what: string)
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				local seen = what == "all"
					or (what == "headless" and not onHead(item))
					or (what == "arm" and ARM[item.Name])
				item.LocalTransparencyModifier = if seen then 0 else 1
			end
		end
	end
	local rise = 0
	if whole then
		local hips = follow(CFrame.identity, "Root", CFrame.identity)
		local neck = (follow(hips, "Waist", CFrame.identity) * links.Neck.before).Position
		rise = root.Size.Y / 2 + humanoid.HipHeight + neck.Y - STAND - NECK.Y
	end
	return {
		character = character,
		root = root,
		rise = rise,
		pose = pose,
		show = show,
	},
		whole
end

-- A figure of the scene's own, such as a copy of the player.
function FilmBody.of(character: Model): Body
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	return (make(character, humanoid, root))
end

-- The player's body as it is now, found again after a reset. Nil while there is none.
function FilmBody.follow(player: Player): () -> Body?
	local body: Body? = nil
	return function()
		local character = player.Character
		if not character or not character:IsDescendantOf(workspace) then
			return nil
		end
		if body and body.character == character and body.root.Parent then
			return body
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		-- A new character arrives in pieces.
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return nil
		end
		local made, whole = make(character, humanoid, root)
		if whole or humanoid.RigType == Enum.HumanoidRigType.R6 then
			body = made
		end
		return made
	end
end

return FilmBody
