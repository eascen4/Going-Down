local rules = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")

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
		for _, spot in { { 0, -5 }, { -9, 19 }, { -14, -19 }, { 14, 19 }, { 14, -19 }, { 17, -13 } } do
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
		assert(not floor:buyAt(key, 1, 17, 3, 0), "buying through right wall")
		assert(not floor:buyAt(key, 1, -16, 3, -5), "buying through wall")
		assert(floor:buyAt(key, 1, -7, 3, -5), "cannot buy from shared viewing spot")
		assert(not floor:buyAt(key, 1, -7, 3, -5), "stale click charged twice")
		assert(floor.cash == before - upgrade.costs[1], "wrong amount charged")
	end
end
assert(not floor:buyAt("invalid", 1, -7, 3, -5), "invalid key accepted")
