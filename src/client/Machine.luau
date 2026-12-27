-- The vending machine's shaking. Only moves what you see; the part you bump into stays still.
-- The movement is recorded, once at its weakest and once at its strongest, and mixed in between.
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Moves = require(Storage:WaitForChild("Shared"):WaitForChild("Moves"))
local shake = require(script.Parent:WaitForChild("moves"):WaitForChild("MachineShake"))

local model = workspace:WaitForChild("FloorOne"):WaitForChild("VendingMachine") :: Model
local base = CFrame.new(0, 0, -28)

-- What moves together: the machine itself, and each thing inside it that lags behind.
type Group = {
	weak: Moves.Track,
	strong: Moves.Track,
	origin: CFrame,
	parts: { BasePart },
	offsets: { CFrame },
}
local whole: Group = {
	weak = Moves.read(shake.weak.Machine, 7),
	strong = Moves.read(shake.strong.Machine, 7),
	origin = CFrame.new(),
	parts = {},
	offsets = {},
}
local groups: { [string]: Group } = { Machine = whole }
for name, at in shake.origins do
	groups[name] = {
		weak = Moves.read(shake.weak[name], 7),
		strong = Moves.read(shake.strong[name], 7),
		origin = CFrame.new(at[1], at[2], at[3]),
		parts = {},
		offsets = {},
	}
end
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") and part.Name ~= "Plinth" and part.Name ~= "FloorGlow" then
		local group = groups[part.Name] or whole
		table.insert(group.parts, part)
		local offset: CFrame = (base * group.origin):ToObjectSpace(part.CFrame)
		table.insert(group.offsets, offset)
	end
end

type Lamp = { light: Light, steady: number, weak: Moves.Track, strong: Moves.Track }
local lamps: { Lamp } = {}
for name, weak in shake.weakLight do
	local light = model:WaitForChild(name):FindFirstChildWhichIsA("Light")
	if light then
		table.insert(lamps, {
			light = light,
			steady = light.Brightness,
			weak = Moves.read(weak, 1),
			strong = Moves.read(shake.strongLight[name], 1),
		})
	end
end

local Machine = { body = model:WaitForChild("Cabinet") :: BasePart }
local FRAMES = #whole.weak - 1
local started, rattle, power, share = 0, 0, 0, 1
local REST, STEADY = { 0, 0, 0, 0, 0, 0, 1 }, { 1 }
local resting = true

local moving: { BasePart }, places: { CFrame } = {}, {}
local function draw(frame: number)
	local function now(weak: Moves.Track, strong: Moves.Track): { number }
		local row = Moves.mix(Moves.at(weak, frame), Moves.at(strong, frame), power)
		return if share < 1 then Moves.mix(if #row == 1 then STEADY else REST, row, share) else row
	end
	local function placed(group: Group): CFrame
		local at = now(group.weak, group.strong)
		return CFrame.new(at[1], at[2], at[3], at[4], at[5], at[6], at[7])
	end
	local body = base * placed(whole)
	for _, group in groups do
		local at = if group == whole then body else body * group.origin * placed(group)
		for index, part in group.parts do
			table.insert(moving, part)
			table.insert(places, at * group.offsets[index])
		end
	end
	workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moving)
	table.clear(places)
	for _, lamp in lamps do
		lamp.light.Brightness = lamp.steady
			* (if resting then 1 else now(lamp.weak, lamp.strong)[1])
	end
end

-- Rattles for `seconds`, then kicks as the coins leave. Strength runs from 0 to 1.
function Machine.shake(seconds: number, strength: number)
	started, rattle, power, share = os.clock(), seconds, strength, 1
	resting = false
end

-- A part of the weakest shake, at its own speed, with nothing falling out.
function Machine.shiver(part: number)
	started, rattle, power, share = os.clock(), shake.kick, 0, part
	resting = false
end

RunService.PreRender:Connect(function()
	if resting then
		return
	end
	-- The recording kicks at its own moment; before that it is stretched to fit the rattle.
	local t = os.clock() - started
	local at = if t < rattle then t / rattle * shake.kick else shake.kick + t - rattle
	local frame = math.min(at * shake.fps, FRAMES)
	resting = frame == FRAMES
	draw(frame)
end)

return Machine
