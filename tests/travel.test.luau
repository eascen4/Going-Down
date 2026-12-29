-- Fast travel: which trips the server allows, where they end, and how long the doors take.
local Balance = require("../src/shared/Balance")
local Travel = require("../src/shared/Travel")

local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local function openTrip()
	local trip = Travel.new(#Balance.floors)
	trip:open(2)
	return trip
end

test("each repair requires its own floor and the preceding ride", function()
	local trip = Travel.new(#Balance.floors)
	for number = 1, 4 do
		assert(trip:canRepair(number), "refused in order")
		assert(not trip:canRepair(number + 1), "repaired the next floor from here")
		trip:ride(number + 1)
		assert(not trip:canRepair(number + 1), "skipped a floor")
		trip:open(number + 1)
	end
	assert(trip:leave(1) and not trip:canRepair(1), "repair behind doors")
	trip:arrive()
	assert(not trip:canRepair(1), "repeated an old repair")
end)

test("Nobody can travel before floor two is open", function()
	local trip = Travel.new(#Balance.floors)
	assert(trip.at == 1 and trip.highest == 1, "wrong start")
	assert(not trip:leave(2), "reached a closed floor")
	assert(trip.at == 1 and not trip.target, "a refused trip had an effect")
end)

test("Once open, both ways work", function()
	local trip = openTrip()
	assert(trip:leave(2) and trip.at == 1, "refused, or moved before the doors shut")
	trip:arrive()
	assert(trip.at == 2 and not trip.target, "did not arrive on floor two")
	assert(trip:leave(1), "cannot go back up")
	trip:arrive()
	assert(trip.at == 1, "did not arrive on floor one")
end)

test("The first ride arrives on floor two before fast travel is open", function()
	local trip = Travel.new(#Balance.floors)
	trip:ride(2)
	assert(trip.at == 2 and trip.highest == 1, "the ride opened fast travel by itself")
	-- Going up now would strand the player: their progress couldn't be saved.
	assert(not trip:leave(1) and not trip.target, "went up before the first bulb")
	trip:open(2)
	assert(trip:leave(1), "cannot go up after the first bulb")
end)

test("The floor you are on, and a second trip during the first, are refused", function()
	local trip = openTrip()
	assert(not trip:leave(1), "travelled to the same floor")
	assert(trip:leave(2), "first trip refused")
	assert(not trip:leave(2) and not trip:leave(1), "second trip accepted behind the doors")
	trip:arrive()
	assert(trip.at == 2, "the second request changed the trip")
	trip:arrive()
	assert(trip.at == 2, "arriving twice moved the player")
end)

test("Nonsense from a cheating client is refused", function()
	local trip = openTrip()
	for _, junk in { 0, -1, 3, 1.5, 0 / 0, math.huge, "2", {}, true } :: { unknown } do
		assert(not trip:leave(junk), `accepted {junk}`)
	end
	assert(not trip:leave(nil), "accepted nothing")
end)

test("Only floors that exist can open, and none close again", function()
	local trip = Travel.new(#Balance.floors)
	trip:open(9)
	assert(trip.highest == #Balance.floors, "opened a floor that does not exist")
	trip:open(1)
	assert(trip.highest == #Balance.floors, "closed an open floor")
end)

test("Percent complete counts upgrade levels, and says 100 only at the end", function()
	local levels: { [string]: number } = {}
	for _, upgrade in Balance.upgrades do
		levels[upgrade.key] = 1
	end
	local function percent()
		return Travel.percent(Balance.upgrades, function(key)
			return levels[key]
		end)
	end
	assert(percent() == 0, "a new player is not at 0%")
	levels.coins = 5
	assert(percent() == 25, "4 of 16 levels is not 25%")
	for _, upgrade in Balance.upgrades do
		levels[upgrade.key] = #upgrade.costs + 1
	end
	assert(percent() == 100, "everything bought is not 100%")
	levels.golden -= 1
	assert(percent() == 93, "rounded up before the end")
end)

test("You land just outside floor one's elevator, facing the machine", function()
	local spot = Balance.floors[1].arrive
	assert(spot.x == 0 and spot.z < 20 and spot.z >= 14, "not at the elevator")
	assert(Balance.inBoardRange(spot.x, spot.y, spot.z), "outside the room")
	assert(#Balance.floors == 5, "four floors and the Night Guard's arena are built")
	local two, zone = Balance.floors[2].arrive, Balance.floorTwo.zone
	assert(two.x == 0 and two.z == spot.z, "not at floor two's elevator")
	assert(math.abs(two.y - zone.y) < 0.01, "floor two's landing is at the wrong height")
end)

test("Walking into either elevator counts, and standing where you land does not", function()
	for floor, info in Balance.floors do
		local spot = info.arrive
		if floor == Balance.restart.floor then
			-- His arena has no elevator, so the menu never opens in the middle of the fight.
			assert(not Travel.inElevator(floor, 0, spot.y, 25), "an elevator in the arena")
			continue
		end
		assert(Travel.inElevator(floor, 0, spot.y, 25), `not inside floor {floor}'s car`)
		assert(Travel.inElevator(floor, 3, spot.y, 23), `not inside floor {floor}'s car door`)
		assert(not Travel.inElevator(floor, spot.x, spot.y, spot.z), "the landing spot counts")
		assert(not Travel.inElevator(floor, 0, spot.y, 19), "outside the doors counts")
		assert(not Travel.inElevator(floor, 7, spot.y, 25), "beside the car counts")
	end
	assert(not Travel.inElevator(1, 0, -37, 25), "floor two's car counts as floor one's")
end)

test("The doors take about a second, with time for the ding", function()
	local T = Balance.travel
	local total = T.close + T.shut + T.open
	assert(total >= 0.8 and total <= 1.2, `the trip takes {total} seconds`)
	assert(T.close > 0 and T.open > 0 and T.ding > T.close, "dings before the doors shut")
	assert(T.ding <= T.close + T.shut, "dings after the doors open")
end)

assert(failures == 0, `{failures} travel tests failed`)
print("travel ok")
