-- Plays a scene animated in Blender: hands out his pose, the camera and the rest at any moment.
local EncodingService = game:GetService("EncodingService")

export type Shot = {
	fps: number,
	frames: number,
	first: number,
	-- Stored as changes from frame to frame, pressed small, with finer places.
	squeezed: boolean,
	unit: number,
	marks: { [string]: number },
	cuts: { number },
	places: { string },
	numbers: { { name: string, scale: number } },
	moving: { string },
	still: { [string]: { number } },
	data: string,
}
export type Frame = {
	-- The camera and what else moves, seen from the scene's middle on the floor, with him facing -Z.
	places: { [string]: CFrame },
	numbers: { [string]: number },
	-- His chest, seen from the same place, or nil while he isn't there.
	chest: CFrame?,
	-- How each joint is turned on its parent. His chest's is in `chest`.
	turns: { [string]: CFrame },
}
local TURN, NUMBER = 8, 2

local GuardShot = {}

-- Each block holds, for every frame, this many 16-bit numbers. They come one number at a time through
-- all the frames, as changes; this puts them back in order, frame by frame.
local function unpress(pressed: buffer, frames: number, blocks: { number }): buffer
	local from = EncodingService:DecompressBuffer(pressed, Enum.CompressionAlgorithm.Zstd)
	local data = buffer.create(buffer.len(from))
	local read, start = 0, 0
	for _, wide in blocks do
		for column = 0, wide - 1 do
			local value, at = 0, start + column * 2
			for _ = 1, frames do
				value = (value + buffer.readu16(from, read)) % 65536
				buffer.writeu16(data, at, value)
				read += 2
				at += wide * 2
			end
		end
		start += frames * wide * 2
	end
	return data
end

-- Gives back a function that says what the scene looks like `t` seconds from its start.
function GuardShot.new(shot: Shot): (number) -> Frame
	local data = EncodingService:Base64Decode(buffer.fromstring(shot.data))
	local PLACE = if shot.squeezed then 12 else 6
	-- First what every frame has, then him, from the first frame he is in.
	local scene = (PLACE + TURN) * #shot.places + NUMBER * #shot.numbers
	local body = PLACE + TURN * #shot.moving
	local his = scene * shot.frames
	if shot.squeezed then
		data = unpress(data, shot.frames, { scene / 2, body / 2 })
	end
	assert(buffer.len(data) == his + body * (shot.frames - shot.first), "The scene is damaged")
	local cuts: { [number]: boolean } = {}
	for _, frame in shot.cuts do
		cuts[frame] = true
	end
	local still: { [string]: CFrame } = {}
	for name, q in shot.still do
		still[name] = CFrame.new(0, 0, 0, q[1], q[2], q[3], q[4])
	end

	local function place(at: number): Vector3
		if shot.squeezed then
			return Vector3.new(
				buffer.readi32(data, at),
				buffer.readi32(data, at + 4),
				buffer.readi32(data, at + 8)
			) / shot.unit
		end
		return Vector3.new(
			buffer.readi16(data, at),
			buffer.readi16(data, at + 2),
			buffer.readi16(data, at + 4)
		) / shot.unit
	end
	local function turned(at: number, where: Vector3): CFrame
		local function read(index: number): number
			return buffer.readi16(data, at + 2 * index) / 32767
		end
		return CFrame.new(where.X, where.Y, where.Z, read(0), read(1), read(2), read(3))
	end

	-- Between two frames it blends, but never across a cut.
	return function(t: number): Frame
		local exact = math.clamp(t * shot.fps, 0, shot.frames - 1)
		local first = math.floor(exact)
		local share = exact - first
		local second = if cuts[first] then first else math.min(first + 1, shot.frames - 1)

		local a, b = first * scene, second * scene
		local places: { [string]: CFrame } = {}
		for _, name in shot.places do
			places[name] = turned(a + PLACE, place(a)):Lerp(turned(b + PLACE, place(b)), share)
			a += PLACE + TURN
			b += PLACE + TURN
		end
		local numbers: { [string]: number } = {}
		for _, item in shot.numbers do
			local from, to = buffer.readi16(data, a), buffer.readi16(data, b)
			numbers[item.name] = (from + (to - from) * share) / item.scale
			a += NUMBER
			b += NUMBER
		end

		local turns, chest = table.clone(still), nil :: CFrame?
		if first >= shot.first then
			a, b = his + (first - shot.first) * body, his + (second - shot.first) * body
			for index, name in shot.moving do
				local at = PLACE + (index - 1) * TURN
				turns[name] = turned(a + at, Vector3.zero):Lerp(turned(b + at, Vector3.zero), share)
			end
			chest = CFrame.new(place(a):Lerp(place(b), share)) * turns.Chest
		end
		return { places = places, numbers = numbers, chest = chest, turns = turns }
	end
end

return GuardShot
