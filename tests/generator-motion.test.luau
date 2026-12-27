-- How the generator shakes, and what its gauges show. Only looks: the server decides what is found.
local GeneratorMotion = require("../src/shared/GeneratorMotion")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.02
end

-- Runs it for a while with a bulb due every `wait` seconds, like the client does.
local function run(seconds: number, wait: number, cranking: boolean)
	local motion = GeneratorMotion.new()
	local pose, find = nil, 0
	local since = 0
	local lowest, highest, hop = 1, -1, 0
	for _ = 1, seconds * 60 do
		since += if cranking then 1 / 60 else 0
		if since >= wait then
			since -= wait
			find += 1
			motion:found()
		end
		pose = motion:step(1 / 60, if cranking then 1 else 0, since / wait, wait)
		lowest, highest = math.min(lowest, pose.cup), math.max(highest, pose.cup)
		hop = math.max(hop, pose.y)
		for index, needle in pose.needles do
			assert(needle >= 0 and needle <= 1.02, `needle {index} left its dial: {needle}`)
		end
	end
	return assert(pose, "did not run"), lowest :: number, highest :: number, hop :: number, find
end

local still = run(3, 4, false)
assert(still.turn == 0 and still.drum == 0, "turns by itself")
assert(near(still.cup, 0) and near(still.x, 0) and near(still.y, 0), "moves by itself")
for index, needle in still.needles do
	assert(near(needle, 0), `needle {index} is not dead before cranking`)
end

for _, wait in { 4, 3, 2.2, 1.6 } do
	local _, lowest, highest, hop, finds = run(13, wait, true)
	assert(finds >= 3, "found nothing")
	assert(lowest < -0.12, "the cup is not drawn down")
	assert(highest > 0.1, "the cup does not snap up")
	assert(hop > 0.03 and hop < 0.12, `hops {hop} studs`)
end

-- The middle needle climbs to the next bulb.
local function closeAt(done: number): number
	return GeneratorMotion.new():step(0.5, 1, done, 4).needles[1] or 0
end
local early, late = closeAt(0.1), closeAt(0.9)
assert(late > early + 0.4, "the needle does not show how close the bulb is")

-- A faster crank turns faster, by as much as before.
local slow, fast = run(2, 4, true), run(2, 1.6, true)
assert(fast.turn > slow.turn * 1.4, "a faster crank is not faster")

-- Letting go, it comes to rest.
local motion = GeneratorMotion.new()
for _ = 1, 240 do
	motion:step(1 / 60, 1, 0.5, 4)
end
for _ = 1, 1200 do
	motion:step(1 / 60, 0, 0.5, 4)
end
local pose = motion:step(1 / 60, 0, 0.5, 4)
assert(near(pose.needles[1], 0) and near(pose.needles[2], 0), "the gauges stay alive")
assert(near(pose.cup, 0) and motion:resting(), "never comes to rest")
print("generator motion: ok")
