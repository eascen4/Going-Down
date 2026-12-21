-- The generator: where cranking counts, what it finds, and what the bulbs do.
local Balance = require("../src/shared/Balance")
local FloorTwo = require("../src/shared/FloorTwo")
local rules = Balance.floorTwo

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
	assert(rules.firstFindSeconds < rules.findSeconds, "the first bulb is not sooner")
	assert(#room:crank(rules.firstFindSeconds - 0.1) == 0, "found early")
	assert(#room:crank(0.2) == 1, "the first bulb is late")
	assert(#room:crank(rules.findSeconds - 0.2) == 0, "the second bulb came early")
	assert(#room:crank(0.2) == 1, "the second bulb is late")
	assert(#room:crank(rules.findSeconds * 3) == 3, "a long wait lost bulbs")
end)

test("The first of each kind is new once, and counts toward the percent", function()
	local room = fixed(0)
	assert(room:percent() == 0, "a new room is not at 0%")
	local first = room:crank(rules.firstFindSeconds)[1]
	assert(first.bulb.key == "service" and first.new, "the first find is wrong")
	assert(room:percent() == 16, "one of six is not 16%")
	local again = room:crank(rules.findSeconds)[1]
	assert(not again.new and room:count("service") == 2, "a repeat counted as new")
	assert(room:percent() == 16, "a repeat raised the percent")
	assert(#rules.bulbs == 6, "expected six bulbs")
end)

test("Every bulb raises coin value and luck, and rarer ones raise them more", function()
	local room = fixed(0)
	assert(room:coinBoost() == 1 and room:luck() == 1, "a boost before any bulb")
	room:crank(rules.firstFindSeconds + rules.findSeconds)
	local service = rules.bulbs[1]
	assert(near(room:coinBoost(), 1 + 2 * service.value), "wrong coin boost")
	assert(near(room:luck(), 1 + 2 * service.luck), "wrong luck")
	for index = 2, #rules.bulbs do
		local bulb, before = rules.bulbs[index], rules.bulbs[index - 1]
		assert(bulb.weight < before.weight, `{bulb.key} is not rarer`)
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

assert(failures == 0, `{failures} floor two tests failed`)
print("floor two ok")
