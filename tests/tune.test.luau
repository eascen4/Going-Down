local Balance = require("../src/shared/Balance")
local Tune = require("../src/shared/Tune")
local rules = Balance.music

-- Plays a stretch at 20 steps a second, and lists where the music starts and when.
type Started = { at: number, from: number, floor: number }
local function run(tune: any, from: number, seconds: number, scene: any): { Started }
	local list = {}
	for step = 0, math.floor(seconds * 20) do
		local now = from + step / 20
		local start = tune:step(now, scene)
		if start then
			table.insert(list, { at = now, from = start, floor = tune.floor })
		end
	end
	return list
end

-- Every floor of layer one has its own piece, with a few places to come in.
assert(#rules.floors == 4, `{#rules.floors} pieces`)
for number, piece in rules.floors do
	assert(#piece.starts >= 2, `floor {number} always starts the same way`)
	for _, start in piece.starts do
		assert(start >= 0 and start < piece.seconds - 10, `floor {number} starts at {start}`)
	end
end

-- A visit starts with only the room. Then the piece comes in and goes on for as long as they stay.
for number, piece in rules.floors do
	local tune = Tune.new(rules, math.random)
	local played = run(tune, 0, 3600, { floor = number })
	assert(#played == 1, `floor {number} started {#played} times in an hour`)
	assert(played[1].at >= rules.wait and played[1].at < rules.wait + 0.2, "at the wrong time")
	assert(table.find(piece.starts, played[1].from), `came in at {played[1].from}`)
	assert(tune.level == 1, "it never came in fully")
end

-- The ghost's piano is only there with the ghost, on floor one, and comes in softly.
local tune = Tune.new(rules, math.random)
run(tune, 0, 20, { floor = 1 })
assert(tune.answer == 0, "the ghost answered before it was there")
tune:step(20.05, { floor = 1, ghost = true })
assert(tune.answer < 0.2, "the ghost's piano came in with a jolt")
run(tune, 20.1, 5, { floor = 1, ghost = true })
assert(tune.answer == 1, "the ghost never answers")
tune = Tune.new(rules, math.random)
run(tune, 0, 60, { floor = 3, ghost = true })
assert(tune.answer == 0, "the ghost answered on another floor")

-- A scene: it dies away and stays away, and then it comes in at another place.
for _ = 1, 40 do
	tune = Tune.new(rules, math.random)
	local first = run(tune, 0, 60, { floor = 1 })[1]
	assert(#run(tune, 60.05, 40, {}) == 0, "it started during a scene")
	assert(tune.level == 0 and tune.floor == nil, "still sounding in a scene")
	local back = run(tune, 100.1, 20, { floor = 1 })
	assert(#back == 1 and back[1].at >= 100 + rules.wait, "back too soon")
	assert(back[1].from ~= first.from, "two visits began the same way")
end

-- Straight from one floor to the next, the old floor is gone before the new one starts.
tune = Tune.new(rules, math.random)
run(tune, 0, 30, { floor = 1 })
for _, item in run(tune, 30.05, 30, { floor = 2 }) do
	assert(item.floor == 2 and item.at > 30 + rules.wait, "two floors at once")
end

-- The Teleport ride takes about a second, and is on the other floor halfway. The old floor's music is
-- gone before its doors open.
tune = Tune.new(rules, math.random)
run(tune, 0, 20, { floor = 4 })
run(tune, 20.05, 0.4, {})
run(tune, 20.5, 0.45, { left = true })
assert(tune.level == 0, `still at {tune.level} when the doors open`)

-- Badge rolls: quieter while they last, never silent, and it doesn't start over.
tune = Tune.new(rules, math.random)
run(tune, 0, 20, { floor = 4 })
assert(#run(tune, 20.05, 60, { floor = 4, rolling = true }) == 0, "the rolls started it over")
assert(math.abs(tune.level - rules.rolling.level) < 0.001, "not quieter during rolls")
run(tune, 80.1, 3, { floor = 4 })
assert(tune.level == 1, "still quiet after the rolls")

print("Background music: starts, the ghost, scenes, rides and badge rolls passed")
