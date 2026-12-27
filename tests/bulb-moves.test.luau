-- The recorded flights of floor two's bulbs, and what is added to them: from the cup to the socket.
local BulbFlight = require("../src/shared/BulbFlight")
local BulbPop = require("../src/client/moves/BulbPop")
local BulbLoops = require("../src/client/moves/BulbLoops")
local Balance = require("../src/shared/Balance")
local Moves = require("../src/shared/Moves")

local marks = BulbPop.marks
for _, bulb in Balance.floorTwo.bulbs do
	local name = string.upper(string.sub(bulb.key, 1, 1)) .. string.sub(bulb.key, 2)
	local rows = Moves.read(assert(BulbPop.tracks[name], `no flight for {name}`), 7)
	-- Out of the machine, in front of the wall and below the socket.
	assert(rows[1][3] > 20 and rows[1][2] < -4, `{name} does not start in the machine`)
	local last = rows[#rows]
	for index, value in { 0, 0, 0, 0, 0, 0, 1 } do
		assert(math.abs(last[index] - value) < 0.002, `{name} does not end in its socket`)
	end
	-- The old bulb is out of the way before the new one arrives, and gone at the end.
	local dead = Moves.read(assert(BulbPop.dead[name], `no dead bulb for {name}`), 8)
	assert(dead[#dead][8] == 0, `the dead bulb of {name} stays on the floor`)
	assert(#dead / BulbPop.fps < marks.seated, `the dead bulb of {name} is still there`)
	local under = Moves.at(dead, marks.underSocket * BulbPop.fps)
	assert(under[2] < -5, `the dead bulb of {name} is in the way`)
end
assert(marks.top < marks.shoot and marks.shoot < marks.underSocket, "marks out of order")

-- Several at once stand apart on top of the machine, and each still ends in its own socket.
assert(BulbFlight.aside(0, marks) == 0, "leaves the cup to the side")
assert(BulbFlight.aside(marks.top, marks) == 1, "not apart at the top")
assert(BulbFlight.aside(marks.shoot, marks) == 1, "not apart while it hangs")
assert(BulbFlight.aside(marks.underSocket, marks) == 0, "misses its socket")
for t = 0, 3, 0.02 do
	local step = math.abs(BulbFlight.aside(t + 0.02, marks) - BulbFlight.aside(t, marks))
	assert(step < 0.12, `jumps sideways at {t} s`)
end

-- One you have already: hangs like a new one, then shrinks away.
assert(BulbFlight.size(0.5, marks) == 1, "shrinks at once")
assert(BulbFlight.size(marks.shoot, marks) == 0, "still there when a new one would leave")

for name, loop in BulbLoops.loops do
	for part, text in loop.tracks do
		local rows = Moves.read(text, 7)
		assert(loop.start + #rows <= loop.frames, `{name} {part} is longer than its loop`)
		-- Its end runs on into its start as smoothly as any other moment.
		local function step(from: { number }, to: { number }): number
			local most = 0
			for index, value in Moves.mix(from, to, 1) do
				most = math.max(most, math.abs(value - from[index]))
			end
			return most
		end
		local most = 0.01
		for index = 2, #rows do
			most = math.max(most, step(rows[index - 1], rows[index]))
		end
		assert(step(rows[#rows], rows[1]) <= most, `{name} {part} jumps`)
	end
end
local flicker = Moves.read(BulbLoops.flicker.glow, 1)
assert(#flicker == #Moves.read(BulbLoops.flicker.room, 1), "two lengths")
print("bulb moves: ok")
