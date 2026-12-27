-- Plays recorded movement. A recording is rows of numbers, one row for each frame, saved as text in
-- ten-thousandths. A row of 7 or more starts with a place and a turn: x y z qx qy qz qw.
-- Knows nothing about Studio.
local Moves = {}

export type Track = { { number } }

function Moves.read(text: string, width: number): Track
	local track: Track, row: { number } = {}, {}
	for number in string.gmatch(text, "%S+") do
		table.insert(row, assert(tonumber(number), "not a number") / 10000)
		if #row == width then
			table.insert(track, row)
			row = {}
		end
	end
	assert(#row == 0 and #track > 0, "a recording has an unfinished frame")
	return track
end

function Moves.mix(a: { number }, b: { number }, share: number): { number }
	-- A turn and its negative are the same turn: take the one that is closer.
	local sign = 1
	if #a >= 7 and a[4] * b[4] + a[5] * b[5] + a[6] * b[6] + a[7] * b[7] < 0 then
		sign = -1
	end
	local row = table.create(#a, 0)
	for index, value in a do
		local other = b[index] * (if index >= 4 and index <= 7 then sign else 1)
		row[index] = value + (other - value) * share
	end
	return row
end

-- The row at a frame, counted from 0. In between two frames it blends them; it stays at the ends.
function Moves.at(track: Track, frame: number): { number }
	local from = math.clamp(math.floor(frame), 0, #track - 1)
	local to = math.min(from + 1, #track - 1)
	return Moves.mix(track[from + 1], track[to + 1], math.clamp(frame - from, 0, 1))
end

-- The same for a loop, whose last frame runs on into its first.
function Moves.around(track: Track, frame: number): { number }
	local at = frame % #track
	local from = math.floor(at)
	return Moves.mix(track[from + 1], track[(from + 1) % #track + 1], at - from)
end

return Moves
