-- Pose the local avatar after the animator evaluates its tracks, before physics.
type Beats = {
	read workPeriod: number,
	read shake: number,
	read joltSeconds: number,
	read stand: number,
	read upright: number,
	read firstPerson: number,
}
local rig = require(script.Parent:WaitForChild("Rig"))

local function ease(t: number, a: number, b: number)
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

-- `ground` is the height of the hallway floor.
return function(character: Model, T: Beats, ground: number)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local bend = rig(character)

	local classic = humanoid.RigType == Enum.HumanoidRigType.R6
	local height = root.Size.Y / 2 + (if classic then 2 else humanoid.HipHeight)
	return function(t: number)
		local up = ease(t, T.stand, T.upright)
		local low = 1 - up
		local look = ease(t, T.upright, T.firstPerson)
		local recoil = math.sin(math.pi * ease(t, T.shake, T.shake + T.joltSeconds))
		local work = math.sin(t * 2 * math.pi / T.workPeriod) * (1 - ease(t, T.shake, T.stand))
		local reach = 1 - ease(t, T.shake, T.upright)
		local heightLoss = if classic then 0.25 else 0.37
		root.CFrame = CFrame.new(
			-2.04 + 0.28 * up,
			ground + height * (1 - heightLoss * low) + 0.06,
			22.9 + 0.45 * up
		) * CFrame.Angles(0, math.rad(87 - 28 * up - 39 * look), 0)
		bend("LeftHip", 86 * low, 0, -5 * low)
		bend("LeftKnee", -86 * low, 0, 0)
		bend("RightHip", 4 * low, 0, 5 * low)
		bend("RightKnee", -99 * low, 0, 0)
		bend("RightAnkle", -50 * low, 0, 0)
		bend("Waist", -15 * low + 9 * recoil + work, 3 * work, 0)
		bend("RightShoulder", 55 * reach + 7 * work - 13 * recoil, -10 * reach, 6 * reach)
		bend("LeftShoulder", 46 * reach - 3 * work, 10 * reach, -6 * reach)
		bend("RightElbow", 30 * reach + 9 * work, 0, 0)
		bend("LeftElbow", 31 * reach, 0, 0)
		bend(
			"Neck",
			-12 * low + 22 * recoil + 12 * up * (1 - look),
			-20 * look + 8 * math.sin(math.pi * up),
			0
		)
	end
end
