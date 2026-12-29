-- The timing of the recorded body movements: which one plays, and which of its frames, at any moment.
local Balance = require("../src/shared/Balance")
local BodyMoves = require("../src/shared/BodyMoves")
local GeneratorMotion = require("../src/shared/GeneratorMotion")
local Moves = require("../src/shared/Moves")
local slow, fast =
	require("../src/client/moves/body/CrankSlow"), require("../src/client/moves/body/CrankFast")
local common, rare =
	require("../src/client/moves/body/BadgeCommon"), require("../src/client/moves/body/BadgeRare")
local button, lock =
	require("../src/client/moves/body/PayButton"), require("../src/client/moves/body/PayLock")
local swings = {
	Right = require("../src/client/moves/body/WrenchRight"),
	Overhead = require("../src/client/moves/body/WrenchOverhead"),
	Trunk = require("../src/client/moves/body/WrenchTrunk"),
}

local function near(a: number, b: number, by: number?): boolean
	return math.abs(a - b) < (by or 1e-6)
end
local function track(text: string): { number }
	local list = {}
	for index, row in Moves.read(text, 1) do
		list[index] = row[1]
	end
	return list
end

-- The wrench. The hit is where the game counts it, and a swing is over before the next can start.
local three = Balance.floorThree
for name, swing in swings do
	assert(near(swing.marks.impact / swing.fps, three.windUp), `{name} hits at the wrong moment`)
	assert((swing.frames - 1) / swing.fps <= three.swingSeconds, `{name} is not over in time`)
	local yaw = track(swing.yaw)
	assert(near(yaw[1], -38) and near(yaw[#yaw], -38), `{name} does not end as it is carried`)
	assert(near(yaw[swing.marks.impact + 1], 0, 0.1), `{name} does not hit with the jaws`)
end
assert(BodyMoves.swing(1, false) ~= BodyMoves.swing(2, false), "the two swings don't take turns")
assert(BodyMoves.swing(1, false) == BodyMoves.swing(3, false), "the two swings don't take turns")
for count = 1, 2 do
	assert(BodyMoves.swing(count, true) == "Trunk", "not the heavy swing")
end
for count = 1, 2 do
	assert(swings[BodyMoves.swing(count, false)], "a swing without a recording")
end

-- It aims at the trunk if that is hit, or else at the nearest case.
local function hit(kind: string, x: number, z: number)
	return { kind = kind, x = x, z = z }
end
local close, far, trunk = hit("case", 1, 0), hit("big", 4, 0), hit("trunk", 6, 0)
assert(BodyMoves.aim({ far, close }, 0, 0) == close, "not the nearest case")
assert(BodyMoves.aim({ close, trunk, far }, 0, 0) == trunk, "not the trunk")
assert(BodyMoves.aim({}, 0, 0) == nil, "aims at nothing")

-- The crank: the body goes where the handle is.
for name, clip in { slow = slow, fast = fast } :: { [string]: typeof(slow) } do
	local degrees = track(clip.handle)
	assert(#degrees == clip.frames, "a frame without a handle")
	for _, frame in { 0, 7.5, 20, clip.frames - 1 } do
		local from = degrees[math.floor(frame) + 1]
		local to = degrees[math.min(math.floor(frame) + 2, clip.frames)]
		local angle = math.rad(from + (to - from) * (frame % 1))
		for _, rounds in { 0, 1, 5 } do
			local got =
				BodyMoves.crankFrame(degrees, clip.turns, angle + rounds * clip.turns * 2 * math.pi)
			local off = math.abs(got - frame)
			assert(math.min(off, clip.frames - off) < 1e-3, `{name}: frame {got}, not {frame}`)
		end
	end
	-- Between the last frame and the first.
	local last = BodyMoves.crankFrame(degrees, clip.turns, clip.turns * 2 * math.pi - 0.01)
	assert(last > clip.frames - 1 and last < clip.frames, `{name} jumps when it starts again`)
	-- It slips back a little just before a bulb, also below nothing.
	local back = BodyMoves.crankFrame(degrees, clip.turns, -0.01)
	assert(back > clip.frames - 1 and back < clip.frames, `{name} can't turn back`)
end
assert(BodyMoves.crankPace(4) == 0 and near(BodyMoves.crankPace(1.6), 1), "wrong pace")

-- The handle now turns as unevenly as in the recording, in the same time.
for seconds, clip in { [4] = slow, [1.6] = fast } :: { [number]: typeof(slow) } do
	local degrees = track(clip.handle)
	local motion = GeneratorMotion.new()
	local even = 0
	local worst, before = 0, 0
	local steps = {}
	for step = 1, 60 * 20 do
		local pose = motion:step(1 / 60, 1, 0.3, seconds)
		even += 6.2 * math.sqrt(4 / seconds) / 60
		if step > 60 * 10 then
			local frame = BodyMoves.crankFrame(degrees, clip.turns, pose.turn)
			local round = 2 * math.pi * clip.turns
			local meant = (even % round) / round * clip.frames
			local off = math.abs(frame - meant)
			worst = math.max(worst, math.min(off, clip.frames - off))
			table.insert(steps, pose.turn - before)
		end
		before = pose.turn
	end
	assert(worst < 0.35, `the handle is {worst} frames from the recording`)
	table.sort(steps)
	assert(steps[1] > 0 and steps[#steps] > steps[1] * 1.15, "the handle turns evenly")
end

-- Paying. The body first has to be at the spot; the hand then touches, and lets go when it is paid.
local hold = Balance.repair.hold
local pay = BodyMoves.payFrame
for _, clip in { button.marks.held / button.fps, lock.marks.held / lock.fps } do
	assert(near(clip, hold), "recorded for another hold")
end
assert(pay(0.4, nil, nil, hold, 30) == nil, "starts before he is there")
assert(pay(0.2, 0.2, nil, hold, 30) == 0, "does not start at its beginning")
assert(near(assert(pay(hold, 0, nil, hold, 30)), 30), "not paid when the time is up")
assert(near(assert(pay(hold, 0.4, nil, hold, 30)), 30), "a late start is not made up for")
assert(near(assert(pay(hold + 0.2, 0.4, hold, hold, 30)), 36), "does not let go afterwards")
assert(pay(0.6, 0, 0.5, hold, 30) == nil, "goes on after letting go early")
assert(pay(0.4, 0, 0.5, hold, 30) ~= nil, "lets go before its time")
assert(pay(hold + 0.1, hold - 0.05, nil, hold, 30) == nil, "starts when there is no time left")
-- A device can report the release a moment before the end.
assert(pay(hold + 0.2, 0, hold - 0.02, hold, 30) ~= nil, "a paid hold counts as let go")

-- The badge press. The blow, and the badge in the hand, are on time at every speed of rolling.
for _, seconds in Balance.floorFour.upgrades[2].values do
	for _, strength in { 0, 0.4, 1 } do
		local roll = BodyMoves.roll(100, seconds, strength)
		assert(roll.rare == (strength > 0), "rare for the wrong badges")
		local clip = if roll.rare then rare else common
		local stops = 100 + seconds * 0.8
		assert(near(BodyMoves.badgeFrame(roll, 100), 0))
		assert(near(BodyMoves.badgeFrame(roll, stops), clip.marks.blow, 1e-3), "misses the blow")
		-- From BadgePress.luau.
		local pace = math.clamp(seconds / 2, 0.45, 1)
		local lands = 0.07 + 0.16 * strength + 0.1 * pace + 0.55 * pace
		assert(
			near(BodyMoves.badgeFrame(roll, stops + lands), clip.marks.badge, 0.5),
			"misses the badge"
		)
		assert(BodyMoves.badgeFrame(roll, stops + 9) > clip.frames, "never ends")
	end
end
local rolls = assert(require("../src/shared/Perks").item("shopRolls"), "missing perk")
for _, boost in rolls.values do
	for _, base in Balance.floorFour.upgrades[2].values do
		local seconds = base / boost
		for _, strength in { 0, 0.4, 1 } do
			local last = BodyMoves.roll(0, seconds, strength)
			local nextRoll = BodyMoves.roll(seconds, seconds, 0)
			local caught = last.stops + last.lands
			assert(caught + 0.05 < nextRoll.stops, "next blow cuts off catch")
			if caught >= seconds then
				local doing = BodyMoves.playing(last, nextRoll, caught, rare.frames)
				local frame = BodyMoves.badgeFrame(doing, caught)
				assert(
					BodyMoves.catching(
						last,
						caught,
						frame,
						if doing.rare then rare.frames - 1 else 105
					),
					"hand left early"
				)
			end
		end
	end
end

-- A rare badge is enjoyed to its end, but he ducks in time for the next blow. A common one makes way.
local function playing(last: BodyMoves.Roll?, now: BodyMoves.Roll, at: number): BodyMoves.Roll
	return BodyMoves.playing(last, now, at, rare.frames)
end
local first, second = BodyMoves.roll(100, 2.5, 1), BodyMoves.roll(102.5, 2.5, 0)
assert(playing(nil, first, 101) == first, "the first roll does not show")
assert(playing(first, second, 103) == first, "a rare badge is cut off")
assert(playing(first, second, 104.45) == second, "does not duck")
assert(playing(first, second, 110) == second, "goes back to the last badge")
assert(playing(BodyMoves.roll(100, 2.5, 0), second, 102.6) == second, "a common badge lingers")

-- An arm that reaches: where the elbow goes, along the line to the hand and away from it.
local along, off = BodyMoves.elbow(3, 4, 5)
assert(near(along, 1.8) and near(off, 2.4), "wrong elbow")
along, off = BodyMoves.elbow(1, 1, 9)
assert(near(along, 1, 0.01) and off < 0.1, "a hand too far away does not straighten the arm")
along, off = BodyMoves.elbow(1, 1, 0)
assert(along == along and off == off and off <= 1, "breaks at no distance")
print("body moves: ok")
