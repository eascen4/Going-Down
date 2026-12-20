-- One hanging lamp dips briefly now and then. It never goes dark, so coins stay readable.
local CollectionService = game:GetService("CollectionService")

local function flicker(bulb: Instance)
	local light = bulb:WaitForChild("Pool") :: SpotLight
	local steady = light.Brightness
	while bulb.Parent do
		task.wait(math.random(9, 18))
		for _ = 1, math.random(2, 3) do
			light.Brightness = steady * 0.72
			task.wait(0.06)
			light.Brightness = steady
			task.wait(0.09)
		end
	end
end

CollectionService:GetInstanceAddedSignal("FlickerLamp"):Connect(flicker)
for _, bulb in CollectionService:GetTagged("FlickerLamp") do
	task.spawn(flicker, bulb)
end
