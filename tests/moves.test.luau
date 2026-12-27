-- Playing recorded movement: rows of numbers saved as text, read back and blended between frames.
local Moves = require("../src/shared/Moves")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

-- Two frames of a place and a turn, saved as ten-thousandths.
local track = Moves.read("0 10000 0 0 0 0 10000 20000 30000 0 0 0 0 -10000", 7)
assert(#track == 2 and #track[1] == 7, "wrong number of frames")
assert(near(track[2][2], 3), "wrong scale")

local first, last = Moves.at(track, 0), Moves.at(track, 1)
assert(near(first[1], 0) and near(first[2], 1), "does not start at the first frame")
assert(near(last[1], 2) and near(last[2], 3), "does not end at the last frame")
assert(near(Moves.at(track, 9)[1], 2), "runs past the end")
assert(near(Moves.at(track, -1)[1], 0), "runs before the start")

local middle = Moves.at(track, 0.5)
assert(near(middle[1], 1) and near(middle[2], 2), "not halfway")
-- The same turn can be saved with either sign. Between the two it must not spin through nothing.
assert(near(math.abs(middle[7]), 1), "took the long way round")

-- A single value for each frame, such as a light.
local light = Moves.read("10000 5000 0", 1)
assert(#light == 3 and near(Moves.at(light, 1.5)[1], 0.25), "wrong light")

-- Two recordings of the same length, mixed by strength.
local mixed = Moves.mix(Moves.at(light, 0), Moves.at(light, 2), 0.25)
assert(near(mixed[1], 0.75), "wrong mix")

assert(not pcall(Moves.read, "1 2 3", 7), "accepted a broken recording")

-- Loops come back to their first frame without a jump.
assert(near(Moves.around(light, 3)[1], 1), "a loop does not start again")
assert(near(Moves.around(light, 2.5)[1], 0.5), "a loop jumps at its end")
print("moves: ok")
