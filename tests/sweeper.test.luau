-- The sweeper: paying for it at the gate, what it sweeps, what drops through the grate, and saving.
local Balance = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")
local FloorThree = require("../src/shared/FloorThree")
local Saves = require("../src/shared/Saves")
local Sweeper = require("../src/shared/Sweeper")

local rules, T = Balance.sweeper, Balance.repair
local cost = Balance.floorThree.gateCost
local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local function maxed(): { [string]: number }
	local levels = {}
	for _, upgrade in Balance.upgrades do
		levels[upgrade.key] = #upgrade.values
	end
	return levels
end
-- Floor one with a pile of plain coins and a machine that isn't running.
local function floorWith(size: number, drops: number)
	local floor = FloorOne.new(Balance, math.random)
	floor:restore(maxed(), drops * 3, size, drops)
	return floor
end
type Floor = typeof(floorWith(0, 0))

local function worthOf(floor: Floor, sweeper: any): number
	local pile = floor:pile()
	return floor.cash + pile + sweeper.value
end
-- Runs until it does this, or fails after a minute.
local function untilMode(sweeper: any, mode: string)
	for _ = 1, 1200 do
		if sweeper.mode == mode then
			return
		end
		sweeper:advance(0.05)
	end
	error(`never {mode}`)
end

test("The gate takes a full hold and the whole price in keys, once", function()
	local room = FloorThree.new(Balance.floorThree, math.random)
	room.keys = cost - 1
	room:beginHold(10)
	assert(not room:finishHold(10 + T.hold, T) and not room.sweeper, "opened for too little")
	room.keys = cost + 7
	room:beginHold(10)
	room:endHold(10.3)
	assert(not room:finishHold(11, T) and room.keys == cost + 7, "a short hold paid")
	room:beginHold(10)
	assert(room:finishHold(10 + T.hold, T), "a good hold was refused")
	assert(room.keys == 7 and room.sweeper, "wrong charge, or no sweeper")
	room.keys = cost
	room:beginHold(20)
	assert(not room:finishHold(20 + T.hold, T) and room.keys == cost, "sold twice")
end)

