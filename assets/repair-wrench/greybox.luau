-- Standalone size and pose reference for the repair wrench, outside the game's Rojo mapping.
-- build() returns unparented parts and their offsets from the right palm.
local function build()
	local wrench: { BasePart }, wrenchAt: { CFrame } = {}, {}
	local function piece(name: string, size: Vector3, at: CFrame, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name = "Study_" .. name
		part.Shape = shape or Enum.PartType.Block
		part.Size = size
		part.Color = Color3.fromRGB(172, 172, 172)
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		table.insert(wrench, part)
		table.insert(wrenchAt, at)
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
	band("Lip", -0.54, -0.42, 0.48, 0.36, 0.31)
	band("Grip", -0.42, 1.01, 0.44, 0.31, 0.31)
	band("Neck", 1.01, 1.98, 0.32, 0.25, 0.25)
	band("Shoulder", 1.98, 2.14, 0.38, 0.25, 0.34)
	band("Step", 2.14, 2.29, 0.42, 0.43, 0.46)
	slice("Frame", 2.29, 2.69, 0.46, -0.56, -0.24, -0.91, -0.24)
	slice("Frame", 2.29, 2.69, 0.46, 0.24, 0.56, 0.24, 0.91)
	piece("Wheel", Vector3.new(0.48, 0.40, 0.40), CFrame.new(0, 0, -2.49), Enum.PartType.Cylinder)
	band("Bridge", 2.69, 2.91, 0.46, 0.91, 0.96)
	slice("LeftJaw", 2.91, 3.10, 0.46, -0.96, -0.32, -0.93, -0.46)
	slice("RightJaw", 2.91, 3.10, 0.46, 0.32, 0.96, 0.46, 0.93)
	slice("LeftJaw", 3.10, 3.80, 0.46, -0.93, -0.46, -0.61, -0.49)
	slice("RightJaw", 3.10, 3.72, 0.46, 0.46, 0.93, 0.49, 0.61)
	return wrench, wrenchAt
end

-- Use the existing swing weight in Luggage. At full wind-up the wrench points straight.
local function carryYaw(busy: number): number
	return math.rad(-38) * (1 - busy)
end

return { build = build, carryYaw = carryYaw }
