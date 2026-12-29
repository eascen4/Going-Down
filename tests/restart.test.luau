-- Beating the Night Guard: it pays once, starts a new run from the lobby, and keeps what lasts.
local Balance = require("../src/shared/Balance")
local Moments = require("../src/shared/Moments")
local NightGuard = require("../src/shared/NightGuard")
local Saves = require("../src/shared/Saves")
local Session = require("../src/shared/Session")
local found, module = pcall(function()
	return require("../src/shared/Restart") :: any
end)
-- Until it exists, every test that needs it fails by itself.
local Restart: any = if found then module else {}
local pay: any = (Balance :: any).restart or {}

local failures = 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		print(`ok    {name}`)
	else
		failures += 1
		print(`FAIL  {name}\n      {problem}`)
	end
end

test("a repeated loading message cannot restart the hotel during a win", function()
	assert(Session.canStart(true, true, false, false), "cannot start normally")
	assert(not Session.canStart(true, true, true, false), "started during ending")
end)

local NOW = 1000000
local KINDS = { "trainee", "porter", "sweeper", "bellhop", "housekeeper" }

-- A player at the end of layer one, with this many kinds of badges.
local function ready(kinds: number): any
	local data: any = Moments.save("badges", NOW)
	data.three.keys = 77
	data.pile, data.size, data.drops = 500, 10, 12
	for index = 1, kinds do
		data.four.badges[KINDS[index]] = index
	end
	data.four.worn = if kinds > 0 then KINDS[kinds] else nil
	assert(Saves.valid(data), "the test's own save is refused")
	return data
end
-- The same player, back there in a later run.
local function again(after: any): any
	local data = ready(5)
	data.run = after.run
	assert(Saves.valid(data), "a save from a later run is refused")
	return data
end

test("the first win pays a few tokens and starts the run over", function()
	local after = Restart.win(ready(5), NOW)
	assert(after and Saves.valid(after), "no save that can be loaded")
	assert(pay.firstTokens > 0 and after.run.tokens == pay.firstTokens, "tokens")
	assert(after.run.wins == 1, "wins")
	assert(after.cash == 0 and after.pile == 0 and after.size == 0, "coins stayed")
	assert(after.three.keys == 0, "keys stayed")
	for key, level in after.levels do
		assert(level == 1, `{key} stayed bought`)
	end
	assert(not after.repaired and not after.pending and not after.three.paid, "a repair stayed")
	assert(after.highest == 1, "floors stayed open")
	assert(after.at == 0, "not in the lobby")
end)

test("muting music survives a win and a rejoin", function()
	local data = ready(5)
	data.musicOff = true
	assert(Saves.new(Restart.win(data, NOW)).musicOff, "win unmuted music")
end)

test("badges and the worn one stay", function()
	local after = Restart.win(ready(5), NOW)
	assert(after.four.worn == "housekeeper", "the worn badge is gone")
	for index, key in KINDS do
		assert(after.four.badges[key] == index, `{key} is gone`)
	end
end)

test("every bulb found in an earlier run counts once from the start", function()
	local before = ready(5)
	before.bulbs.guard, before.bulbs.window = 0, 0
	local state = Saves.new(Restart.win(before, NOW))
	for _, bulb in Balance.floorTwo.bulbs do
		local lit = (state :: any).run.lit[bulb.key] == true
		assert(lit == (before.bulbs[bulb.key] > 0), `{bulb.key} has the wrong light`)
		assert(state.generator:count(bulb.key) == (if lit then 1 else 0), `{bulb.key} count`)
	end
	assert(state.generator:coinBoost() > 1 and state.floor.coinBoost > 1, "no boost")
	-- They are saved with the rest, and more of the same add to them.
	local data: any = Saves.snapshot(state, NOW)
	assert(Saves.valid(data) and data.highest == 1, "refused, or a floor opened by itself")
	assert(Saves.new(data).generator:count("service") == 1, "it grew by coming back")
	data.at, data.repaired, data.highest, data.bulbs.service = 2, true, 2, 2
	assert(Saves.valid(data), "refused on floor two")
	assert(Saves.new(data).generator:count("service") == 2, "a found one was lost")
	-- On floor two, before the first bulb of this run.
	data.highest, data.bulbs.service = 1, 1
	assert(Saves.valid(data), "refused before this run's first bulb")
end)

