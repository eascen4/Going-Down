-- The opening's running order, and when the server lets the machine start.
local Balance = require("../src/shared/Balance")
local Opening = require("../src/shared/Opening")
local Progress = require("../src/first/Progress")
local film = require("../src/client/shots/Opening")
local T, M = Balance.opening, film.marks

-- Each moment follows the one before it.
local order = {
	M.doors,
	M.open,
	M.lamp1,
	M.lamp5,
	M.close,
	M.shut,
	M.drop,
	M.worse,
	M.bump,
	M.jam,
	M.black,
	M.arrive,
	M.light,
	M.reopen,
	M.machine,
	M.shake,
	M.stepBack,
}
for i = 2, #order do
	assert(order[i] > order[i - 1], `Moment {i} comes too early`)
end

-- The player gets a few seconds of the lobby, and its doors have shut before the drop.
assert(M.lamp1 - M.open >= 2, "No time to look at the lobby")
assert(M.drop >= M.shut, "The car drops with its doors open")
-- Roblox fades lamps in over about a second once they come into view, which is as soon as it is black.
assert(M.reopen - M.black >= 1.3, "Floor one's lamps would fade in as the doors open")
assert(T.machine <= 20, "The opening keeps the player waiting too long")

-- The machine waits for the player's scene to start, however long loading took.
local joined = 100
assert(Opening.machineAt(joined, 103, T) == 103 + T.machine, "Wrong start")
assert(Opening.machineAt(joined, 112, T) == 112 + T.machine, "Ignored slow loading")
-- A device that never reports, or reports very late, can't hold up the game forever.
local latest = joined + T.reportLimit + T.machine
assert(Opening.machineAt(joined, nil, T) == latest, "Stuck without a report")
assert(Opening.machineAt(joined, joined + 500, T) == latest, "Held up by a late report")
assert(T.reportLimit > Progress.timings.limitSeconds, "Gives up before the loading screen does")

-- A test start skips the opening, but never in the real game.
assert(Opening.testCoins(true, 2000) == 2000, "Studio ignored the test start")
assert(Opening.testCoins(true, 0) == 0, "Can't skip the opening without coins")
assert(Opening.testCoins(true, nil) == nil, "Skipped the opening unasked")
assert(Opening.testCoins(true, "2000") == nil, "Accepted text as coins")
assert(Opening.testCoins(false, 2000) == nil, "Players could start with test coins")
print("opening ok")
