-- Going down again after a win: every repair is quick, and the gate opens without its scene.
local Balance = require("../src/shared/Balance")
local Moments = require("../src/shared/Moments")
local Restart = require("../src/shared/Restart") :: any
local Saves = require("../src/shared/Saves")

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
local T = Balance.repair
local function lobby(): any
	local state: any = Saves.new(Moments.save("lobby", NOW))
	state.floor.cash = Balance.repairCost + Balance.floorTwo.repairCost
	state.luggage.keys = Balance.floorThree.gateCost
	return state
end
-- Whatever moment the server stops at, the player comes back to where they had paid their way to.
local function saved(state: any, at: number, highest: number)
	local data: any = Saves.snapshot(state, NOW)
	assert(Saves.valid(data), "the save is refused")
	assert(data.at == at and data.highest == highest, `at {data.at}, highest {data.highest}`)
	local back: any = Saves.new(data)
	assert(not back.floor.riding and not back.generator.riding, "a film waits after coming back")
	assert(back.floor.cash == state.floor.cash, "coins changed")
end
local function payOne(state: any)
	state.trip:ride(1)
	state.floor:beginHold(10)
	assert(state.floor:finishHold(10 + T.hold, T), "floor one wasn't paid")
end
local function payTwo(state: any)
	state.generator:beginHold(20)
	assert(state.generator:finishHold(state.floor, 20 + T.hold, T), "floor two wasn't paid")
end
local function payGate(state: any)
	state.luggage:beginHold(30)
	assert(state.luggage:finishHold(30 + T.hold, T), "the gate wasn't paid")
end
local function payFour(state: any)
	state.badges:beginHold(40)
	assert(state.badges:finishHold(40 + T.hold, T), "floor four's elevator wasn't repaired")
end

test("in a later run every repair is over as soon as it is paid", function()
	local state = lobby()
	assert(Restart.quick(state) == nil, "a ride without paying")
	payOne(state)
	assert(Restart.quick(state) == 2, "not to floor two")
	assert(state.trip.at == 2 and not state.floor.riding and not state.pending, "still riding")
	-- The bulbs of earlier runs count, so the bulb list, the board and Teleport don't wait for one.
	saved(state, 2, 2)
	assert(Restart.quick(state) == nil, "it rode twice")
	payTwo(state)
	assert(Restart.quick(state) == 3 and state.trip.at == 3, "not to floor three")
	assert(state.generator.repaired and state.floor.cash == 0, "not repaired, or not paid")
	saved(state, 3, 3)
	payGate(state)
	assert(Restart.quick(state) == 4, "the elevator isn't ready")
	assert(state.trip.at == 3 and state.trip.highest == 4, "the gate moved the player")
	assert(state.luggage.keys == 0, "not paid")
	saved(state, 3, 4)
	state.trip:ride(4)
	payFour(state)
	assert(Restart.quick(state) == 5 and state.trip.at == 5, "not to the Night Guard")
	assert(state.trip.highest == 5 and not state.badges.riding, "his floor isn't open")
	saved(state, 4, 4)
end)

test("the first time down keeps its films", function()
	local state: any = Saves.new()
	state.floor.cash = Balance.repairCost
	payOne(state)
	assert(Restart.quick(state) == nil and state.floor.riding, "no film")
end)

test("a ride saved halfway by an older version ends at once in a later run", function()
	local state = lobby()
	payOne(state)
	local data = Saves.snapshot(state, NOW)
	assert(data.pending, "the test needs a ride under way")
	local back: any = Saves.new(data)
	assert(Restart.quick(back) == 2 and not back.pending, "it still waits for a film")
	saved(back, 2, 2)
end)

test("a later run saved on floor two before its first bulb gets everything there too", function()
	local state = lobby()
	payOne(state)
	state.floor.riding, state.floor.floor, state.pending = false, 2, false
	state.trip:ride(2)
	local back: any = Saves.new(Saves.snapshot(state, NOW))
	assert(back.trip.highest == 1, "the test needs an unopened floor")
	Restart.quick(back)
	saved(back, 2, 2)
end)

test("a quick ride has its clunk and ding before the doors, and takes about a second", function()
	local ride = (Balance :: any).quickRide
	assert(ride.clunk < ride.ding and ride.ding <= ride.close, "order")
	assert(ride.close + Balance.travel.close <= ride.move, "the player moves in plain sight")
	assert(ride.move > 0.7 and ride.move < 1.4, "too fast or too slow")
end)

assert(failures == 0, `{failures} failed`)