test("partial bites are reported even when the heap stays", function()
	math.randomseed(1)
	local floor = floorWith(1, 100)
	local sweeper = Sweeper.new(rules, floor)
	untilMode(sweeper, "push")
	local before = sweeper.drops
	local news = sweeper:advance(0.1)
	assert(sweeper.drops > before and not news.leg and #news.gathered == 0, "no partial bite")
	assert(Sweeper.changed(news, before, sweeper.drops), "invisible pile")
	assert(worthOf(floor, sweeper) == 300, "changed value")
end)

test("It pushes coins to the grate, and they pay only once they drop through", function()
	math.randomseed(1)
	local floor = floorWith(60, 60)
	local sweeper = Sweeper.new(rules, floor)
	local before = worthOf(floor, sweeper)
	untilMode(sweeper, "push")
	local carried = 0
	while sweeper.mode == "push" do
		sweeper:advance(0.05)
		assert(sweeper.mode == "pour" or floor.cash == 0, "paid before the grate")
		assert(sweeper.value >= carried or sweeper.mode == "pour", "the pile shrank")
		carried = sweeper.value
	end
	assert(floor.cash > 0 and sweeper.value == 0, "nothing dropped through")
	assert(worthOf(floor, sweeper) == before, "coins were made or lost")
end)

test("In time it clears the floor, without making or losing a coin", function()
	for seed = 1, 5 do
		math.randomseed(seed)
		-- Heaps too, some worth more than one trip.
		local floor = floorWith(40, 700)
		local sweeper = Sweeper.new(rules, floor)
		local before = worthOf(floor, sweeper)
		for _ = 1, 20 * 60 * 20 do
			sweeper:advance(0.05)
			assert(worthOf(floor, sweeper) == before, "coins were made or lost")
		end
		assert(floor:pile() == 0 and floor.cash == before, `left {floor:pile()} behind`)
	end
end)

test("It goes to where the coins lie thickest", function()
	local floor = floorWith(0, 0)
	local sweeper = Sweeper.new(rules, floor)
	for id = 1, 9 do
		floor:put({ id = id, x = 9 + id * 0.1, z = -10, value = 1, golden = false, drops = 1 })
	end
	floor:put({ id = 10, x = -5, z = 0, value = 1, golden = false, drops = 1 })
	untilMode(sweeper, "walk")
	assert(sweeper.toX > 5 and sweeper.toZ < -5, `went to {sweeper.toX}, {sweeper.toZ}`)
end)

test("It leaves coins alone until they have landed", function()
	local floor = FloorOne.new(Balance, math.random)
	floor:advance(Balance.firstShakeSeconds)
	assert(select(2, floor:pile()) > 0, "no coins")
	assert(next(floor:landed()) == nil, "in the air already counts")
	-- The machine keeps shaking, so only the first ones are down.
	floor:advance(Balance.rattleSeconds + Balance.coinFlightSeconds + 0.01)
	assert(next(floor:landed()) ~= nil, "never landed")
end)

test("One trip carries a limited load, so a buried floor still needs you", function()
	math.randomseed(2)
	local floor = floorWith(Balance.maxOnFloor, 50000)
	local sweeper = Sweeper.new(rules, floor)
	untilMode(sweeper, "push")
	while sweeper.mode == "push" do
		assert(sweeper.drops <= rules.load, `carries {sweeper.drops}`)
		sweeper:advance(0.05)
	end
end)

test("Walking through its pile takes the coins by hand, and it starts again", function()
	math.randomseed(3)
	local floor = floorWith(80, 80)
	local sweeper = Sweeper.new(rules, floor)
	local before = worthOf(floor, sweeper)
	untilMode(sweeper, "push")
	while sweeper.value == 0 do
		sweeper:advance(0.05)
	end
	local x, z = sweeper:pileAt()
	assert(sweeper:take(x, -77, z) == 0, "taken from another floor")
	assert(sweeper:take(x + 25, 3, z) == 0, "taken from across the room")
	local value = sweeper.value
	assert(sweeper:take(x, 3, z) == value and floor.cash == value, "wrong amount")
	assert(sweeper:take(x, 3, z) == 0, "taken twice")
	assert(worthOf(floor, sweeper) == before, "coins were made or lost")
	untilMode(sweeper, "walk")
	untilMode(sweeper, "pour")
	assert(floor.cash > value, "it gave up")
end)

test("It never leaves the room, and waits on an empty floor", function()
	math.randomseed(4)
	local floor = floorWith(0, 0)
	local sweeper = Sweeper.new(rules, floor)
	for _ = 1, 100 do
		sweeper:advance(0.1)
	end
	assert(sweeper.mode == "rest", "sweeps nothing")
	floor = floorWith(110, 110)
	sweeper = Sweeper.new(rules, floor)
	for _ = 1, 6000 do
		sweeper:advance(0.1)
		assert(math.abs(sweeper.x) <= 18 and sweeper.z >= -24.5 and sweeper.z <= 18, "in a wall")
	end
end)

test("The sweeper is saved, with what it was pushing", function()
	math.randomseed(5)
	local state = Saves.new()
	Saves.reach(state, 3)
	assert(not state.luggage.sweeper, "given away")
	state.luggage.keys = cost
	state.luggage:beginHold(0)
	assert(state.luggage:finishHold(T.hold, T), "refused")
	state.floor:restore(maxed(), 300, 100, 100)
	while state.sweeper.value == 0 do
		state.sweeper:advance(0.05)
	end
	local data = Saves.snapshot(state)
	assert(Saves.valid(data), "the save is refused")
	assert(data.pile == 300, `the pile is worth {data.pile}`)
	local back = Saves.new(data)
	assert(back.luggage.sweeper and back.floor:pile() == 300, "lost")
	-- Its load can be the last coins in the room.
	local few = Saves.new()
	Saves.reach(few, 3)
	few.floor:restore(maxed(), 9, 1, 3)
	while few.sweeper.value == 0 do
		few.sweeper:advance(0.05)
	end
	local last = Saves.snapshot(few)
	assert(Saves.valid(last) and last.pile == 9, "the last coins are lost")
end)

test("A save from before the sweeper loads, and an impossible one doesn't", function()
	local state = Saves.new()
	Saves.reach(state, 3)
	local old: any = Saves.snapshot(state)
	old.three.sweeper = nil
	assert(Saves.valid(old) and Saves.new(old).luggage.sweeper == false, "refused")
	old.three.sweeper = 1
	assert(not Saves.valid(old), "nonsense accepted")
	local early: any = Saves.snapshot(Saves.new())
	early.three.sweeper = true
	assert(not Saves.valid(early), "a sweeper before floor three")
end)

-- What it earns with everything on floor one bought, against a player who walks to the nearest coin.
test("It earns about a third of sweeping by hand, and coins still pile up", function()
	local SECONDS, TICK = 600, 0.05
	local function run(byHand: boolean): (number, number)
		local floor = floorWith(0, 0)
		local sweeper = Sweeper.new(rules, floor)
		local x, z = 0, 15
		for _ = 1, SECONDS / TICK do
			floor:advance(TICK)
			if not byHand then
				sweeper:advance(TICK)
				continue
			end
			local toX, toZ, nearest = x, z, math.huge
			for id, coin in floor:landed() do
				local away = math.sqrt((coin.x - x) ^ 2 + (coin.z - z) ^ 2)
				if away <= floor:value("reach") then
					floor:collect(id)
				elseif away < nearest then
					toX, toZ, nearest = coin.x, coin.z, away
				end
			end
			local dx, dz = toX - x, toZ - z
			local away = math.sqrt(dx * dx + dz * dz)
			if away > 0.1 then
				local step = math.min(away, 12 * TICK)
				x += dx / away * step
				z += dz / away * step
			end
		end
		return floor.cash / SECONDS, (floor:pile())
	end
	local hand, ghost, left = 0, 0, 0
	for seed = 1, 5 do
		math.randomseed(seed)
		hand += run(true) / 5
		local earned, pile = run(false)
		ghost += earned / 5
		left += pile / 5
	end
	local share = ghost / hand
	print(string.format("by hand %.1f/s, sweeper %.1f/s, a share of %.2f", hand, ghost, share))
	assert(share > 0.28 and share < 0.42, "not about a third")
	assert(left > hand * SECONDS * 0.4, "coins don't pile up")
end)

assert(failures == 0, `{failures} failed`)
print("sweeper ok")
