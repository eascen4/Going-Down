-- The Night Guard's fight: what the light catches, what the pillars hide, when the steps change
-- and where the punch clock goes.
local NightGuard = require("../src/shared/NightGuard")
local rules = require("../src/shared/Balance").nightGuard

local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local TICK = 0.05
type Fight = typeof(NightGuard.new(rules, math.random))
local function new(seed: number?): Fight
	math.randomseed(seed or 1)
	return NightGuard.new(rules, math.random)
end
-- Runs until this phase begins, with the player out of the light. Where `at` is given, they are there.
local function untilPhase(fight: Fight, kind: string, at: ((Fight) -> NightGuard.Spot?)?)
	for _ = 1, 20000 do
		if fight.phase.kind == kind then
			return
		end
		fight:advance(TICK, if at then at(fight) else nil)
	end
	error(`never reached {kind}`)
end
-- A player who follows the punch clock, standing a little deeper in the shadow.
local function worker(fight: Fight): NightGuard.Spot?
	local at = NightGuard.machineAt(rules, fight.phase, fight.elapsed)
	local pillar = at and at.pillar
	if at and pillar then
		local guard = NightGuard.guardAt(rules, fight.phase, fight.elapsed)
		return NightGuard.behind(rules, guard, fight.phase.pillars[pillar], 2)
	end
	return if at then { x = at.x, z = at.z } else nil
end
local function toLastStep(fight: Fight)
	untilPhase(fight, "circle", worker)
end

test("standing in the open costs a heart, and three lose the fight", function()
	local fight = new()
	assert(fight.hearts == 3, "expected fight.hearts == 3")
	untilPhase(fight, "sweep")
	local caught = 0
	for _ = 1, 20000 do
		local news = fight:advance(TICK, { x = 0, z = 0 })
		caught += if news.caught then 1 else 0
		-- Clear the pillars, so the middle is always open.
		fight.phase.pillars = {}
		if fight.phase.kind == "lost" then
			break
		end
	end
	assert(
		fight.phase.kind == "lost" and caught == 3 and fight.hearts == 0,
		"expected fight.phase.kind == 'lost' and caught =="
	)
	fight:advance(TICK, { x = 0, z = 0 })
	assert(fight.hearts == 0, "a lost fight stays lost")
end)

test("a heart is not lost twice in a row", function()
	local fight = new()
	toLastStep(fight)
	fight.phase.pillars = {}
	local seconds, last = 0, -math.huge
	while fight.phase.kind == "circle" do
		seconds += TICK
		if fight:advance(TICK, { x = 0, z = 0 }).caught then
			assert(seconds - last >= rules.mercySeconds, "caught again too soon")
			last = seconds
		end
	end
	assert(last > 0, "never caught")
end)

test("a stalled frame cannot count as continuous light", function()
	local fight = new()
	toLastStep(fight)
	fight.phase.pillars = {}
	local at = { x = 0, z = 0 }
	fight:advance(fight.phase.warn + 0.01, nil)
	assert(not fight:advance(0.25, at).caught, "one sample cost a heart")
	for _ = 1, 5 do
		fight:advance(TICK, at)
	end
	assert(fight.hearts == 2, "sustained light stopped hurting")
end)

test("a glimpse of the light costs nothing", function()
	local fight = new()
	toLastStep(fight)
	fight.phase.pillars = {}
	while not NightGuard.beamAt(rules, fight.phase, fight.elapsed).on do
		fight:advance(TICK, nil)
	end
	fight:advance(0.1, { x = 0, z = 0 })
	fight:advance(0.5, nil)
	fight:advance(0.1, { x = 0, z = 0 })
	assert(fight.hearts == 3, "expected fight.hearts == 3")
end)

test("finishing during a warning cancels the next sweep, but not one already on", function()
	local fight = new()
	untilPhase(fight, "sweep")
	local phase = fight.phase
	phase.done = phase.warn - 0.1
	assert(not NightGuard.beamAt(rules, phase, phase.warn + 0.1).on, "unwarned sweep")
	phase.done = phase.warn + 0.1
	assert(NightGuard.beamAt(rules, phase, phase.warn + 0.2).on, "cut off a sweep")
end)