test("a run that began before bulbs counted gets them when it loads", function()
	local data: any = Restart.win(ready(5), NOW)
	for key in data.bulbs do
		data.bulbs[key] = 0
	end
	assert(Saves.valid(data), "an older save is refused")
	assert(Saves.new(data).generator:count("moth") == 1, "still nothing")
end)

test("a bulb lit in an earlier run stays lit after the next win", function()
	local data = again(Restart.win(ready(5), NOW))
	data.bulbs.moth = 0
	data.bulbs.guard = 1
	local after = Restart.win(data, NOW)
	assert(after.run.lit.moth and after.run.lit.guard, "a light went out")
end)

test("later wins add their own pay", function()
	local first = Restart.win(ready(5), NOW)
	local second = Restart.win(again(first), NOW)
	assert(second.run.wins == 2, "wins")
	assert(second.run.tokens == pay.firstTokens + pay.tokens, "tokens")
end)

test("a win can't be paid twice", function()
	local after = Restart.win(ready(5), NOW)
	assert(Restart.win(after, NOW) == nil, "paid again without a new fight")
	local loaded = Saves.snapshot(Saves.new(after), NOW)
	assert(Restart.win(loaded, NOW) == nil, "paid again after coming back")
end)

test("nobody wins without floor four and five different badges", function()
	assert(Restart.win(ready(5), NOW), "five badges are not enough")
	local four = ready(4)
	four.four.badges.trainee = 500
	assert(Restart.win(four, NOW) == nil, "many of one kind counted as five kinds")
	local early: any = Moments.save("gate", NOW)
	early.four = ready(5).four
	assert(Restart.win(early, NOW) == nil, "won from floor three")
end)

test("the win leaves the save it came from alone", function()
	local before = ready(5)
	local same = ready(5)
	Restart.win(before, NOW)
	assert(before.cash == same.cash and before.run == nil, "the old save changed")
	assert(
		before.levels.coins == same.levels.coins and before.bulbs.moth == same.bulbs.moth,
		"it changed"
	)
end)

test("the new run survives leaving and coming back", function()
	local after = Restart.win(ready(5), NOW)
	local back: any = Saves.snapshot(Saves.new(after), NOW)
	assert(Saves.valid(back), "refused")
	assert(back.at == 0 and back.highest == 1, "not back in the lobby")
	assert(back.run.tokens == after.run.tokens and back.run.wins == 1, "tokens or wins")
	assert(back.run.lit.service and back.run.lit.moth, "lights")
end)

test("the ghost is already sweeping, also while away", function()
	local after = Restart.win(ready(5), NOW)
	local state = Saves.new(after)
	assert(state.luggage.sweeper, "no ghost")
	assert(Saves.payAway(state, after, NOW + 3600) > 0, "it earned nothing while away")
	assert(Saves.payAway(Saves.new(after), after, NOW + 5) == 0, "paid for the ending")
end)

test("the gate still costs keys in a new run", function()
	local state = Saves.new(Restart.win(ready(5), NOW))
	local gate = state.luggage
	local function unlock(): boolean
		gate:beginHold(0)
		return gate:finishHold(Balance.repair.hold, Balance.repair)
	end
	gate.keys = Balance.floorThree.gateCost - 1
	assert(not unlock(), "opened without enough keys")
	gate.keys = Balance.floorThree.gateCost
	assert(unlock() and gate.keys == 0, "can't be opened again")
	gate.keys = Balance.floorThree.gateCost
	assert(not unlock(), "paid twice in one run")
end)

test("saves from before this update still load, with no wins", function()
	local old = ready(5)
	local state: any = Saves.new(old)
	assert(state.run.wins == 0 and state.run.tokens == 0, "it has wins or tokens")
	assert(Saves.valid(Saves.snapshot(state, NOW)), "it can't be saved")
end)

test("impossible saves are refused", function()
	local function refused(change: (any) -> ()): boolean
		local data = Restart.win(ready(5), NOW)
		change(data)
		return not Saves.valid(data)
	end
	assert(
		refused(function(d)
			d.run.tokens = -1
		end),
		"negative tokens"
	)
	assert(
		refused(function(d)
			d.run.wins = 0
		end),
		"tokens without a win"
	)
	assert(
		refused(function(d)
			d.run.lit.disco = true
		end),
		"a bulb that doesn't exist"
	)
	assert(
		refused(function(d)
			d.run = nil
		end),
		"in the lobby without a win"
	)
end)

