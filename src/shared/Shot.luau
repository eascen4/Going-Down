-- Plays a filmed cutscene that scripts/shots.py has packed: what everything looks like at any moment.
-- Knows nothing about Studio; src/client/Film.luau unpresses the data and makes places out of numbers.
local Shot = {}

export type Channel = { name: string, wide: number, scale: number, step: boolean }
export type Film = {
	fps: number,
	frames: number,
	cuts: { number },
	marks: { [string]: number },
	lists: { [string]: { any } },
	channels: { Channel },
	size: number,
	data: string,
}
export type Row = { [string]: { number } }

-- Only the distance above the film's floor scales with the avatar.
function Shot.lift(y: number, ground: number, offset: number, scale: number): number
	return (y - offset - ground) * (scale - 1)
end

-- Gives back a function that says what each channel holds, `t` seconds from the start.
function Shot.read(film: Film, raw: buffer): (number) -> Row
	assert(buffer.len(raw) == film.size, "The film is damaged")
	local frames, at = film.frames, 0
	-- Every column of numbers comes as the changes from frame to frame, in three rows of bytes.
	local columns: { { { number } } } = {}
	for index, channel in film.channels do
		columns[index] = {}
		for column = 1, channel.wide do
			local values, last = table.create(frames, 0), 0
			for frame = 0, frames - 1 do
				local step = buffer.readu8(raw, at + frame)
					+ buffer.readu8(raw, at + frames + frame) * 256
					+ buffer.readu8(raw, at + 2 * frames + frame) * 65536
				last += if step % 2 == 0 then step / 2 else -(step + 1) / 2
				values[frame + 1] = last / channel.scale
			end
			columns[index][column] = values
			at += 3 * frames
		end
	end
	local cuts: { [number]: boolean } = {}
	for _, frame in film.cuts do
		cuts[frame] = true
	end

	return function(t: number): Row
		local exact = math.clamp(t * film.fps, 0, frames - 1)
		-- A time from a clock can fall a hair before the frame it means.
		local first = math.floor(exact + 1e-6)
		-- Between two frames it blends, but never across a cut.
		local second = if cuts[first] then first else math.min(first + 1, frames - 1)
		local share = math.max(0, exact - first)
		local row: Row = {}
		for index, channel in film.channels do
			local numbers = table.create(channel.wide, 0)
			for column, values in columns[index] do
				local from = values[first + 1]
				numbers[column] = if channel.step
					then from
					else from + (values[second + 1] - from) * share
			end
			row[channel.name] = numbers
		end
		return row
	end
end

-- The films are 16 to 9. A narrower screen would cut off their sides, so there the view widens, up to
-- as far as looks natural. Degrees from top to bottom.
local NARROW, WIDEST = 1.6, 100
function Shot.wide(view: number, width: number, height: number): number
	local shape = width / math.max(height, 1)
	if shape >= NARROW or view >= WIDEST then
		return view
	end
	local half = math.tan(math.rad(view / 2)) * NARROW / math.max(shape, 0.1)
	return math.min(WIDEST, math.deg(2 * math.atan(half)))
end

-- The view of a whole elevator entrance, straight from the front. On a narrow screen it moves back
-- instead, so that the lines stay as straight. Gives back the view in degrees and how far to move.
local DISTANCE, SPAN, ACROSS = 13.5, 14, 22
function Shot.entrance(width: number, height: number): (number, number)
	local span = math.max(SPAN, ACROSS * height / math.max(1, width))
	local distance = math.max(DISTANCE, span / 2)
	return math.deg(2 * math.atan(span / (2 * distance))), distance - DISTANCE
end

-- What has to happen once at some moment, such as a sound. Call the result with every new time: it does
-- what has come due, in order, and leaves out what is long past, for whoever comes in late.
export type Beat = { at: number, act: () -> (), permanent: boolean? }
local LATE = 0.5
function Shot.beats(list: { Beat }): (number) -> ()
	local sorted = table.clone(list)
	table.sort(sorted, function(a: Beat, b: Beat)
		return a.at < b.at
	end)
	local next = 1
	return function(t: number)
		while next <= #sorted and sorted[next].at <= t do
			local beat = sorted[next]
			next += 1
			if beat.permanent or t - beat.at <= LATE then
				beat.act()
			end
		end
	end
end

return Shot
