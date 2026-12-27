-- The Night Guard's joints, as they stand in the Blender model (its joints.json): name, parent, place
-- on the parent and rotation in radians, all in Blender's directions. Parents come first.
type Row = { string | number }
local rows: { Row } = {
	{ "Chest", "", 0, 0, 6.4, 0, 0, 0 },
	{ "CoatTailFrontLeft", "Chest", 0, 0, 0, 0, 0, 0 },
	{ "CoatTailBackLeft", "Chest", 0, 0, 0, 0, 0, 0 },
	{ "CoatTailBackRight", "Chest", 0, 0, 0, 0, 0, 0 },
	{ "CoatTailFrontRight", "Chest", 0, 0, 0, 0, 0, 0 },
	{ "Neck", "Chest", 0, 0, 5.89, 0, 0, 0 },
	{ "Head", "Neck", 0, 0, 0.67, 0, 0, 0 },
	{ "Cap", "Head", 0, 0, 1.325, 0, 0, 0 },
	{ "LeftLeg", "Chest", 0.365, 0, 0, 0, 0, 0 },
	{ "LeftShoe", "LeftLeg", 0, 0, -5.148, 1.0996, 0, 0 },
	{ "LeftUpperArm", "Chest", 1.05, 0, 5.1, 0.3316, -0.0532, 0 },
	{ "LeftLowerArm", "LeftUpperArm", 0, 0, -4.7, -0.733, 0, 0 },
	{ "LeftPalm", "LeftLowerArm", 0, 0, -5.4, 0.0873, 0, 0.4014 },
	{ "LeftIndex", "LeftPalm", 0, -0.261, -0.764, -0.0916, 0.1571, 0 },
	{ "LeftIndexTip", "LeftIndex", 0, 0, -0.487, 0, 0.2618, 0 },
	{ "LeftMiddle", "LeftPalm", 0, -0.087, -0.778, -0.0305, 0.2094, 0 },
	{ "LeftMiddleTip", "LeftMiddle", 0, 0, -0.525, 0, 0.3142, 0 },
	{ "LeftRing", "LeftPalm", 0, 0.087, -0.77, 0.0305, 0.2618, 0 },
	{ "LeftRingTip", "LeftRing", 0, 0, -0.49, 0, 0.3491, 0 },
	{ "LeftLittle", "LeftPalm", 0, 0.261, -0.732, 0.0916, 0.3142, 0 },
	{ "LeftLittleTip", "LeftLittle", 0, 0, -0.407, 0, 0.4363, 0 },
	{ "LeftThumb", "LeftPalm", -0.04, -0.193, -0.376, -0.3665, 0.4189, 0 },
	{ "LeftThumbTip", "LeftThumb", 0, 0, -0.376, 0.2618, 0.3142, 0 },
	{ "RightLeg", "Chest", -0.365, 0, 0, 0, 0, 0 },
	{ "RightShoe", "RightLeg", 0, 0, -5.148, 1.0996, 0, 0 },
	{ "RightUpperArm", "Chest", -1.05, 0, 5.1, 0.3316, 0.0532, 0 },
	{ "RightLowerArm", "RightUpperArm", 0, 0, -4.7, -0.733, 0, 0 },
	{ "RightPalm", "RightLowerArm", 0, 0, -5.4, 1.3265, 0, -0.1396 },
	{ "RightIndex", "RightPalm", 0, -0.261, -0.764, -0.011, -1.0123, 0 },
	{ "RightIndexTip", "RightIndex", 0, 0, -0.487, 0, -1.9199, 0 },
	{ "RightMiddle", "RightPalm", 0, -0.087, -0.778, -0.0037, -1.0472, 0 },
	{ "RightMiddleTip", "RightMiddle", 0, 0, -0.525, 0, -1.9373, 0 },
	{ "RightRing", "RightPalm", 0, 0.087, -0.77, 0.0037, -1.0297, 0 },
	{ "RightRingTip", "RightRing", 0, 0, -0.49, 0, -1.9199, 0 },
	{ "RightLittle", "RightPalm", 0, 0.261, -0.732, 0.011, -0.8901, 0 },
	{ "RightLittleTip", "RightLittle", 0, 0, -0.407, 0, -1.8151, 0 },
	{ "RightThumb", "RightPalm", 0.04, -0.193, -0.376, -0.4189, -1.3614, -0.1047 },
	{ "RightThumbTip", "RightThumb", 0, 0, -0.376, 0.9076, 0.6632, 0 },
	{ "Flashlight", "RightPalm", 0.273, -0.011, -0.678, 0, 0, 0 },
	{ "Lens", "Flashlight", 0, -1.062, 0, 0, 0, 0 },
	{ "Keys", "Chest", 0.546, -0.614, 0.427, 0, 0, 0 },
	{ "KeyMaster", "Keys", -0.173, -0.134, -0.674, -0.1222, 0.1396, -0.3142 },
	{ "KeyRoom", "Keys", 0, -0.134, -0.715, -0.1222, 0, 0 },
	{ "KeyService", "Keys", 0.173, -0.134, -0.674, -0.1222, -0.1396, 0.3142 },
}

export type Joint = { name: string, parent: string?, place: Vector3, rest: CFrame }

-- Blender's up is Z and he faces -Y there; here up is Y and he faces -Z.
local SWAP = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local GuardJoints = { list = {} :: { Joint } }

-- A rotation written in Blender's directions: as it is, and in radians.
function GuardJoints.convert(rotation: CFrame): CFrame
	return SWAP * rotation * SWAP
end
function GuardJoints.turn(x: number, y: number, z: number): CFrame
	return GuardJoints.convert(
		CFrame.Angles(0, 0, z) * CFrame.Angles(0, y, 0) * CFrame.Angles(x, 0, 0)
	)
end

for _, row in rows do
	local name, parent = row[1] :: string, row[2] :: string
	local numbers = (row :: { any }) :: { number }
	table.insert(GuardJoints.list, {
		name = name,
		parent = if parent == "" then nil else parent,
		place = SWAP * Vector3.new(numbers[3], numbers[4], numbers[5]),
		rest = GuardJoints.turn(numbers[6], numbers[7], numbers[8]),
	})
end

return GuardJoints
