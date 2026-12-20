-- Lamps fade out when the camera comes close, so a glowing shade or bulb never fills the screen.
-- Their light stays on; only what you see of the fittings fades.
local RunService = game:GetService("RunService")

-- Fully visible from this far away, in studs from the lamp's outline, gone at the near distance.
local FAR, NEAR = 4, 1

type Lamp = { parts: { BasePart }, box: CFrame, half: Vector3, shown: number }
local lamps: { Lamp } = {}

local floor = workspace:WaitForChild("FloorOne")
for _, groupName in { "Lamps", "CoolLights" } do
	for _, model in floor:WaitForChild(groupName):GetChildren() do
		if model:IsA("Model") then
			local parts = {}
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(parts, part)
				end
			end
			local box, size = model:GetBoundingBox()
			table.insert(lamps, { parts = parts, box = box, half = size / 2, shown = 1 })
		end
	end
end

RunService.PreRender:Connect(function()
	local camera = workspace.CurrentCamera.CFrame.Position
	for _, lamp in lamps do
		-- Distance from the camera to the nearest point of the lamp's box.
		local offset = lamp.box:PointToObjectSpace(camera)
		local outside = Vector3.new(
			math.max(math.abs(offset.X) - lamp.half.X, 0),
			math.max(math.abs(offset.Y) - lamp.half.Y, 0),
			math.max(math.abs(offset.Z) - lamp.half.Z, 0)
		)
		local shown = math.clamp((outside.Magnitude - NEAR) / (FAR - NEAR), 0, 1)
		if shown ~= lamp.shown then
			lamp.shown = shown
			for _, part in lamp.parts do
				part.LocalTransparencyModifier = 1 - shown
			end
		end
	end
end)
