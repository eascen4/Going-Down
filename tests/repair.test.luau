local Balance = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")
local T = Balance.repair
local floor = FloorOne.new(Balance, math.random)
floor.cash = Balance.repairCost
assert(floor:pressElevator(), "funded repair rejected")
floor:advance(T.firstPerson)
assert(floor.riding and floor.floor == 1, "arrived at the first-person cut, before descent")
assert(T.shake == 3 and T.firstPerson == 5 and T.descent == 7, "repair beats changed")
assert(
	T.shake < T.stand and T.stand < T.upright and T.upright < T.ding and T.ding < T.firstPerson,
	"reaction out of order"
)
assert(T.hold > 0 and Balance.rideSeconds == 11, "hold or total duration changed")
floor:advance(5.99)
assert(floor.riding and not floor:pressElevator(), "accepted a repeat during braking")
floor:advance(0.02)
assert(not floor.riding and floor.floor == 2 and floor.cash == 0, "arrival or payment incorrect")

-- Studio sends HoldEnded immediately before Triggered even for a completed hold.
local function tryHold(duration: number, delay: number)
	local candidate = FloorOne.new(Balance, math.random)
	candidate.cash = Balance.repairCost
	candidate:beginHold(10)
	candidate:endHold(10 + duration)
	return candidate:finishHold(10 + duration + delay, T)
end
assert(tryHold(T.hold, 0.001), "completed hold discarded before Triggered")
assert(not tryHold(0.3, 0.7), "short hold accepted after release")
assert(not tryHold(T.hold, 1), "stale trigger accepted")
