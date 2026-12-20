-- Small inputs for boundary tests only. These are not the game's balance.
local rules = table.freeze({
	dropSeconds = 4,
	fastDropSeconds = 2,
	coinsPerDrop = 1,
	extraCoinsPerDrop = 2,
	coinValue = 1,
	speedCost = 3,
	quantityCost = 4,
	elevatorCost = 8,
	rideSeconds = 5,
})

local function newLobby()
	local Lobby = require("../src/shared/Lobby")
	return Lobby.new(rules)
end

-- Earn through pickups so the tests never set the balance directly.
local function fundedLobby(amount: number)
	local lobby = newLobby()
	for _ = 1, amount do
		local coins = lobby:advance(rules.dropSeconds)
		assert(lobby:collect(coins[1]), "expected a collectible coin")
	end
	assert(lobby.cash == amount, "unexpected starting funds")
	return lobby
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
	local lobby = newLobby()
	assert(lobby.floor == 1 and lobby.cash == 0, "expected an empty wallet on floor one")
	assert(#lobby:advance(rules.dropSeconds - 1) == 0, "coin dropped early")
	local coins = lobby:advance(1)
	assert(
		#coins == rules.coinsPerDrop and lobby.cash == 0,
		"drop count or balance changed unexpectedly"
	)
	assert(lobby:collect(coins[1]), "first pickup failed")
	assert(lobby.cash == rules.coinValue, "incorrect pickup value")
end)

test("Unknown and already collected coins pay nothing", function()
	local lobby = newLobby()
	assert(not lobby:collect(-1), "accepted an unknown coin")
	assert(lobby.cash == 0, "unknown coin paid out")
	local coin = lobby:advance(rules.dropSeconds)[1]
	assert(lobby:collect(coin), "valid coin rejected")
	assert(not lobby:collect(coin), "duplicate pickup accepted")
	assert(lobby.cash == rules.coinValue, "coin paid more than once")
end)

test("Being one coin short leaves cash and production unchanged", function()
	local costs: { [string]: number } = { speed = rules.speedCost, quantity = rules.quantityCost }
	for upgrade, cost in costs do
		local lobby = fundedLobby(cost - 1)
		assert(not lobby:buy(upgrade), "overspend allowed")
		assert(lobby.cash == cost - 1, "failed purchase charged cash")
		assert(#lobby:advance(rules.dropSeconds - 1) == 0, "failed purchase sped up drops")
		assert(#lobby:advance(1) == rules.coinsPerDrop, "failed purchase changed quantity")
	end
end)

test("Speed alone shortens the interval at exact price", function()
	local lobby = fundedLobby(rules.speedCost)
	assert(lobby:buy("speed") and lobby.cash == 0, "speed purchase or debit failed")
	assert(#lobby:advance(rules.fastDropSeconds - 1) == 0, "upgraded drop was early")
	assert(#lobby:advance(1) == rules.coinsPerDrop, "speed changed the drop count")
end)

test("Quantity alone adds separately collectible coins at the original rate", function()
	local lobby = fundedLobby(rules.quantityCost)
	assert(lobby:buy("quantity") and lobby.cash == 0, "quantity purchase or debit failed")
	assert(#lobby:advance(rules.dropSeconds - 1) == 0, "quantity sped up drops")
	local coins = lobby:advance(1)
	assert(#coins == rules.coinsPerDrop + rules.extraCoinsPerDrop, "incorrect upgraded quantity")
	for _, coin in coins do
		assert(lobby:collect(coin), "coin missing or reused")
	end
	assert(lobby.cash == #coins * rules.coinValue, "incorrect combined payout")
end)

test("Both upgrades work together in either order and cannot be bought twice", function()
	local total = rules.speedCost + rules.quantityCost
	for _, order in { { "speed", "quantity" }, { "quantity", "speed" } } do
		local lobby = fundedLobby(2 * total)
		for _, upgrade in order do
			assert(lobby:buy(upgrade), "upgrade purchase failed")
			assert(not lobby:buy(upgrade), "duplicate upgrade accepted")
		end
		assert(lobby.cash == total, "incorrect total charge")
		assert(
			#lobby:advance(rules.fastDropSeconds) == rules.coinsPerDrop + rules.extraCoinsPerDrop,
			"upgrades did not combine"
		)
	end
end)

test("An unaffordable button press cannot start a ride", function()
	local lobby = fundedLobby(rules.elevatorCost - 1)
	assert(not lobby:pressElevator(), "ride accepted below price")
	lobby:advance(rules.rideSeconds)
	assert(
		lobby.floor == 1 and lobby.cash == rules.elevatorCost - 1,
		"failed ride changed floor or cash"
	)
end)

test("Exact fare starts the ride without requiring upgrades", function()
	local lobby = fundedLobby(rules.elevatorCost)
	assert(lobby:pressElevator() and lobby.cash == 0, "exact fare rejected or charged incorrectly")
	lobby:advance(rules.rideSeconds - 1)
	assert(lobby.floor == 1, "arrived early")
	lobby:advance(1)
	assert(lobby.floor == 2, "failed to arrive on time")
end)

test("Repeated presses cannot charge twice, restart the ride or go past floor two", function()
	local lobby = fundedLobby(2 * rules.elevatorCost)
	assert(lobby:pressElevator(), "ride rejected")
	lobby:advance(1)
	assert(not lobby:pressElevator(), "second press accepted during ride")
	lobby:advance(rules.rideSeconds - 1)
	assert(lobby.floor == 2, "second press delayed arrival")
	assert(not lobby:pressElevator(), "button still active on floor two")
	lobby:advance(rules.rideSeconds)
	assert(lobby.floor == 2 and lobby.cash == rules.elevatorCost, "extra ride or charge")
end)

assert(failures == 0, `{failures} lobby tests failed`)