test("a failed save loses nothing, and saving again pays once", function()
	local before = ready(5)
	local record = Session.claim({ version = 1, expires = 0, data = before }, "a", 0)
	assert(record, "no session")
	local after = Restart.win(before, NOW)
	-- The write never arrived: the save from before the win is whole, and he can be fought again.
	local later = Session.claim(record, "b", 10000)
	assert(
		later and later.data == before and Restart.win(later.data, NOW),
		"the old save is broken"
	)
	-- It arrived but the answer was lost, so the same save is written again.
	local once = Session.write(record, "a", after, 1, false)
	local twice: any = Session.write(once, "a", after, 2, false)
	assert(twice and twice.data.run.tokens == pay.firstTokens, "paid twice")
	-- A server that lost the player can't bring the old run back.
	local moved = Session.claim(twice, "b", 10000)
	assert(not Session.write(moved, "a", before, 10001, true), "the old run came back")
end)

-- Holds floor four's call button and rides down, if it lets them.
local T = Balance.repair
local function repair(state: any): boolean
	state.badges:beginHold(10)
	if not state.badges:finishHold(10 + T.hold, T) then
		return false
	end
	assert(state.badges:ride(Balance.laterRepair.rideSeconds + 0.1), "no ride down")
	return Restart.reach(state)
end

test("five different badges let the player fix floor four's elevator, once", function()
	local state: any = Saves.new(ready(4))
	assert(not repair(state) and state.trip.highest == 4, "fixed with four")
	local five: any = Saves.new(ready(5))
	assert(not Restart.reach(five) and five.trip.highest == 4, "open before the repair")
	five.badges:beginHold(10)
	five.badges:endHold(10.3)
	assert(not five.badges:finishHold(11, T), "a short hold was enough")
	local coins = five.floor.cash
	assert(repair(five) and five.trip.highest == 5, "still shut after the repair")
	assert(five.floor.cash == coins, "it cost coins")
	assert(not repair(five) and not Restart.reach(five), "it was fixed twice")
end)

test("the ride down ends once, after the film", function()
	local state: any = Saves.new(ready(5))
	assert(not state.badges:ride(100), "a ride without a repair")
	state.badges:beginHold(10)
	assert(state.badges:finishHold(10 + T.hold, T) and state.badges.riding, "no ride")
	local seconds = Balance.laterRepair.rideSeconds
	assert(not state.badges:ride(seconds - 0.1), "too early")
	assert(state.badges:ride(0.2) and not state.badges:ride(10), "not once")
end)

test("the repair is saved, and leaving during the ride only means fixing it again", function()
	local state: any = Saves.new(ready(5))
	state.badges:beginHold(10)
	state.badges:finishHold(10 + T.hold, T)
	local early: any = Saves.new(Saves.snapshot(state, NOW))
	assert(not Restart.reach(early) and repair(early), "it can't be fixed again")
	local data: any = Saves.snapshot(early, NOW)
	assert(Saves.valid(data), "refused")
	assert(Restart.reach(Saves.new(data)), "shut after coming back")
	data.four.badges.trainee = nil
	assert(not Saves.valid(data), "fixed with four badges is allowed")
end)

test("a new run needs the repair again, but not the badges", function()
	local state: any = Saves.new(ready(5))
	repair(state)
	local after = Restart.win(Saves.snapshot(state, NOW), NOW)
	assert(after and Saves.valid(after), "no new run")
	local later: any = Saves.new(again(after))
	assert(not Restart.reach(later), "open without the repair")
	assert(repair(later), "the badges no longer count")
end)

test("leaving during the fight brings the player back to floor four", function()
	local state = Saves.new(ready(5))
	repair(state)
	assert(state.trip:leave(5), "no way down")
	state.trip:arrive()
	local data = Saves.snapshot(state, NOW)
	assert(Saves.valid(data), "refused")
	assert(data.at == 4 and data.highest == 4, "not on floor four")
	assert(Restart.win(data, NOW), "he can't be beaten from there")
end)

-- His fight, already in its ending.
local function beaten(): any
	local fight: any = NightGuard.new(Balance.nightGuard, math.random)
	fight:restart()
	assert(not fight:takeWin(), "won before the fight")
	fight:win()
	return fight
