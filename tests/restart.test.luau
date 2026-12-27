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

test("badges and the worn one stay", function()
	local after = Restart.win(ready(5), NOW)
	assert(after.four.worn == "housekeeper", "the worn badge is gone")
	for index, key in KINDS do
		assert(after.four.badges[key] == index, `{key} is gone`)
	end
end)

test("found bulbs stay lit, but give nothing until found again", function()
	local before = ready(5)
	local state = Saves.new(Restart.win(before, NOW))
	for _, bulb in Balance.floorTwo.bulbs do
		local lit = (state :: any).run.lit[bulb.key] == true
		assert(lit == (before.bulbs[bulb.key] > 0), `{bulb.key} has the wrong light`)
		assert(state.generator:count(bulb.key) == 0, `{bulb.key} still counts`)
	end
	assert(state.generator:coinBoost() == 1 and state.generator:luck() == 1, "a boost stayed")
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

-- His fight, already in its ending.
local function beaten(): any
	local fight: any = NightGuard.new(Balance.nightGuard, math.random)
	fight:restart()
	assert(not fight:takeWin(), "won before the fight")
	fight:win()
	return fight
end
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

assert(failures == 0, `{failures} failed`)
