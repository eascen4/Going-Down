-- Plays a scene animated in Blender: hands out his pose, the punch clock and the camera at any moment.
local EncodingService = game:GetService("EncodingService")
local shot = require(script.Parent:WaitForChild("ClockShot"))

export type Frame = {
	-- All of these are seen from the floor where the punch clock stood, with him facing -Z.
	chest: CFrame,
	clock: CFrame,
	camera: CFrame,
	view: number,
	-- How each joint is turned on its parent. His chest's is in `chest`.
	turns: { [string]: CFrame },
}
local GuardShot = {}

local data = EncodingService:Base64Decode(buffer.fromstring(shot.data))
local PLACE, TURN = 6, 8
local SIZE = 3 * PLACE + 2 * TURN + 2 + TURN * #shot.moving
assert(buffer.len(data) == SIZE * shot.frames, "ClockShot is damaged")
local cuts: { [number]: boolean } = {}
for _, frame in shot.cuts do
	cuts[frame] = true
end
local still: { [string]: CFrame } = {}
for name, q in shot.still :: { [string]: { number } } do
	still[name] = CFrame.new(0, 0, 0, q[1], q[2], q[3], q[4])
end

local function place(at: number): Vector3
	return Vector3.new(
		buffer.readi16(data, at),
		buffer.readi16(data, at + 2),
		buffer.readi16(data, at + 4)
	) / 1000
end
local function turned(at: number, where: Vector3?): CFrame
	local from = where or Vector3.zero
	local function read(index: number): number
		return buffer.readi16(data, at + 2 * index) / 32767
	end
	return CFrame.new(from.X, from.Y, from.Z, read(0), read(1), read(2), read(3))
end

-- `t` counts from the start of the scene. Between two frames it blends, but never across a cut.
function GuardShot.at(t: number): Frame
	local exact = math.clamp(t * shot.fps, 0, shot.frames - 1)
	local first = math.floor(exact)
	local share = exact - first
	local second = math.min(first + 1, shot.frames - 1)
	if cuts[first] then
		second = first
	end
	local a, b = first * SIZE, second * SIZE
	local function blend(turnAt: number, placeAt: number?): CFrame
		local from = turned(a + turnAt, if placeAt then place(a + placeAt) else nil)
		return from:Lerp(turned(b + turnAt, if placeAt then place(b + placeAt) else nil), share)
	end
	local turns = table.clone(still)
	local start = 3 * PLACE + 2 * TURN
	for index, name in shot.moving do
		turns[name] = blend(start + 2 + (index - 1) * TURN)
	end
	local view, later = buffer.readi16(data, a + start), buffer.readi16(data, b + start)
	return {
		chest = CFrame.new(place(a):Lerp(place(b), share)) * turns.Chest,
		clock = blend(2 * PLACE, PLACE),
		camera = blend(3 * PLACE + TURN, 2 * PLACE + TURN),
		view = (view + (later - view) * share) / 100,
		turns = turns,
	}
end

return GuardShot
