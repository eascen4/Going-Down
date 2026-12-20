-- The vending machine's shaking. Only moves what you see; the part you bump into stays still.
local RunService = game:GetService("RunService")

local KICK = 0.45
local model = workspace:WaitForChild("FloorOne"):WaitForChild("VendingMachine") :: Model
local base = CFrame.new(0, 0, -18)
local parts: { BasePart } = {}
local offsets: { CFrame } = {}
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") and part.Name ~= "Plinth" and part.Name ~= "FloorGlow" then
		table.insert(parts, part)
		local offset: CFrame = base:ToObjectSpace(part.CFrame)
		table.insert(offsets, offset)
	end
end
local light = model:WaitForChild("WindowTube"):WaitForChild("WindowLight") :: PointLight
local steady = light.Brightness

local Machine = { body = model:WaitForChild("Cabinet") :: BasePart }
local started, rattle, power = 0, 0, 0
local resting = true

local function place(at: CFrame)
	local cframes: { CFrame } = table.create(#parts, at)
	for index, offset in offsets do
		cframes[index] = at * offset
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Rattles for `seconds`, then kicks as the coins leave. Strength runs from 0 to 1.
function Machine.shake(seconds: number, strength: number)
	started, rattle, power = os.clock(), seconds, strength
	resting = false
end

RunService.PreRender:Connect(function()
	if resting then
		return
	end
	local t = os.clock() - started
	local after = t - rattle
	if after > KICK then
		resting = true
		light.Brightness = steady
		place(base)
		return
	end
	local size = 0.5 + power
	local tilt, hop, lean
	if after < 0 then
		local grow = t / rattle
		tilt = math.sin(t * 75) * math.rad(1.3) * size * grow
		lean = 0
		hop = math.abs(math.sin(t * 50)) * 0.07 * size * grow
	else
		local fade = (1 - after / KICK) ^ 2
		tilt = math.sin(after * 38) * math.rad(2.6) * size * fade
		lean = math.rad(2.2) * size * fade
		hop = 0.3 * size * math.sin(math.min(after / 0.2, 1) * math.pi)
		light.Brightness = steady * (1 + 0.8 * fade)
	end
	place(base * CFrame.new(0, hop, 0) * CFrame.Angles(lean, 0, tilt))
end)

return Machine
