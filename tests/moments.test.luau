-- The moments the playtest panel can jump to. Each is a save a real player could have.
local Balance = require("../src/shared/Balance")
local Saves = require("../src/shared/Saves")
local Moments = require("../src/shared/Moments")
local Restart = require("../src/shared/Restart")

local NOW = 1_800_000_000
local full = string.rep("é", 500)
assert(Moments.note(full) == full, "valid note changed")
assert(Moments.note(full .. "a") == nil, "long note silently shortened")
assert(Moments.note(string.rep("a", 999) .. "é") == nil, "split a character")

local listed = {}
for _, moment in Moments.list do
	assert(not listed[moment.key], `{moment.key} is listed twice`)
	assert(moment.name ~= "", `{moment.key} has no name`)
	listed[moment.key] = true
end
for _, key in
	{
		"new",
		"repair",
		"dark",
		"bulbs",
		"luggage",
		"gate",
		"away",
		"badges",
		"boss",
		"win",
		"lobby",
	}
do
	assert(listed[key], `{key} is missing from the panel`)
end
assert(Moments.save("nonsense", NOW) == nil, "an unknown moment")
assert(Moments.save("new", NOW) == nil, "a new player has no save")

local function load(key: string)
	local data = Moments.save(key, NOW)
	assert(data and Saves.valid(data), `{key} is not a save the game accepts`)
	return Saves.new(data), data
end

local repair = load("repair")
assert(repair.trip.at == 1 and repair.floor.floor == 1, "the repair is still to do")
assert(repair.floor.cash >= Balance.repairCost, "the repair can be paid")

local dark = load("dark")
assert(dark.trip.at == 2 and dark.trip.highest == 1, "floor two before its first bulb")

local bulbs = load("bulbs")
assert(bulbs.trip.at == 2 and not bulbs.generator.repaired, "floor two, before going deeper")
-- The Guard's and Window bulbs need more luck than a player has by then.
for index, bulb in Balance.floorTwo.bulbs do
	local have = if index <= 4 then bulb.limit else 0
	assert(bulbs.generator:count(bulb.key) == have, `wrong number of {bulb.key}`)
end
for _, upgrade in Balance.floorTwo.upgrades do
	assert(bulbs.generator:cost(upgrade.key) == nil, `{upgrade.key} is not bought out`)
end
assert(bulbs.floor.cash >= Balance.floorTwo.repairCost, "the second repair can be paid")

local luggage = load("luggage")
assert(luggage.trip.at == 3 and luggage.luggage.keys == 0, "floor three from the start")
assert(not luggage.luggage.sweeper, "no sweeper yet")

local gate = load("gate")
assert(gate.trip.at == 3 and not gate.luggage.sweeper, "the gate is still shut")
assert(gate.luggage.keys >= Balance.floorThree.gateCost, "the gate can be paid")

local boss, before = load("boss")
assert(Restart.open(before), "too few badges to fix the elevator down to him")
assert(not boss.badges.repaired and not Restart.reach(boss), "it is already fixed")

local away, data = load("away")
assert(away.luggage.sweeper, "the sweeper earns while away")
assert(data.savedAt == NOW - 7200, "gone for two hours")
assert(Saves.payAway(away, data, NOW) > 0, "the sweeper earned something")