end
test("reset before the strike cancels that win and the retry pays once", function()
	local fight = beaten()
	fight:advance(pay.strike - 0.01, nil)
	fight:restart()
	assert(not fight:takeWin(), "the reset paid")
	fight:win()
	fight:advance(pay.strike, nil)
	assert(fight:takeWin() and not fight:takeWin(), "retry did not pay exactly once")
	fight:turnBack()
	assert(fight.phase.kind == "back" and not fight:takeWin(), "retry failed to turn back")
end)

test("Leave accepted before Skip cancels the ending", function()
	local state = Saves.new(ready(5))
	state.trip:open(pay.floor)
	state.trip:ride(pay.floor)
	assert(Restart.beaten(state, NOW), "cannot win in the arena")
	assert(state.trip:leave(4))
	assert(not Restart.beaten(state, NOW), "Skip paid behind the closing doors")
	state.trip:arrive()
	assert(state.trip.at == 4 and not Restart.beaten(state, NOW), "late Skip paid upstairs")
end)

test("the win counts when the clock strikes, once", function()
	local fight = beaten()
	local strike = pay.strike
	fight:advance(strike - 0.1, nil)
	assert(not fight:takeWin(), "too early")
	fight:advance(0.2, nil)
	assert(fight:takeWin(), "the strike didn't count")
	fight:advance(10, nil)
	assert(not fight:takeWin(), "it counted twice")
end)
test("skipping the ending counts too, once", function()
	local early = beaten()
	early:skip()
	assert(early:takeWin() and not early:takeWin(), "skipped before the strike")
	local late = beaten()
	late:advance(pay.strike + 1, nil)
	assert(late:takeWin(), "the strike didn't count")
	late:skip()
	assert(not late:takeWin(), "skipped after the strike: paid twice")
end)

-- After the ending the giant clock runs backwards, and then the new run begins.
local back: any = (Balance.nightGuard :: any).back
test("the clock turns back after the ending, and the win still counts once", function()
	local fight = beaten()
	fight:advance(Balance.nightGuard.wonSeconds, nil)
	assert(fight:takeWin(), "the strike didn't count")
	fight:turnBack()
	assert(fight.phase.kind == "back" and fight.elapsed == 0, "the clock doesn't turn")
	assert(fight.phase.seconds == back.seconds, "wrong length")
	fight:advance(back.seconds + 5, nil)
	assert(fight.phase.kind == "back", "the fight started again")
	assert(not fight:takeWin(), "it counted twice")
	local skipped = beaten()
	skipped:turnBack()
	assert(skipped:takeWin() and not skipped:takeWin(), "skipping the ending didn't count once")
end)
test("only somebody who has won before can skip the clock turning back", function()
	local canSkip: any = (NightGuard :: any).canSkip
	assert(canSkip("enter", 0) and canSkip("won", 0), "a scene can't be skipped")
	assert(not canSkip("back", 0) and canSkip("back", 1), "the clock turning back")
	assert(not canSkip("calm", 3) and not canSkip("sweep", 3), "skipped the fight")
end)
test("the hands go from six back to ten: a jerk, another jerk, then faster and faster", function()
	local minutesBack: any = (NightGuard :: any).minutesBack
	local function at(t: number): number
		return (minutesBack(back, t))
	end
	assert(at(0) == 0, "it isn't six when it starts")
	assert(at(back.jerks[1] - 0.01) == 0, "it moves before the first jerk")
	assert(math.abs(at(back.jerks[2] - 0.01) - 1) < 1e-6, "not one minute back")
	assert(math.abs(at(back.run) - 2) < 1e-6, "not two minutes back")
	assert(math.abs(at(back.white) - 8 * 60) < 1e-6, "not ten o'clock")
	local before, step = 2, 0
	for t = back.run, back.white - 0.1, 0.1 do
		local now = at(t + 0.1)
		assert(now - before >= step - 1e-6, `slower at {t}`)
		step, before = now - before, now
	end
	local _, dim = minutesBack(back, back.run)
	local _, bright = minutesBack(back, back.white)
	assert(dim == 0 and bright == 1, "the light doesn't grow")
end)
test("the white lasts about two seconds, on both sides of the change", function()
	local new: any = (Balance :: any).newRun
	assert(back.seconds > back.white, "the new run begins before it is white")
	local white = back.seconds - back.white + new.white
	assert(white > 1.7 and white < 2.4, `{white} seconds`)
	assert(new.white < new.ding and new.ding < new.open and new.open < new.opened, "order")
	assert(new.opened < new.seconds, "no time to step back")
end)

assert(failures == 0, `{failures} failed`)
