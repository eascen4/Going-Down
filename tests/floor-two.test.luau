-- The generator: where cranking counts, what it finds, and what the bulbs do.
local Balance = require("../src/shared/Balance")
local FloorTwo = require("../src/shared/FloorTwo")
local FloorOne = require("../src/shared/FloorOne")
local Luck = require("../src/shared/Luck")
local rules = Balance.floorTwo
-- Seconds between bulbs before any upgrade.
local pace = rules.upgrades[1].values[1]

local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end
-- A roll of 0 is always the most common bulb, and one just below 1 the rarest.
local function fixed(roll: number)
	return FloorTwo.new(rules, function()
		return roll
	end)
end

test("Cranking counts all the way around the generator, and only there", function()
	local zone = rules.zone
	local x, z, y = zone.x, zone.z, zone.y
	for _, spot in { { x, z + 7 }, { x, z - 7 }, { x + 10, z }, { x - 10, z } } do
		assert(FloorTwo.inZone(rules, spot[1], y, spot[2]), `refused at {spot[1]}, {spot[2]}`)
	end
	local long, short = zone.halfX, zone.halfZ
	assert(FloorTwo.inZone(rules, x + long - 0.1, y, z), "refused just inside the line")
	assert(not FloorTwo.inZone(rules, x + long + 0.1, y, z), "accepted outside the line")
	assert(not FloorTwo.inZone(rules, x, y, z + short + 0.1), "accepted outside the line")
	assert(not FloorTwo.inZone(rules, x + long - 0.1, y, z + short - 0.1), "corner not rounded")
	assert(not FloorTwo.inZone(rules, x, 3, z + 4), "cranked from floor one")
	assert(FloorTwo.inZone(rules, x, y + 5, z + 4), "a jump interrupts the crank")
	local spot = Balance.floors[2].arrive
	assert(not FloorTwo.inZone(rules, spot.x, spot.y, spot.z - 5), "cranks right at the elevator")
end)

