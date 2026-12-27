-- The way down to floor three: paying for floor two's elevator, the short ride, and saving it all.
local Balance = require("../src/shared/Balance")
local FloorTwo = require("../src/shared/FloorTwo")
local Saves = require("../src/shared/Saves")
local film = require("../src/client/shots/RepairLater")

local two = Balance.floorTwo
local T, R, M = Balance.repair, Balance.laterRepair, film.marks
local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local function withBulb()
	local room = FloorTwo.new(two, math.random)
	room:crank(two.firstFindSeconds)
	return room
end

test("The repair takes a full hold, the first bulb and the whole price, once", function()
	local wallet = { cash = two.repairCost + 5 }
	local early = FloorTwo.new(two, math.random)
	early:beginHold(10)
	assert(not early:finishHold(wallet, 10 + T.hold, T), "repaired before the first bulb")
	local room = withBulb()
	room:beginHold(10)
	room:endHold(10.3)
	assert(not room:finishHold(wallet, 11, T), "a short hold paid")
	local poor = { cash = two.repairCost - 1 }
	room:beginHold(10)
	assert(not room:finishHold(poor, 10 + T.hold, T), "paid with too little")
	assert(wallet.cash == two.repairCost + 5, "a refused hold cost coins")
	room:beginHold(10)
	assert(room:finishHold(wallet, 10 + T.hold, T), "a good hold was refused")
	assert(wallet.cash == 5 and room.riding, "wrong charge, or no ride")
	wallet.cash = two.repairCost
	room:beginHold(20)
	assert(not room:finishHold(wallet, 20 + T.hold, T), "paid twice during the ride")
end)

test("The ride ends once, on time, and the elevator stays repaired", function()
	local room, wallet = withBulb(), { cash = two.repairCost }
	room:beginHold(10)
	assert(room:finishHold(wallet, 10 + T.hold, T), "refused")
	assert(not room:ride(R.rideSeconds - 0.1) and not room.repaired, "arrived early")
	assert(room:ride(0.2) and room.repaired and not room.riding, "never arrived")
	assert(not room:ride(60), "arrived twice")
	wallet.cash = two.repairCost
	room:beginHold(90)
	assert(not room:finishHold(wallet, 90 + T.hold, T), "sold a second time")
end)

test("The scene takes about five seconds, in the first one's order", function()
	assert(R.rideSeconds >= 4.5 and R.rideSeconds <= 5.5, "not about five seconds")
	-- In the film the user approved on 27 December 2026 the bell comes while the player stands up: it
	-- is why they look at the doors.
	assert(M.clunk < M.rise and M.rise < M.ding and M.ding < M.upright, "reaction out of order")
	assert(M.upright < M.firstPerson and M.firstPerson < M.doors, "leaves before the cut")
	assert(M.shut < M.descent and M.descent < R.rideSeconds, "no descent")
end)

test("Floor three opens only by riding there", function()
	local state = Saves.new()
	state.trip:open(2)
	assert(not state.trip:leave(3), "travelled past the broken elevator")
	state.trip:open(3)
	assert(state.trip:leave(3), "floor three stays shut")
end)

test("Leaving during the ride replays it free from floor two", function()
	local state = Saves.new()
	Saves.reach(state, 2)
	state.floor.cash = two.repairCost + 9
	state.generator:beginHold(0)
	assert(state.generator:finishHold(state.floor, T.hold, T), "refused")
	for _ = 1, 2 do
		local data = Saves.snapshot(state)
		assert(Saves.valid(data), "the save is refused")
		state = Saves.new(data)
		assert(state.generator.riding and not state.generator.repaired, "the paid repair is lost")
		assert(state.trip.at == 2 and state.trip.highest == 2, "on the wrong floor")
		assert(state.floor.cash == 9, "charged again")
	end
end)

