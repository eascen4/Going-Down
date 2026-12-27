local Balance = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")
local film = require("../src/client/shots/RepairFirst")
local T = Balance.repair
local hold: number, seconds: number = T.hold, Balance.rideSeconds
local M: { [string]: number } = film.marks
local floor = FloorOne.new(Balance, math.random)
floor.cash = Balance.repairCost
assert(floor:pressElevator(), "funded repair rejected")
local cut: number = M.firstPerson
floor:advance(cut)
assert(floor.riding and floor.floor == 1, "arrived at the first-person cut, before descent")
-- The film the user approved on 27 December 2026.
assert(M.clunk == 3 and M.firstPerson == 5.8 and M.descent == 7.65, "repair beats changed")
local last = 0
for _, mark in
	{ "clunk", "wrenchOff", "rise", "motor", "ding", "firstPerson", "doors", "shut", "descent" }
do
	assert(last < M[mark], `reaction out of order at {mark}`)
	last = M[mark]
end
assert(last < seconds, "the car arrives before it leaves")
assert(hold > 0 and seconds == 11, "hold or total duration changed")
floor:advance(seconds - cut - 0.01)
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
