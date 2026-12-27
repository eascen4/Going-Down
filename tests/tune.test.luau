local Balance = require("../src/shared/Balance")
local Tune = require("../src/shared/Tune")
local rules = Balance.music

-- Plays a stretch at 20 steps a second, and lists what starts and when.
type Started = { at: number, kind: string, phrase: number, floor: number }
local function run(tune: any, from: number, seconds: number, scene: any): { Started }
	local list = {}
	for step = 0, math.floor(seconds * 20) do
		local now = from + step / 20
		local news = tune:step(now, scene)
		if news.phrase then
			table.insert(
				list,
				{ at = now, kind = "phrase", phrase = news.phrase, floor = tune.floor }
			)
		end
		if news.answer then
			table.insert(
				list,
				{ at = now, kind = "answer", phrase = news.answer, floor = tune.floor }
			)
		end
	end
	return list
end
local function phrases(list: { Started }): { Started }
	local out = {}
	for _, item in list do
		if item.kind == "phrase" then
			table.insert(out, item)
		end
	end
	return out
end
local HOUR = 3600

-- The recordings: every phrase has a place in its file, and only floors two to four have a hint.
for number, floor in rules.floors do
	assert(#floor.phrases == 8, `floor {number} has {#floor.phrases} phrases`)
	assert((floor.hint ~= nil) == (number > 1), `hint on floor {number}`)
end

-- A visit starts with only the room, then the tone, then the first phrase.
local tune = Tune.new(rules, math.random)
tune:step(0, { floor = 1 })
assert(tune.level == 0, "sound before the room was heard")
local first = phrases(run(tune, 0.05, 20, { floor = 1 }))[1]
assert(first and first.at >= rules.wait and first.at < rules.wait + 3, "first phrase")
assert(tune.level == 1, "the tone never came in")

-- An hour on each floor.
for number = 1, 4 do
	tune = Tune.new(rules, math.random)
	local played = run(tune, 0, HOUR, { floor = number, ghost = false })
	local hints, since, heard = 0, 0, {}
	for index, item in played do
		assert(item.kind == "phrase", "the ghost answered before it was there")
		local before = played[index - 1]
		local isHint = item.phrase > 8
		if before then
			assert(before.phrase ~= item.phrase, "the same phrase twice in a row")
			local last = Tune.clip(rules, number, before.phrase)
			local rest = item.at - before.at - last.seconds
			assert(
				rest > rules.rest[1] - 0.1 and rest < rules.rest[2] + 0.1,
				`{rest} s between phrases`
			)
		else
			assert(not isHint, "a visit began with the waltz")
		end
		if isHint then
			assert(since >= rules.hintEvery[1] and since <= rules.hintEvery[2], "hint too soon")
			hints, since = hints + 1, 0
		else
			since += 1
			heard[item.phrase] = true
		end
	end
	assert(#heard == 8, `floor {number} never played some of its phrases`)
	assert((hints > 0) == (number > 1), `{hints} hints on floor {number}`)
end

-- The ghost repeats what the piano just played, late, and not each time. Only on floor one.
tune = Tune.new(rules, math.random)
local both = run(tune, 0, HOUR, { floor = 1, ghost = true })
local answers, last = 0, nil :: Started?
for _, item in both do
	if item.kind == "answer" then
		assert(last and item.phrase == last.phrase, "it answered something else")
		assert(math.abs(item.at - last.at - rules.answer.delay) < 0.1, "answer at the wrong time")
		answers += 1
	else
		last = item
	end
end
local share = #phrases(both) / answers
assert(share >= rules.answer.every[1] and share <= rules.answer.every[2] + 1, `1 in {share}`)
for _, item in run(Tune.new(rules, math.random), 0, HOUR, { floor = 3, ghost = true }) do
	assert(item.kind == "phrase", "the ghost answered on another floor")
end

-- A scene: it dies away, nothing starts and no answer comes, and then it starts afresh.
for _ = 1, 40 do
	tune = Tune.new(rules, math.random)
	local before = run(tune, 0, 60 + math.random() * 60, { floor = 1, ghost = true })
	local opener = before[1].phrase
	local dark = run(tune, 130, 40, { ghost = true })
	assert(#dark == 0, "played during a scene")
	assert(tune.level == 0 and tune.floor == nil, "still sounding in a scene")
	local back = phrases(run(tune, 170.05, 20, { floor = 1, ghost = true }))
	assert(back[1].at >= 170 + rules.wait, "back too soon")
	assert(back[1].phrase ~= opener, "two visits began the same way")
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

-- Badge rolls: quieter while they last, never silent, and the phrases keep coming.
tune = Tune.new(rules, math.random)
run(tune, 0, 20, { floor = 4 })
local rolling = run(tune, 20.05, 60, { floor = 4, rolling = true })
assert(math.abs(tune.level - rules.rolling.level) < 0.001, "not quieter during rolls")
assert(#rolling >= 2, "the piano stopped for the rolls")
run(tune, 80.1, 3, { floor = 4 })
assert(tune.level == 1, "still quiet after the rolls")

-- Nothing piles up when the device stops for a while.
tune = Tune.new(rules, math.random)
run(tune, 0, 20, { floor = 1, ghost = true })
assert(
	#phrases(run(tune, 500, 1, { floor = 1, ghost = true })) <= 1,
	"phrases on top of each other"
)

print("Background music: openings, gaps, hints, answers, scenes and badge rolls passed")
