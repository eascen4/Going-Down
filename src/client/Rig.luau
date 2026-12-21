-- Bends the local avatar's joints from a script, on top of whatever the animator did this frame.
return function(character: Model)
	local joints: { [string]: Motor6D | AnimationConstraint } = {}
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			joints[string.gsub(joint.Name, " ", "")] = joint
		end
	end
	-- Degrees. `amount` blends from the animation, at 0, to the bend, at 1.
	return function(name: string, x: number, y: number, z: number, amount: number?)
		local joint = joints[name]
		if joint then
			local turn = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
			-- Classic rigs have rotated joint axes.
			if joint:IsA("Motor6D") then
				local basis = joint.C0.Rotation
				turn = basis:Inverse() * turn * basis
			end
			joint.Transform = joint.Transform:Lerp(turn, amount or 1)
		end
	end
end
