-- Small inputs for boundary tests only. These are not the game's balance.
local FloorOne = require("../src/shared/FloorOne")
local rules = table.freeze({
	upgrades = {
		{ key = "coins", name = "", values = { 1, 3 }, costs = { 4 } },
		{ key = "speed", name = "", values = { 4, 2 }, costs = { 3 } },
		{ key = "reach", name = "", values = { 5, 6 }, costs = { 3 } },
		{ key = "value", name = "", values = { 1, 2, 5 }, costs = { 2, 6 } },
		{ key = "golden", name = "", values = { 0, 0.5 }, costs = { 5 } },
	},
	repairCost = 8,
	goldenTimes = 10,
	firstShakeSeconds = 4,
	maxOnFloor = 10,
	spread = { 12, 30 },
	mouth = { x = 0, z = -15 },
	floor = { left = -12, right = 12, back = -14, front = 17 },
	rideSeconds = 5,
	pickupSlack = 2,
})
local keys = { "coins", "speed", "reach", "value", "golden" }
local shakeSeconds = rules.upgrades[2].values[1]
local fastSeconds = rules.upgrades[2].values[2]

local function newFloor(random: typeof(math.random)?)
	return FloorOne.new(rules, random or math.random)
end

-- Earn through pickups so the tests never set the balance directly.
local function fundedFloor(amount: number, random: typeof(math.random)?)
	local floor = newFloor(random)
	for _ = 1, amount do
		local coins = floor:advance(shakeSeconds)[1]
		assert(floor:collect(coins[1].id), "expected a collectible coin")
	end
	assert(floor.cash == amount, "unexpected starting funds")
	return floor
end

local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

