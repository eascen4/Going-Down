local rules = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")

local Perks = require("../src/shared/Perks")
local function boost(key: string)
	return Perks.value({ shopBulbs = 4, shopRolls = 3 }, key)
end
assert(Perks.boardValue("crank", 2.2, boost) == 0.88, "crank seconds")
assert(Perks.boardValue("crank", 1.6, boost) == 0.64, "next crank seconds")
assert(Perks.boardValue("rolls", 1.1, boost) == 0.55, "roll seconds")
assert(Perks.boardValue("rolls", 0.8, boost) == 0.4, "next roll seconds")
assert(Perks.boardValue("rolls", 0.8, function()
	return 2.5
end) == 0.32, "fastest roll")
assert(Perks.boardValue("speed", 1.6, boost) == 1.6, "changed floor one")

local expected = { { "coins", "speed", "reach" }, { "value", "golden" } }
assert(rules.boards and #rules.boards == 2, "expected two upgrade boards")
local floor = FloorOne.new(rules, math.random)
floor.cash = 1000
for i, board in rules.boards do
	assert(
		#board.items <= 3 and #board.items == #expected[i],
		"board size exceeds the approved split"
	)
	for j, upgrade in board.items do
		local key = upgrade.key
		assert(key == expected[i][j], "wrong board or order")
		local before = floor.cash
		for _, spot in { { 0, -5 }, { -9, 19 }, { -18, -29 }, { 18, 19 }, { 18, -29 }, { 21, -23 } } do
			local visitor = FloorOne.new(rules, math.random)
			visitor.cash = upgrade.costs[1]
			assert(
				visitor:buyAt(key, 1, spot[1], 3, spot[2]),
				`{key} refused at {spot[1]}, {spot[2]}`
			)
			assert(visitor.cash == 0, "wrong charge for room-wide purchase")
		end
		assert(not floor:buyAt(key, 1, -9, 43, -5), "buying from lobby")
		assert(not floor:buyAt(key, 1, 0, 3, 23), "buying inside elevator")
		assert(not floor:buyAt(key, 1, 21, 3, 0), "buying through right wall")
		assert(not floor:buyAt(key, 1, -20, 3, -5), "buying through wall")
		assert(floor:buyAt(key, 1, -7, 3, -5), "cannot buy from shared viewing spot")
		assert(not floor:buyAt(key, 1, -7, 3, -5), "stale click charged twice")
		assert(floor.cash == before - upgrade.costs[1], "wrong amount charged")
	end
end
assert(not floor:buyAt("invalid", 1, -7, 3, -5), "invalid key accepted")

-- Floor two has one board of its own. Its keys share the player's attributes with floor one's.
local two = rules.floorTwo.upgrades
assert(#two == 3, "floor two's board should have three upgrades")
for _, upgrade in two do
	assert(#upgrade.values == #upgrade.costs + 1, `{upgrade.key} has a price without a value`)
	for _, other in rules.upgrades do
		assert(upgrade.key ~= other.key, `{upgrade.key} is used on both floors`)
	end
end