test("every pillar hides you through a sweep", function()
	for seed = 1, 12 do
		for index = 1, rules.sweep.pillars do
			local fight = new(seed)
			untilPhase(fight, "sweep")
			while fight.phase.kind == "sweep" do
				local guard = NightGuard.guardAt(rules, fight.phase, fight.elapsed)
				local spot = NightGuard.behind(rules, guard, fight.phase.pillars[index], 2)
				assert(math.sqrt(spot.x ^ 2 + spot.z ^ 2) < rules.arena - 1, "outside the arena")
				fight:advance(TICK, spot)
			end
			assert(fight.hearts == 3, "caught behind a pillar")
		end
	end
end)

test("time alone changes nothing", function()
	local fight = new()
	for _ = 1, 6000 do
		fight:advance(TICK, nil)
		assert(
			fight.stage == 1 and fight.progress == 0 and fight.phase.kind ~= "turn",
			"moved on without work"
		)
	end
end)

test("work counts only beside the punch clock", function()
	local fight = new()
	untilPhase(fight, "calm")
	fight:advance(1, nil)
	local at = assert(NightGuard.machineAt(rules, fight.phase, fight.elapsed))
	fight:advance(TICK, { x = at.x + rules.workDistance + 1, z = at.z })
	assert(
		fight.progress == 0 and not fight.working,
		"expected fight.progress == 0 and not fight.workin"
	)
	fight:advance(TICK, { x = at.x + rules.workDistance - 1, z = at.z })
	assert(
		fight.working
			and math.abs(fight.progress - TICK * rules.marks[1] / rules.workSeconds[1]) < 1e-9,
		"expected fight.working and math.abs(fight.progres"
	)
end)

test("the steps follow the repair, in order, and he takes the punch clock once", function()
	for seed = 1, 20 do
		local fight = new(seed)
		local turns, last = 0, ""
		for _ = 1, 20000 do
			local kind = fight.phase.kind
			if kind ~= last then
				last = kind
				if kind == "turn" then
					turns += 1
				end
			end
			if kind == "sweep" then
				local breaks = fight.phase.breaks
				assert(breaks == (fight.stage == 2), "wrong sweep for this step")
				assert(
					fight.progress <= rules.marks[2] + 1e-9,
					"expected fight.progress <= rules.marks[2] + 1e-9"
				)
			elseif kind == "turn" or kind == "circle" then
				assert(fight.progress >= rules.marks[2] - 1e-9, "too early")
			elseif kind == "won" then
				break
			end
			fight:advance(TICK, worker(fight))
		end
		assert(fight.phase.kind == "won", "the repair never finished")
		assert(turns == 1, `he took it {turns} times`)
		assert(fight.progress == 1 and fight.hearts == 3, "caught beside the punch clock")
	end
end)

test(
	"a pillar breaks after hiding you once, and the punch clock moves to one still standing",
	function()
		for seed = 1, 20 do
			local fight = new(seed)
			while not (fight.phase.kind == "sweep" and fight.phase.breaks) do
				fight:advance(TICK, worker(fight))
			end
			local broken = 0
			while fight.phase.kind == "sweep" and not fight.phase.done do
				local news = fight:advance(TICK, worker(fight))
				broken += if news.broke then 1 else 0
				local at = NightGuard.machineAt(rules, fight.phase, fight.elapsed)
				local beam = NightGuard.beamAt(rules, fight.phase, fight.elapsed)
				if at and at.pillar and at.up == 1 and beam.warning then
					local pillar = fight.phase.pillars[at.pillar]
					assert(not pillar.broken, "moved to a broken pillar")
				end
			end
			assert(broken >= 1, "nothing broke")
		end
	end
)

test("a broken pillar no longer hides you", function()
	local guard, spot = { x = 0, z = -60 }, { x = 0, z = 10 }
	local pillar: NightGuard.Pillar = { x = 0, z = 0 }
	assert(
		NightGuard.hiding(rules, { pillar }, guard, spot, 1) == 1,
		"expected NightGuard.hiding(rules,  pillar , guard"
	)
	assert(
		NightGuard.hiding(rules, { { x = 0, z = 0, broken = 0.5 } }, guard, spot, 1) == nil,
		"expected NightGuard.hiding(rules,   x = 0, z = 0,"
	)
end)

