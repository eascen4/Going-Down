-- When the loading screen may lift, and what its bar and needle show on the way.
local Progress = require("../src/first/Progress")
local T = Progress.timings

local FRAME = 1 / 60
type State = { arrived: boolean, inView: boolean }

-- Runs frames of one length until done or out of time. Returns the seconds taken.
local function run(
	progress: Progress.Progress,
	seconds: number,
	frame: number,
	state: State
): number
	local time = 0
	while time < seconds and not progress.done do
		local before = progress.share
		progress:step(frame, state)
		assert(progress.share >= before, "The bar went backwards")
		assert(progress.share <= 1, "The bar overfilled")
		time += frame
	end
	return time
end
local waiting = { arrived = false, inView = false }
local arrived = { arrived = true, inView = false }
local ready = { arrived = true, inView = true }

-- A slow connection: the bar keeps moving, but never claims the hotel has arrived.
local slow = Progress.new()
run(slow, 5, FRAME, waiting)
local early = slow.share
assert(early > 0.1, "The bar should move at once")
run(slow, 300, FRAME, waiting)
assert(slow.share > early and slow.share <= T.arriveShare, "Too full before the hotel arrived")
assert(not slow.done, "Lifted before the hotel arrived")

-- Lamps need their time in view, even when everything arrived instantly.
local quick = Progress.new()
local took = run(quick, 60, FRAME, ready)
assert(quick.done and quick.share == 1, "The bar must be full when the screen lifts")
assert(took >= T.settleSeconds and took < T.settleSeconds + 1, `Lifted after {took}s`)

-- Time spent looking elsewhere doesn't count: lamps fade in again once they come into view.
local away = Progress.new()
run(away, T.settleSeconds, FRAME, arrived)
assert(not away.done, "Counted lamps that were out of view")
assert(run(away, 60, FRAME, ready) >= T.settleSeconds - 0.1, "Lifted before the lamps settled")

-- A struggling device draws few frames, so it gets longer.
local struggling = Progress.new()
assert(run(struggling, 60, 0.25, ready) > T.settleSeconds * 2, "One long freeze counted in full")

-- Nobody gets stuck: if the first view never reports in, the screen lifts anyway.
local stuck = Progress.new()
local gaveUp = run(stuck, 120, FRAME, arrived)
assert(
	stuck.done and stuck.share == 1 and gaveUp < T.limitSeconds + 1,
	"Stuck on the loading screen"
)

-- The needle starts at the top floor, rests on floors on the way, and ends on the lobby.
assert(Progress.needle(0) == 0 and Progress.needle(1) == Progress.lobby, "Needle ends wrong")
local last, resting = 0, 0
for i = 0, 1000 do
	local at = Progress.needle(i / 1000)
	assert(at >= last, "The needle went back up")
	resting += if at == last then 1 else 0
	last = at
end
assert(resting > 200, "The needle should pause at floors")
print("loading ok")
