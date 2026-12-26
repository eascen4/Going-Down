-- The Night Guard's body for the gray test: tall, thin and faceless, posed by a script every frame.
local rgb = Color3.fromRGB
local COAT, SKIN, DARK = rgb(58, 68, 88), rgb(206, 208, 204), rgb(30, 34, 44)

export type Pose = {
	-- Where he floats, and which way he faces.
	at: CFrame,
	-- His speed in his own directions, in studs a second.
	drift: Vector3,
	-- 1 while he points his light.
	aiming: number,
	-- 1 while he bends down to the floor.
	bending: number,
	-- What he looks at.
	watching: Vector3,
	-- 1 is fully there.
	presence: number,
	clock: number,
}

local GuardFigure = {}

function GuardFigure.new(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "NightGuard"
	local parts: { BasePart } = {}
	local function piece(name: string, size: Vector3, color: Color3, round: boolean?): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		if round then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
		table.insert(parts, part)
		return part
	end
	local legs = {
		piece("LeftLeg", Vector3.new(0.75, 6.4, 0.8), DARK),
		piece("RightLeg", Vector3.new(0.75, 6.4, 0.8), DARK),
	}
	local tail = piece("CoatTail", Vector3.new(2.5, 5.6, 1.35), COAT)
	local chest = piece("Chest", Vector3.new(2.3, 4.9, 1.25), COAT)
	local shoulders = piece("Shoulders", Vector3.new(4, 0.8, 1.2), COAT)
	local badge = piece("Badge", Vector3.new(0.4, 0.5, 0.1), rgb(200, 160, 80))
	local neck = piece("Neck", Vector3.new(0.5, 1.4, 0.5), SKIN)
	local head = piece("Head", Vector3.new(1.35, 2, 1.4), SKIN, true)
	local cap = piece("Cap", Vector3.new(1.7, 0.75, 1.7), DARK)
	local brim = piece("Brim", Vector3.new(1.7, 0.12, 2.5), DARK)
	local arms = {}
	for side = -1, 1, 2 do
		arms[side] = {
			upper = piece("UpperArm", Vector3.new(0.6, 4.8, 0.65), COAT),
			lower = piece("LowerArm", Vector3.new(0.5, 5, 0.55), COAT),
			hand = piece("Hand", Vector3.new(0.45, 1.5, 0.3), SKIN),
		}
	end
	local torch = piece("Torch", Vector3.new(0.6, 0.6, 2.2), DARK)
	local lens = piece("Lens", Vector3.new(0.9, 0.9, 0.3), rgb(255, 226, 160))
	lens.Material = Enum.Material.Neon
	model.Parent = parent

	local turned = CFrame.identity
	local figure = { model = model, lens = lens, leftHand = CFrame.identity }

	function figure.pose(pose: Pose)
		local drift = pose.drift
		local bob = math.sin(pose.clock * 1.3) * 0.25
		local bend = pose.bending
		-- He leans into the way he moves, and everything loose trails behind.
		local leanX = math.clamp(drift.Z * 0.012, -0.4, 0.4)
		local leanZ = math.clamp(-drift.X * 0.01, -0.35, 0.35)
		local hips = pose.at * CFrame.new(0, 6.4 + bob - bend * 1.6, 0)
		local body = hips * CFrame.Angles(leanX - bend * 1.15, 0, leanZ)
		local trail = CFrame.Angles(-leanX * 1.7, 0, -leanZ * 1.7)
		for index, leg in legs do
			local side = if index == 1 then -1 else 1
			local swing = math.sin(pose.clock * 1.1 + index) * 0.05
			leg.CFrame = hips
				* CFrame.new(side * 0.55, 0, bend * 0.8)
				* trail
				* CFrame.Angles(swing, 0, 0)
				* CFrame.new(0, -3.2, 0)
		end
		tail.CFrame = hips * trail * CFrame.new(0, -1.9, 0)
		chest.CFrame = body * CFrame.new(0, 2.7, 0)
		shoulders.CFrame = body * CFrame.new(0, 5.1, 0)
		badge.CFrame = body * CFrame.new(-0.6, 4, -0.66)
		local collar = body * CFrame.new(0, 5.4, 0)
		neck.CFrame = collar * CFrame.new(0, 0.6, 0)
		-- The head turns a little later than the body, tilted to one side.
		local top = collar * CFrame.new(0, 1.9, 0)
		local look = top:PointToObjectSpace(pose.watching)
		local yaw = math.clamp(math.atan2(-look.X, -look.Z), -1.5, 1.5)
		local pitch = math.clamp(math.atan2(look.Y, math.sqrt(look.X ^ 2 + look.Z ^ 2)), -0.7, 0.5)
		turned = turned:Lerp(CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0.16), 0.07)
		local face = top * turned
		head.CFrame = face
		cap.CFrame = face * CFrame.new(0, 0.95, 0.05)
		brim.CFrame = face * CFrame.new(0, 0.6, -0.4)
		for side = -1, 1, 2 do
			local arm = arms[side]
			local lift, fold = 0.08 + math.sin(pose.clock * 0.9 + side) * 0.05, 0.12
			if side == 1 then
				lift += pose.aiming * 1.25
				fold += pose.aiming * 0.15
			end
			lift += bend * 1.3
			local shoulder = body
				* CFrame.new(side * 2, 5.1, 0)
				* CFrame.Angles(lift - leanX * 1.4, 0, side * 0.07 - leanZ * 1.4)
			arm.upper.CFrame = shoulder * CFrame.new(0, -2.4, 0)
			local elbow = shoulder * CFrame.new(0, -4.7, 0) * CFrame.Angles(fold, 0, 0)
			arm.lower.CFrame = elbow * CFrame.new(0, -2.4, 0)
			local wrist = elbow * CFrame.new(0, -5.4, 0)
			arm.hand.CFrame = wrist
			if side == 1 then
				local grip = wrist * CFrame.new(0, -0.5, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
				-- When he aims, the light points level instead of along the arm.
				torch.CFrame = grip:Lerp(CFrame.new(grip.Position) * pose.at.Rotation, pose.aiming)
				lens.CFrame = torch.CFrame * CFrame.new(0, 0, -1.2)
			else
				figure.leftHand = wrist * CFrame.new(0, -1, 0)
			end
		end
		for _, part in parts do
			part.Transparency = 1 - pose.presence
		end
	end

	return figure
end

return GuardFigure