test("Drops wait for the interval and pay only on pickup", function()
	local floor = newFloor()
	assert(floor.floor == 1 and floor.cash == 0, "expected an empty wallet on floor one")
	assert(#floor:advance(shakeSeconds - 1) == 0, "coin dropped early")
	local shakes = floor:advance(1)
	assert(#shakes == 1 and #shakes[1] == 1, "unexpected drop count")
	assert(floor.cash == 0, "paid before pickup")
	assert(floor:collect(shakes[1][1].id), "first pickup failed")
	assert(floor.cash == 1, "incorrect pickup value")
end)

test("Coins are out of reach from other floors", function()
	local floor = newFloor()
	local coin = floor:advance(shakeSeconds)[1][1]
	assert(floor:canReach(coin.id, coin.x, 3, coin.z), "refused beside the coin")
	assert(floor:canReach(coin.id, coin.x + 6.9, 3, coin.z), "refused at the edge of the reach")
	assert(not floor:canReach(coin.id, coin.x + 7.1, 3, coin.z), "reached past the edge")
	assert(not floor:canReach(coin.id, coin.x, -37, coin.z), "reached from floor two")
	assert(not floor:canReach(coin.id, coin.x, 43, coin.z), "reached from the lobby")
	assert(not floor:canReach(coin.id + 1, coin.x, 3, coin.z), "reached an unknown coin")
end)

test("Unknown and already collected coins pay nothing", function()
	local floor = newFloor()
	assert(not floor:collect(-1), "accepted an unknown coin")
	assert(floor.cash == 0, "unknown coin paid out")
	local coin = floor:advance(shakeSeconds)[1][1]
	assert(floor:collect(coin.id), "valid coin rejected")
	assert(not floor:collect(coin.id), "duplicate pickup accepted")
	assert(floor.cash == 1, "coin paid more than once")
end)

test("Being one coin short changes nothing", function()
	for _, key in keys do
		local cost = assert(newFloor():cost(key))
		local floor = fundedFloor(cost - 1)
		assert(not floor:buy(key), "overspend allowed")
		assert(floor.cash == cost - 1 and floor:level(key) == 1, "failed purchase had an effect")
		assert(#floor:advance(shakeSeconds - 1) == 0, "failed purchase shook the machine")
		assert(#floor:advance(1)[1] == 1, "failed purchase changed quantity")
	end
end)

test("The exact price buys one level, and only as many levels as there are", function()
	for _, upgrade in rules.upgrades do
		local total = 0
		for _, cost in upgrade.costs do
			total += cost
		end
		local floor = fundedFloor(total)
		for level, cost in upgrade.costs do
			assert(floor:cost(upgrade.key) == cost, "wrong price")
			assert(floor:buy(upgrade.key), "exact price refused")
			assert(floor:value(upgrade.key) == upgrade.values[level + 1], "wrong value")
		end
		assert(floor.cash == 0, "wrong total charge")
		assert(floor:cost(upgrade.key) == nil, "price shown after the last level")
		assert(not floor:buy(upgrade.key), "bought past the last level")
	end
end)

test("Unknown upgrades are refused", function()
	local floor = fundedFloor(9)
	assert(not floor:buy("elevator") and floor.cash == 9, "unknown upgrade accepted")
end)

test("A purchase shakes the machine at once, then at the current speed", function()
	local floor = fundedFloor(3)
	assert(floor:buy("speed"), "purchase failed")
	assert(#floor:advance(0.1) == 1, "the machine did not answer")
	assert(#floor:advance(fastSeconds - 0.2) == 0, "shook early")
	assert(#floor:advance(0.1) == 1, "shook late")
end)

test("More coins drop separately", function()
	local floor = fundedFloor(4)
	assert(floor:buy("coins"), "purchase failed")
	local coins = floor:advance(0.1)[1]
	assert(#coins == 3, "incorrect upgraded quantity")
	for _, coin in coins do
		assert(floor:collect(coin.id), "coin missing or reused")
	end
	assert(floor.cash == 3, "incorrect combined payout")
end)

test("Coin value pays more only for coins dropped afterwards", function()
	local floor = fundedFloor(2)
	local old = floor:advance(shakeSeconds)[1][1]
	assert(floor:buy("value"), "purchase failed")
	local new = floor:advance(0.1)[1][1]
	assert(floor:collect(old.id) and floor.cash == 1, "old coin changed value")
	assert(floor:collect(new.id) and floor.cash == 3, "new coin has the wrong value")
end)

test("The first golden coin is sure, and later ones follow the odds", function()
	local roll = 0.9
	local floor = fundedFloor(5, function()
		return roll
	end)
	roll = 0.4
	assert(not floor:advance(shakeSeconds)[1][1].golden, "golden before the upgrade")
	roll = 0.9
	assert(floor:buy("golden"), "purchase failed")
	local coin = floor:advance(0.1)[1][1]
	assert(coin.golden and coin.value == rules.goldenTimes, "the first one was not golden")
	assert(not floor:advance(shakeSeconds)[1][1].golden, "golden above the odds")
	roll = 0.4
	assert(floor:advance(shakeSeconds)[1][1].golden, "not golden below the odds")
end)

test("Another purchase before the next shake keeps the sure golden coin", function()
	local floor = fundedFloor(7, function()
		return 0.9
	end)
	assert(floor:buy("golden") and floor:buy("value"), "purchase failed")
	assert(floor:advance(0.1)[1][1].golden, "the second purchase took the golden coin away")
	assert(not floor:advance(shakeSeconds)[1][1].golden, "more than one sure golden coin")
end)

test("Coins always land on the open floor", function()
	for _, upgraded in { false, true } do
		local floor = fundedFloor(4)
		if upgraded then
			floor:buy("coins")
		end
		for _ = 1, 500 do
			for _, coin in floor:advance(shakeSeconds)[1] do
				assert(math.abs(coin.x) < 12 and coin.z > -14 and coin.z < 17, "out of reach")
				floor:collect(coin.id)
			end
		end
	end
end)

-- The room grew by a quarter each way; the coins must not spread out with it.
test("In the bigger room, coins land in a smaller area than before", function()
	local real = require("../src/shared/Balance")
	local area = real.floor
	local size = (area.right - area.left) * (area.front - area.back)
	-- About a fifth smaller: any less and wider reach is not worth buying (user, 26 December 2026).
	local share = size / (24.5 * 31)
	assert(share > 0.77 and share < 0.83, `the area is {share} of the old one`)
	assert(real.maxOnFloor < 110, "as many coins as before")
	assert(area.back > real.mouth.z and real.mouth.z - area.back > -3, "a gap at the machine")
	for level = 1, #real.spread do
		local floor = FloorOne.new(real, math.random)
		local levels = { coins = level, speed = 1, reach = 1, value = 1, golden = 1 }
		floor:restore(levels, 0, 60, 60)
		for _, coin in floor:landed() do
			assert(coin.x > area.left and coin.x < area.right, "beside the area")
			assert(coin.z > area.back and coin.z < area.front, "past the area")
		end
	end
	local grate, room = real.sweeper.grate, real.sweeper.room
	assert(grate.x > room.left and grate.x < room.right, "the grate is in a wall")
	assert(real.inBoardRange(grate.x, 3, grate.z), "the grate is outside the room")
	assert(grate.x + 2.3 < area.left or grate.z - 2.3 > area.front, "coins land on the grate")
end)

test("A full floor stops the drops until something is picked up", function()
	local floor = newFloor()
	local last = 0
	for _ = 1, rules.maxOnFloor do
		last = floor:advance(shakeSeconds)[1][1].id
	end
	assert(#floor:advance(shakeSeconds)[1] == 0, "dropped past the limit")
	assert(floor:collect(last), "pickup failed")
	assert(#floor:advance(shakeSeconds)[1] == 1, "drops did not start again")
end)

test("Coins pile up while the player is downstairs, and merge once the floor is full", function()
	local floor = fundedFloor(rules.repairCost)
	assert(floor:pressElevator(), "ride rejected")
	floor:advance(rules.rideSeconds)
	local dropped, onFloor = 0, {}
	for _ = 1, rules.maxOnFloor + 25 do
		for _, shake in floor:advance(shakeSeconds) do
			dropped += 1
			for _, coin in shake do
				table.insert(onFloor, coin.id)
			end
		end
	end
	assert(dropped == rules.maxOnFloor + 25, "the machine stopped while the player was away")
	assert(#onFloor == rules.maxOnFloor, "more coins than the floor holds")
	local grown = floor:takeGrown()
	assert(#grown > 0 and grown[1].drops > 1, "no heap grew")
	assert(#floor:takeGrown() == 0, "reported the same heaps twice")
	for _, id in onFloor do
		assert(floor:collect(id), "a heap could not be picked up")
	end
	assert(floor.cash == rules.maxOnFloor + 25, `lost or invented coins: {floor.cash}`)
end)

test("Upgrades can be bought again after coming back up", function()
	local floor = fundedFloor(rules.repairCost + 4)
	floor:pressElevator()
	assert(not floor:buy("coins"), "bought during the ride")
	floor:advance(rules.rideSeconds)
	assert(not floor:buyAt("coins", 1, 0, -37, 0), "bought from floor two")
	assert(floor:buyAt("coins", 1, 0, 3, 0), "the board is dead after the repair")
end)

test("Bulbs raise what coins pay, exactly on average, and golden luck", function()
	math.randomseed(5)
	local floor = newFloor()
	floor.coinBoost = 1.5
	local total, drops = 0, 4000
	for _ = 1, drops do
		local coin = floor:advance(shakeSeconds)[1][1]
		assert(coin.value == math.floor(coin.value), "a coin pays a fraction")
		total += coin.value
		floor:collect(coin.id)
	end
	assert(math.abs(total / drops - 1.5) < 0.05, `pays {total / drops} on average`)

	local lucky = fundedFloor(5, function()
		return 0.7
	end)
	lucky:buy("golden")
	lucky:advance(0.1)
	assert(not lucky:advance(shakeSeconds)[1][1].golden, "golden above the odds")
	lucky.luck = 1.5
	assert(lucky:advance(shakeSeconds)[1][1].golden, "luck does not reach golden coins")
end)

test("An unaffordable button press cannot start a ride", function()
	local floor = fundedFloor(rules.repairCost - 1)
	assert(not floor:pressElevator(), "ride accepted below price")
	floor:advance(rules.rideSeconds)
	assert(
		floor.floor == 1 and floor.cash == rules.repairCost - 1,
		"failed ride changed floor or cash"
	)
end)

test("Exact fare starts the ride without requiring upgrades", function()
	local floor = fundedFloor(rules.repairCost)
	assert(floor:pressElevator() and floor.cash == 0, "exact fare rejected or charged incorrectly")
	floor:advance(rules.rideSeconds - 1)
	assert(floor.floor == 1, "arrived early")
	floor:advance(1)
	assert(floor.floor == 2, "failed to arrive on time")
end)

test("Repeated presses cannot charge twice, restart the ride or go past floor two", function()
	local floor = fundedFloor(2 * rules.repairCost)
	assert(floor:pressElevator(), "ride rejected")
	floor:advance(1)
	assert(not floor:pressElevator(), "second press accepted during ride")
	floor:advance(rules.rideSeconds - 1)
	assert(floor.floor == 2, "second press delayed arrival")
	assert(not floor:pressElevator(), "button still active on floor two")
	floor:advance(rules.rideSeconds)
	assert(floor.floor == 2 and floor.cash == rules.repairCost, "extra ride or charge")
end)

assert(failures == 0, `{failures} floor one tests failed`)
