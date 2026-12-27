-- The elevator's doors as recorded, and played backwards when the car comes back to floor three.
local doors = require("../src/client/moves/ElevatorDoors")
local Moves = require("../src/shared/Moves")

for _, side in { "left", "right" } do
	local track = Moves.read((doors :: any)[side], 1)
	assert(math.abs(track[1][1]) < 0.001, `the {side} leaf doesn't start open`)
	assert(math.abs(track[#track][1] - 1) < 0.001, `the {side} leaf doesn't end shut`)
	local seconds = (#track - 1) / doors.fps
	assert(seconds > 2 and seconds < 3.5, `the {side} leaf takes {seconds} seconds`)
	for index, row in track do
		assert(row[1] > -0.02 and row[1] < 1.02, `the {side} leaf goes too far at frame {index}`)
	end
end

local needle = Moves.read(doors.needle, 1)
local highest = 0
for _, row in needle do
	highest = math.max(highest, row[1])
end
assert(math.abs(needle[1][1]) < 0.5, "the needle starts somewhere else")
assert(highest > 25 and highest < 32, "the needle doesn't swing past its mark")
-- Whoever comes back later finds it where the scene left it.
assert(math.abs(needle[#needle][1] - 22.8) < 0.1, "the needle doesn't end on floor four")