test("while he circles, the punch clock stays in the shadow and the rest is lit", function()
	for seed = 1, 10 do
		local fight = new(seed)
		toLastStep(fight)
		local travelled, before = 0, nil :: NightGuard.Spot?
		while fight.phase.kind == "circle" do
			local phase, t = fight.phase, fight.elapsed
			local beam = NightGuard.beamAt(rules, phase, t)
			local guard = NightGuard.guardAt(rules, phase, t)
			if before then
				travelled += math.sqrt((guard.x - before.x) ^ 2 + (guard.z - before.z) ^ 2)
			end
			before = guard
			local at = NightGuard.machineAt(rules, phase, t)
			if beam.on then
				if at then
					assert(NightGuard.hiding(rules, phase.pillars, guard, at, t), "lit punch clock")
				end
				for turn = 0, 5 do
					local a = turn * math.pi / 3
					local edge = { x = math.cos(a) * rules.arena, z = math.sin(a) * rules.arena }
					assert(NightGuard.inBeam(rules, guard, beam, edge), "a dark edge to hide in")
				end
			end
			fight:advance(TICK, nil)
		end
		assert(travelled > 100, "he barely moved")
	end
end)

test("while he circles there is one pillar, and the punch clock stays up behind it", function()
	for seed = 1, 20 do
		local fight = new(seed)
		toLastStep(fight)
		local wasUp = false
		while fight.phase.kind == "circle" do
			local phase, t = fight.phase, fight.elapsed
			assert(#phase.pillars == 1, `{#phase.pillars} pillars`)
			local at = NightGuard.machineAt(rules, phase, t)
			local up = at ~= nil and at.up == 1
			local lastEnds = phase.warn + #phase.ways * (phase.each + phase.gap) - phase.gap
			assert(up or not wasUp or t >= lastEnds, "it sank between two laps")
			wasUp = wasUp or up
			fight:advance(TICK, nil)
		end
		assert(wasUp, "it never came up")
	end
end)

test("the whole punch clock fits in a pillar's shadow", function()
	local half = 1.2
	for _, near in { rules.ring - 25, rules.ring + 25 } do
		local guard, pillar: NightGuard.Pillar = { x = 0, z = -near }, { x = 0, z = 0 }
		local at = NightGuard.behind(rules, guard, pillar, 0)
		for _, side in { -half, half } do
			local edge = { x = at.x + side, z = at.z }
			assert(NightGuard.hiding(rules, { pillar }, guard, edge, 1), "it sticks out")
		end
	end
end)

test("he takes the punch clock from right behind it, then is gone to another place", function()
	local turn = rules.turn
	local grabs = turn.dark + turn.reach
	local leaves = grabs + turn.rip + turn.loom
	for seed = 1, 20 do
		local fight = new(seed)
		untilPhase(fight, "turn", worker)
		local phase = fight.phase
		assert(math.abs(phase.seconds - leaves - turn.blind) < 1e-9, "wrong length")
		local function away(t: number): number
			local guard = NightGuard.guardAt(rules, phase, t)
			return math.sqrt((guard.x - phase.spot.x) ^ 2 + (guard.z - phase.spot.z) ^ 2)
		end
		assert(away(turn.dark - 0.01) > 20, "he should still be far away in the dark")
		assert(away(turn.dark + 0.01) < 6 and away(leaves - 0.01) < 6, "not beside it")
		assert(away(leaves + 0.01) > 20, "he should be gone")
		assert(NightGuard.machineAt(rules, phase, grabs - 0.01), "gone before he takes it")
		assert(not NightGuard.machineAt(rules, phase, grabs + 0.01), "still on the floor")
		local before = NightGuard.guardAt(rules, phase, phase.seconds)
		while fight.phase == phase do
			assert(not NightGuard.beamAt(rules, phase, fight.elapsed).on, "lit during the scene")
			fight:advance(TICK, { x = 0, z = 0 })
		end
		assert(fight.hearts == 3, "hurt during the scene")
		local after = NightGuard.guardAt(rules, fight.phase, 0)
		assert(math.abs(before.x - after.x) + math.abs(before.z - after.z) < 1e-6, "he jumped")
	end
end)

test("pillars rise one ring at a time, and stand before the light comes", function()
	local fight = new()
	untilPhase(fight, "sweep")
	local phase = fight.phase
	local pillar, last, rests = phase.pillars[1], 0, 0
	for step = 0, 200 do
		local t = step / 200 * rules.riseSeconds
		local up = NightGuard.pillarUp(rules, phase, pillar, t)
		assert(up >= last - 1e-9 and up <= 1, "it sank while rising")
		if t < rules.markSeconds then
			assert(up == 0, "up before its marks")
		elseif up == last and up > 0 and up < 1 then
			rests += 1
			assert(math.abs(up * rules.pillarRings % 1) < 1e-6, "it rested between two rings")
		end
		last = up
	end
	assert(rests > 20 and last == 1, "it never rested")
	assert(rules.riseSeconds < math.min(rules.sweep.warn, rules.breaking.warn) - 1, "too late")
	assert(NightGuard.pillarUp(rules, phase, pillar, phase.seconds) == 0, "still up at the end")
end)

test("each step takes its own time to repair", function()
	local fight = new()
	local worked = { 0, 0, 0 }
	for _ = 1, 20000 do
		local stage = fight.stage
		fight:advance(TICK, worker(fight))
		if fight.working then
			worked[stage] += TICK
		end
		if fight.phase.kind == "won" then
			break
		end
	end
	for stage, seconds in worked do
		assert(math.abs(seconds - rules.workSeconds[stage]) < 0.2, `step {stage}: {seconds}`)
	end
end)

test("the last step lasts into his third and fastest lap, even without a mistake", function()
	for seed = 1, 20 do
		local fight = new(seed)
		toLastStep(fight)
		local circle = rules.circle
		local third = circle.warn + 2 * (circle.seconds + circle.gap)
		local ended = 0
		while fight.phase.kind == "circle" do
			ended = fight.elapsed
			fight:advance(TICK, worker(fight))
		end
		assert(fight.phase.kind == "won", "it should still be possible in one go")
		assert(ended > third + 2 and ended < third + circle.seconds, `won after {ended}`)
	end
end)

test("the music follows the fight, faster with each lap, and dies with the lights", function()
	local fight = new()
	local order = {}
	for _ = 1, 20000 do
		local track = NightGuard.trackAt(rules, fight.phase, fight.elapsed) or "silence"
		if track ~= order[#order] then
			table.insert(order, track)
		end
		if fight.phase.kind == "won" then
			break
		end
		fight:advance(TICK, worker(fight))
	end
	local heard = table.concat(order, " ")
	assert(string.find(heard, "^silence calm sweep calm") ~= nil, heard)
	assert(string.find(heard, "breaking", 1, true) ~= nil, heard)
	assert(string.find(heard, "silence lap%-1 lap%-2 lap%-3 silence$") ~= nil, heard)
end)

test("a lap's music starts as the lap before it ends", function()
	local fight = new()
	toLastStep(fight)
	local circle = rules.circle
	local first = circle.warn + circle.seconds
	assert(NightGuard.trackAt(rules, fight.phase, first - 0.1) == "lap-1", "too early")
	assert(NightGuard.trackAt(rules, fight.phase, first + 0.1) == "lap-2", "too late")
end)

test("the entrance is harmless, brings the waltz and ends in the first calm", function()
	local fight = new()
	while fight.phase.kind == "enter" do
		local phase, t = fight.phase, fight.elapsed
		local track = if t >= rules.enter.waltz then "calm" else nil
		assert(NightGuard.trackAt(rules, phase, t) == track, `the wrong music at {t}`)
		assert(NightGuard.machineAt(rules, phase, t) == nil, "the punch clock is out already")
		local beam = NightGuard.beamAt(rules, phase, t)
		assert(not beam.on and not beam.warning, "his light is on already")
		local guard = NightGuard.guardAt(rules, phase, t)
		assert(math.abs(guard.x) < 0.01 and guard.z < 0, "he isn't in front of the giant clock")
		fight:advance(TICK, { x = 0, z = 0 })
	end
	assert(fight.phase.kind == "calm", `it went on with {fight.phase.kind}`)
	assert(NightGuard.trackAt(rules, fight.phase, 0) == "calm", "no waltz with his first move")
	assert(fight.hearts == 3 and fight.progress == 0, "something happened in the entrance")
end)
test("the entrance can be skipped, and nothing else can", function()
	local fight = new()
	fight:advance(TICK, { x = 0, z = 36 })
	assert(fight:skip() and fight.phase.kind == "calm", "can't skip the start")
	assert(not fight:skip() and fight.phase.kind == "calm", "skipped the calm")
	fight:restart()
	for _ = 1, 20 / TICK do
		fight:advance(TICK, { x = 0, z = 36 })
	end
	assert(fight:skip() and fight.phase.kind == "calm", "can't skip his turn")
	untilPhase(fight, "sweep")
	assert(not fight:skip() and fight.phase.kind == "sweep", "skipped an attack")
end)
test("a new fight starts from the beginning", function()
	local fight = new()
	toLastStep(fight)
	fight:restart()
	assert(
		fight.phase.kind == "enter" and fight.hearts == 3,
		"expected fight.phase.kind == 'enter' and fight.he"
	)
	assert(
		fight.progress == 0 and fight.stage == 1,
		"expected fight.progress == 0 and fight.stage == 1"
	)
end)
-- The animation and its sound are fixed recordings, so the scene's timing can't change without them.
test("the scene from Blender lasts until his flashlight blinds you", function()
	local shot = require("../src/client/ClockShot")
	local turn = rules.turn
	local lasts = (shot.frames - 1) / shot.fps
	assert(
		math.abs(lasts - (turn.dark + turn.reach + turn.rip + turn.loom)) < 1e-6,
		`it lasts {lasts} seconds`
	)
	local second = shot.cuts[1] / shot.fps
	assert(second < turn.dark and second > turn.dark - 0.05, `it first cuts at {second}`)
end)
test("the entrance from Blender lasts as long as the phase", function()
	local shot = require("../src/client/EntranceShot")
	local lasts = (shot.frames - 1) / shot.fps
	assert(math.abs(lasts - rules.enter.seconds) < 1e-6, `it lasts {lasts} seconds`)
	assert(math.abs(shot.marks.waltz - rules.enter.waltz) < 1e-6, "the waltz is off")
	assert(shot.first > shot.cuts[4], "he is there before the light")
end)

test(
	"the ending from Blender lasts until the next try, and nothing in it is out of order",
	function()
		local shot = require("../src/client/EndingShot")
		local lasts = (shot.frames - 1) / shot.fps
		assert(math.abs(lasts - rules.wonSeconds) < 1e-6, `it lasts {lasts} seconds`)
		local marks = shot.marks
		local strike = (shot.cuts[1] + 1) / shot.fps
		assert(math.abs(marks.strike - strike) < 1e-6, "it doesn't strike six on the cut")
		local before = 0
		for _, name in
			{
				"drop",
				"land",
				"rush",
				"strike",
				"stamp",
				"cap",
				"white",
				"unlock",
				"open",
				"line",
				"nod",
				"black",
			}
		do
			assert(marks[name] > before, `{name} comes too early`)
			before = marks[name]
		end
		assert(marks.black <= lasts, "it ends before the picture is black")
		assert(#shot.steps == 12, `he takes {#shot.steps} steps`)
	end
)
test("only his entrance and his ending can be skipped", function()
	local fight = new()
	toLastStep(fight)
	assert(not fight:skip(), "skipped his last attack")
	while fight.phase.kind ~= "won" do
		fight:advance(TICK, worker(fight))
	end
	assert(fight:skip(), "can't skip the ending")
	assert(fight.phase.kind == "enter" and fight.progress == 0, "the next try didn't begin")
end)

assert(failures == 0, `{failures} failed`)
