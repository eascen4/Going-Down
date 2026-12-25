-- Local origin at the palm, jaws pointing along -Z.
local rgb = Color3.fromRGB
local steel, edge, red = rgb(186, 191, 201), rgb(234, 238, 245), rgb(170, 31, 48)
local function build(): Model
	local model = Instance.new("Model")
	model.Name = "RepairWrench"
	local finish = steel
	local function piece(name: string, size: Vector3, at: CFrame, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape or Enum.PartType.Block
		part.Size = size
		part.Color = finish
		part.Material = if finish == red then Enum.Material.SmoothPlastic else Enum.Material.Metal
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CFrame = at
		part.Parent = model
	end

	-- A slice has a left and right edge at each end. Triangular wedges fill the sloping edges.
	local function slice(
		name: string,
		bottom: number,
		tip: number,
		depth: number,
		l0: number,
		r0: number,
		l1: number,
		r1: number
	)
		local left, right = math.max(l0, l1), math.min(r0, r1)
		local mid = -(bottom + tip) / 2
		local length = tip - bottom
		assert(right >= left and length > 0, "Invalid wrench slice")
		if right > left then
			piece(
				name,
				Vector3.new(right - left, depth, length),
				CFrame.new((left + right) / 2, 0, mid)
			)
		end
		local function slope(a: number, b: number, outward: number)
			if a == b then
				return
			end
			local y = Vector3.xAxis * outward
			local z = if (a - b) * outward > 0 then Vector3.zAxis else -Vector3.zAxis
			local center = Vector3.new((a + b) / 2, 0, mid)
			piece(
				name,
				Vector3.new(depth, math.abs(a - b), length),
				CFrame.fromMatrix(center, y:Cross(z), y, z),
				Enum.PartType.Wedge
			)
		end
		slope(l0, l1, -1)
		slope(r0, r1, 1)
	end
	local function band(
		name: string,
		bottom: number,
		tip: number,
		depth: number,
		a: number,
		b: number
	)
		slice(name, bottom, tip, depth, -a, a, -b, b)
	end

	band("Heel", -0.70, -0.54, 0.34, 0.21, 0.27)
	finish = red
	band("Lip", -0.54, -0.42, 0.48, 0.36, 0.31)
	-- Rounded sides tangent to the flat center of the sleeve.
	band("Grip", -0.42, 1.01, 0.44, 0.09, 0.09)
	for _, x in { -0.09, 0.09 } do
		piece(
			"GripRoll",
			Vector3.new(1.43, 0.44, 0.44),
			CFrame.new(x, 0, -0.295) * CFrame.Angles(0, math.pi / 2, 0),
			Enum.PartType.Cylinder
		)
	end
	finish = edge
	for _, x in { -0.235, 0.235 } do
		piece("NeckEdge", Vector3.new(0.03, 0.31, 0.97), CFrame.new(x, 0, -1.495))
	end
	finish = steel
	band("Neck", 1.01, 1.98, 0.32, 0.22, 0.22)
	band("Shoulder", 1.98, 2.14, 0.38, 0.25, 0.34)
	band("Step", 2.14, 2.29, 0.42, 0.43, 0.46)
	finish = rgb(146, 154, 168)
	slice("Frame", 2.29, 2.69, 0.46, -0.56, -0.24, -0.91, -0.24)
	slice("Frame", 2.29, 2.69, 0.46, 0.24, 0.56, 0.24, 0.91)
	finish = rgb(46, 51, 62)
	band("Socket", 2.29, 2.69, 0.27, 0.24, 0.24)
	finish = rgb(200, 155, 67)
	piece("Wheel", Vector3.new(0.42, 0.34, 0.34), CFrame.new(0, 0, -2.49), Enum.PartType.Cylinder)
	finish = rgb(255, 211, 113)
	for i = 0, 3 do
		piece(
			"Rib",
			Vector3.new(0.067, 0.392, 0.392),
			CFrame.new((i - 1.5) * 0.105, 0, -2.49),
			Enum.PartType.Cylinder
		)
	end
	finish = steel
	band("Bridge", 2.69, 2.875, 0.46, 0.91, 0.95)
	finish = edge
	band("Seat", 2.875, 2.91, 0.46, 0.95, 0.96)
	-- A polished strip follows the contact surface of each jaw.
	finish = steel
	slice("LeftCheek", 2.91, 3.10, 0.46, -0.96, -0.32, -0.93, -0.46)
	slice("RightCheek", 2.91, 3.10, 0.46, 0.32, 0.96, 0.46, 0.93)
	slice("LeftJaw", 3.10, 3.80, 0.46, -0.93, -0.51, -0.61, -0.54)
	slice("RightJaw", 3.10, 3.72, 0.46, 0.51, 0.93, 0.54, 0.61)
	finish = edge
	slice("LeftBite", 3.10, 3.80, 0.46, -0.51, -0.46, -0.54, -0.49)
	slice("RightBite", 3.10, 3.72, 0.46, 0.46, 0.51, 0.49, 0.54)
	model.WorldPivot = CFrame.identity
	return model
end

-- Use the existing swing weight in Luggage. At full wind-up the wrench points straight.
local function carryYaw(busy: number): number
	return math.rad(-38) * (1 - busy)
end

return { build = build, carryYaw = carryYaw }