test("Floor three's keys, upgrades and opened trunk come back", function()
	local state = Saves.new()
	Saves.reach(state, 3)
	local room = state.luggage
	room.keys = 25 + 45 + 13
	assert(room:buyAt("swing", 1, 0, -77, 0) and room:buyAt("worth", 1, 0, -77, 0), "refused")
	room.opened = true
	local data = Saves.snapshot(state)
	assert(Saves.valid(data), "the save is refused")
	local back = Saves.new(data)
	assert(back.trip.at == 3 and back.trip.highest == 3, "on the wrong floor")
	assert(back.generator.repaired and not back.generator.riding, "the elevator broke again")
	assert(back.luggage.keys == 13 and back.luggage.opened, "keys or the trunk are lost")
	assert(back.luggage:level("swing") == 2 and back.luggage:level("worth") == 2, "levels lost")
	assert(back.luggage:level("luggage") == 1, "a level from nowhere")
	assert(back.trip:leave(1), "can't travel")
end)

test("A save from before floor three still loads, with nothing lost", function()
	local state = Saves.new()
	Saves.reach(state, 2)
	state.floor.cash = 1234
	local old = Saves.snapshot(state)
	old.three = nil
	for _, upgrade in Balance.floorThree.upgrades do
		old.levels[upgrade.key] = nil :: any
	end
	assert(Saves.valid(old), "an older save is refused")
	local back = Saves.new(old)
	assert(
		back.floor.cash == 1234 and back.trip.at == 2 and back.trip.highest == 2,
		"lost progress"
	)
	assert(back.luggage.keys == 0 and back.luggage:level("swing") == 1, "wrong start")
	assert(Saves.valid(Saves.snapshot(back)), "can't be saved again")
end)

test("Impossible saves are refused", function()
	local function broken(change: (any) -> ())
		local state = Saves.new()
		Saves.reach(state, 3)
		local data = Saves.snapshot(state)
		change(data)
		return not Saves.valid(data)
	end
	assert(
		broken(function(d)
			d.three.keys = -1
		end),
		"negative keys"
	)
	assert(
		broken(function(d)
			d.three.paid = false
		end),
		"on floor three without the repair"
	)
	assert(
		broken(function(d)
			d.highest = 2
		end),
		"on a floor that isn't open"
	)
	assert(
		broken(function(d)
			d.levels.swing = 9
		end),
		"a level that doesn't exist"
	)
	assert(
		broken(function(d)
			d.three = nil
		end),
		"floor three without its progress"
	)
end)

-- Pacing: floor one is fully bought when its elevator is repaired. Crank for a while, sweep the pile
-- upstairs, buy the cheapest generator upgrade, and repair as soon as it is affordable.
test("The second repair comes several minutes after the first", function()
	local total, soonest, latest = 0, math.huge, 0
	for seed = 1, 12 do
		math.randomseed(seed)
		local state = Saves.new()
		local levels = {}
		for _, upgrade in Balance.upgrades do
			levels[upgrade.key] = #upgrade.values
		end
		local floor, room = state.floor, state.generator
		floor:restore(levels, 0, 0, 0)
		floor.floor = 2
		local time, bought = 0, 0
		while time < 1800 and floor.cash < two.repairCost do
			for _ = 1, 450 do -- 45 seconds downstairs, 15 up
				room:crank(0.1)
				floor.coinBoost, floor.luck = room:coinBoost(), room:luck()
				floor:advance(0.1)
			end
			floor:advance(15)
			time += 60
			for _, coin in floor:takeGrown() do
				floor:collect(coin.id)
			end
			local pile = floor:pile()
			floor.cash += pile
			floor:restore(levels, 0, 0, 0)
			while floor.cash < two.repairCost do
				local key: string?, price = nil, floor.cash
				for _, upgrade in two.upgrades do
					local cost = room:cost(upgrade.key)
					if cost and cost <= price then
						key, price = upgrade.key, cost
					end
				end
				if not key or not room:buyAt(floor, key, room:level(key), 0, -37, 0) then
					break
				end
				bought += 1
			end
		end
		total += time / 12
		soonest, latest = math.min(soonest, time), math.max(latest, time)
		if seed <= 3 then
			print(`  run {seed}: {time / 60} minutes, {bought} generator upgrades first`)
		end
	end
	print(
		`second repair: average {math.round(total / 6) / 10} min, {soonest / 60} to {latest / 60}`
	)
	assert(total > 240 and total < 480, "not several minutes")
	assert(latest <= 600, "an unlucky player waits too long")
end)

assert(failures == 0, `{failures} failed`)
print("second repair ok")
