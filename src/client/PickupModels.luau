-- Copies of the models that scripts throw about: coins, keys and belongings. They are saved in
-- ReplicatedStorage.Pickups, each standing on its own place, and move as a list of parts.
local models = game:GetService("ReplicatedStorage"):WaitForChild("Pickups")

local PickupModels = {}

-- The parts of a new copy and where each sits in the model. Parent them yourself.
function PickupModels.make(name: string, size: number?): ({ BasePart }, { CFrame })
	local model = models:WaitForChild(name) :: Model
	local home = model:GetPivot()
	local scale = size or 1
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	for _, saved in model:GetChildren() do
		if saved:IsA("BasePart") then
			local part = saved:Clone()
			part.Size *= scale
			local offset: CFrame = home:ToObjectSpace(saved.CFrame)
			table.insert(parts, part)
			table.insert(offsets, offset.Rotation + offset.Position * scale)
		end
	end
	return parts, offsets
end

return PickupModels