test("The first bulb comes sooner, then they come at a steady pace", function()
	local room = fixed(0)
	assert(rules.firstFindSeconds < pace, "the first bulb is not sooner")
	assert(#room:crank(rules.firstFindSeconds - 0.1) == 0, "found early")
	assert(#room:crank(0.2) == 1, "the first bulb is late")
	assert(#room:crank(pace - 0.2) == 0, "the second bulb came early")
	assert(#room:crank(0.2) == 1, "the second bulb is late")
	assert(#room:crank(pace * 3) == 3, "a long wait lost bulbs")
end)

test("The first of each kind is new once, and counts toward the percent", function()
	local room = fixed(0)
	assert(room:percent() == 0, "a new room is not at 0%")
	local first = room:crank(rules.firstFindSeconds)[1]
	assert(first.bulb.key == "service" and first.new, "the first find is wrong")
	assert(room:percent() == 16, "one of six is not 16%")
	local again = room:crank(pace)[1]
	assert(not again.new and room:count("service") == 2, "a repeat counted as new")
	assert(room:percent() == 16, "a repeat raised the percent")
	assert(#rules.bulbs == 6, "expected six bulbs")
end)

test("Every bulb raises coin value and luck, and rarer ones raise them more", function()
	local room = fixed(0)
	assert(room:coinBoost() == 1 and room:luck() == 1, "a boost before any bulb")
	room:crank(rules.firstFindSeconds + pace)
	local service = rules.bulbs[1]
	assert(near(room:coinBoost(), 1 + 2 * service.value), "wrong coin boost")
	assert(near(room:luck(), 1 + 2 * service.luck), "wrong luck")
	for index = 2, #rules.bulbs do
		local bulb, before = rules.bulbs[index], rules.bulbs[index - 1]
		assert(bulb.oneIn > before.oneIn, `{bulb.key} is not rarer`)
		assert(bulb.value > before.value and bulb.luck > before.luck, `{bulb.key} is not better`)
	end
end)

test("Luck makes every bulb but the plain one more likely", function()
	local plain, lucky = FloorTwo.chances(rules, 1), FloorTwo.chances(rules, 3)
	local total = 0
	for index, chance in lucky do
		total += chance
		if index == 1 then
			assert(chance < plain[index], "the plain bulb did not become rarer")
		else
			assert(chance > plain[index], "luck did not help")
		end
	end
	assert(near(total, 1), "the chances do not add up")
end)

test("Finds follow the odds", function()
	math.randomseed(7)
	local room = FloorTwo.new(rules, math.random)
	local chances = FloorTwo.chances(rules, 1)
	local seen: { [string]: number } = {}
	for _ = 1, 40000 do
		local bulb = room:roll(1)
		seen[bulb.key] = (seen[bulb.key] or 0) + 1
	end
	for index, bulb in rules.bulbs do
		local share = (seen[bulb.key] or 0) / 40000
		assert(math.abs(share - chances[index]) < 0.01, `{bulb.key} came up {share}`)
	end
	assert(fixed(0.999999):roll(1).key == "window", "the last roll is not the rarest bulb")
end)

test("Something odd shows early", function()
	-- The user's wish: the red bulb blinks on the wall within the first minute or so.
	local within, runs = 0, 2000
	math.randomseed(3)
	for _ = 1, runs do
		local room = FloorTwo.new(rules, math.random)
		room:crank(75)
		if room:count("switchboard") > 0 then
			within += 1
		end
	end
	assert(within / runs > 0.8, `only {100 * within / runs}% see it in 75 seconds`)
end)

local function rich()
	return { cash = 1e6 }
end
local spot = { x = 0, y = rules.zone.y, z = 5 }

test("Each upgrade changes what cranking gives", function()
	local room = fixed(0)
	room:crank(rules.firstFindSeconds)
	local wallet = rich()
	assert(room:buyAt(wallet, "more", 1, spot.x, spot.y, spot.z), "purchase refused")
	assert(wallet.cash == 1e6 - rules.upgrades[3].costs[1], "wrong price")
	assert(#room:crank(0.01) == 2, "a purchase does not answer with two bulbs at once")
	assert(room:buyAt(wallet, "crank", 1, spot.x, spot.y, spot.z), "purchase refused")
	room:crank(0.01)
	local faster = rules.upgrades[1].values[2]
	assert(#room:crank(faster - 0.05) == 0 and #room:crank(0.1) == 2, "the crank is not faster")
end)

test("Rarer bulbs changes the bulbs' odds, not the coins' luck", function()
	local seen = {}
	for level = 1, 2 do
		math.randomseed(5)
		local room, plain = FloorTwo.new(rules, math.random), 0
		if level == 2 then
			assert(room:buyAt(rich(), "rare", 1, spot.x, spot.y, spot.z), "purchase refused")
		end
		assert(room:luck() == 1, "the upgrade leaked into the coins' luck")
		for _, find in room:crank(200) do
			plain += if find.bulb.key == "service" then 1 else 0
		end
		seen[level] = plain
	end
	assert(seen[2] < seen[1], "plain bulbs are as common as before")
end)

test("The generator stands in the middle of the room", function()
	local room, zone = rules.room, rules.zone
	assert(zone.x == 0 and zone.z == (room.back + room.front) / 2, "off center")
end)

test("The board sells only fairly, and only inside the room", function()
	local room = fixed(0)
	local cost = rules.upgrades[1].costs[1]
	local function try(cash: number, level: number, x: number, y: number, z: number)
		local wallet = { cash = cash }
		local ok = room:buyAt(wallet, "crank", level, x, y, z)
		assert(ok or wallet.cash == cash, "a refused purchase cost coins")
		return ok
	end
	assert(not try(cost - 1, 1, 0, -37, 5), "sold too cheaply")
	assert(not try(cost, 2, 0, -37, 5), "sold a level that was not shown")
	assert(not try(cost, 1, 0, 3, 5), "sold on floor one")
	assert(not try(cost, 1, 0, -37, 25), "sold inside the elevator")
	assert(not try(cost, 1, 25, -37, 5), "sold through the wall")
	assert(not room:buyAt(rich(), "coins", 1, 0, -37, 5), "sold floor one's upgrade")
	assert(try(cost, 1, 22, -37, -37), "refused in the far corner")
	assert(not try(cost, 1, 0, -37, 5), "a stale click charged twice")
	for level = 2, #rules.upgrades[1].costs do
		assert(room:buyAt(rich(), "crank", level, 0, -37, 5), "refused a later level")
	end
	assert(room:cost("crank") == nil, "still for sale at the top level")
end)

test("The first trip back up pays for two upgrades, or one without golden coins", function()
	local function trip(golden: boolean): number
		local cash = {}
		for seed = 1, 20 do
			math.randomseed(seed)
			local floor, room = FloorOne.new(Balance, math.random), FloorTwo.new(rules, math.random)
			floor.cash = 1e6
			for _, upgrade in Balance.upgrades do
				for _ in if golden or upgrade.key ~= "golden" then upgrade.costs else {} do
					assert(floor:buy(upgrade.key), "setup")
				end
			end
			floor.cash = 0
			local last = 0
			-- A minute of cranking, then the way up and a sweep.
			for tick = 1, 850 do
				if tick <= 600 then
					room:crank(0.1)
					floor.coinBoost, floor.luck = room:coinBoost(), room:luck()
				end
				for _, shake in floor:advance(0.1) do
					for _, coin in shake do
						last = coin.id
					end
				end
			end
			for id = 1, last do
				floor:collect(id)
			end
			table.insert(cash, floor.cash)
		end
		-- The middle one: a rare bulb this early would skew an average.
		table.sort(cash)
		return cash[10]
	end
	local costs = {}
	for _, upgrade in rules.upgrades do
		table.insert(costs, upgrade.costs[1])
	end
	table.sort(costs)
	local full, plain = trip(true), trip(false)
	print(string.format("first trip up: %d coins, %d without golden", full, plain))
	assert(full >= costs[1] + costs[2], "cannot afford two")
	assert(plain >= costs[1], "cannot afford one")
	assert(full < costs[1] + costs[2] + costs[3], "affords the whole board at once")
end)

test("The list shows short odds that follow luck, and the same boosts the server uses", function()
	local shown = {}
	for index, chance in FloorTwo.chances(rules, 1) do
		shown[index] = Luck.odds(chance)
	end
	assert(table.concat(shown, " ", 2) == "1/5 1/8 1/120 1/8K 1/500K", table.concat(shown, " "))
	assert(Luck.odds(FloorTwo.chances(rules, 2)[6]) == "1/250K", "luck does not show in the odds")
	local room = fixed(0.999999)
	room:crank(rules.firstFindSeconds + 2 * pace)
	for _, kind in { "value", "luck" } do
		local total = FloorTwo.boost(rules, function(key)
			return room:count(key)
		end, kind)
		local real = if kind == "value" then room:coinBoost() else room:luck()
		assert(near(total, real), `the listed {kind} is not the real one`)
	end
end)

test("Each kind has a limit, smaller for rarer bulbs, and stops adding there", function()
	for index = 2, #rules.bulbs do
		assert(rules.bulbs[index].limit < rules.bulbs[index - 1].limit, "a rarer bulb allows more")
	end
	local room = fixed(0)
	local service = rules.bulbs[1]
	room:crank(rules.firstFindSeconds + (service.limit - 2) * pace)
	assert(room:count("service") == service.limit - 1, "wrong setup")
	local last = room:crank(pace)[1]
	assert(last.counted and room:count("service") == service.limit, "the last one did not count")
	local boost, luck = room:coinBoost(), room:luck()
	assert(near(boost, 1 + service.limit * service.value), "wrong boost at the limit")
	local extra = room:crank(pace)[1]
	assert(not extra.counted and not extra.new, "one too many counted")
	assert(room:count("service") == service.limit, "went over the limit")
	assert(room:coinBoost() == boost and room:luck() == luck, "an extra bulb still added something")
end)

test("Two at once cannot slip past the limit", function()
	local room = fixed(0)
	local service = rules.bulbs[1]
	room:crank(rules.firstFindSeconds + (service.limit - 2) * pace)
	assert(room:buyAt(rich(), "more", 1, spot.x, spot.y, spot.z), "purchase refused")
	local pair = room:crank(0.01)
	assert(pair[1].counted and not pair[2].counted, "the second one counted")
	assert(room:count("service") == service.limit, "went over the limit")
end)

test("Filling the first four kinds takes a visit; the two rarest are for coming back", function()
	-- Every upgrade bought, so this is the shortest it can take; prices make it longer.
	math.randomseed(11)
	local room = FloorTwo.new(rules, math.random)
	for _, upgrade in rules.upgrades do
		for level = 1, #upgrade.costs do
			assert(room:buyAt(rich(), upgrade.key, level, spot.x, spot.y, spot.z), "setup")
		end
	end
	local seconds = 0
	repeat
		room:crank(1)
		seconds += 1
		local full = true
		for index = 1, 4 do
			local bulb = rules.bulbs[index]
			full = full and room:count(bulb.key) == bulb.limit
		end
	until full or seconds > 1200
	assert(seconds > 30 and seconds < 300, `the fourth kind was full after {seconds} seconds`)
end)

-- The user's scale on reaching the Night Guard: four kinds full, everything bought.
test("The Night Guard's arrival: one coin in five golden, the Window bulb out of reach", function()
	local luck = FloorTwo.boost(rules, function(key)
		for index, bulb in rules.bulbs do
			if bulb.key == key then
				return if index <= 4 then bulb.limit else 0
			end
		end
		return 0
	end, "luck")
	local golden = Balance.upgrades[5].values
	local share = golden[#golden] * luck
	assert(share > 0.17 and share < 0.23, `{share} of the coins are golden`)
	local crank, rare, more =
		rules.upgrades[1].values, rules.upgrades[2].values, rules.upgrades[3].values
	local chances = FloorTwo.chances(rules, luck * rare[#rare])
	local function minutes(index: number): number
		return crank[#crank] / more[#more] / chances[index] / 60
	end
	assert(minutes(4) < 1, "the Moth bulb is too rare")
	assert(minutes(5) > 2 and minutes(5) < 10, `the Guard's bulb takes {minutes(5)} minutes`)
	assert(minutes(6) > 120, `the Window bulb takes only {minutes(6)} minutes`)
end)

assert(failures == 0, `{failures} floor two tests failed`)
print("floor two ok")
