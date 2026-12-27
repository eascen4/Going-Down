-- Reads the recorded body movements in moves/body. A pose is every joint's turn at one moment.
local Storage = game:GetService("ReplicatedStorage")
local Moves = require(Storage:WaitForChild("Shared"):WaitForChild("Moves"))
local folder = script.Parent:WaitForChild("moves"):WaitForChild("body")

local Clips = {}

export type Pose = { [string]: CFrame }
export type Clip = {
	name: string,
	fps: number,
	frames: number,
	marks: { [string]: number },
	poses: { Pose },
	-- The wrench's turn in the hand, in degrees; the crank's handle, in degrees; and the turns it makes.
	yaw: { number },
	handle: { number },
	turns: number,
	-- Where the broom is, from the middle of the root part.
	props: { [string]: { CFrame } },
}

local function numbers(text: string?): { number }
	local list = {}
	if text then
		for index, row in Moves.read(text, 1) do
			list[index] = row[1]
		end
	end
	return list
end

local read: { [string]: Clip } = {}
function Clips.get(name: string): Clip
	if read[name] then
		return read[name]
	end
	local data: any = (require :: any)(folder:WaitForChild(name))
	local poses: { Pose } = {}
	for frame = 1, data.frames do
		poses[frame] = {}
	end
	local hips = Moves.read(data.hips, 3)
	for joint, text in data.joints do
		for frame, q in Moves.read(text, 3) do
			local x, y, z = q[1], q[2], q[3]
			local w = math.sqrt(math.max(1 - x * x - y * y - z * z, 0))
			local at = if joint == "Root" then hips[frame] else { 0, 0, 0 }
			poses[frame][joint] = CFrame.new(at[1], at[2], at[3], x, y, z, w)
		end
	end
	local props: { [string]: { CFrame } } = {}
	for prop, text in data.props or {} do
		props[prop] = {}
		for frame, v in Moves.read(text, 7) do
			props[prop][frame] = CFrame.new(v[1], v[2], v[3], v[4], v[5], v[6], v[7])
		end
	end
	local clip: Clip = {
		name = name,
		fps = data.fps,
		frames = data.frames,
		marks = data.marks,
		poses = poses,
		yaw = numbers(data.yaw),
		handle = numbers(data.handle),
		turns = data.turns or 0,
		props = props,
	}
	read[name] = clip
	return clip
end

-- Every joint of `a`, on its way to `b`.
function Clips.mix(a: Pose, b: Pose, share: number): Pose
	if share <= 0 then
		return a
	elseif share >= 1 then
		return b
	end
	local pose: Pose = {}
	for joint, turn in a do
		pose[joint] = turn:Lerp(b[joint], share)
	end
	return pose
end

-- The frames before and after a moment, and how far between them. Frames count from 0; a loop runs on
-- from its last into its first.
local function between(frames: number, frame: number, loop: boolean): (number, number, number)
	if loop then
		local at = frame % frames
		local from = math.floor(at)
		return from + 1, (from + 1) % frames + 1, at - from
	end
	local at = math.clamp(frame, 0, frames - 1)
	local from = math.floor(at)
	return from + 1, math.min(from + 2, frames), at - from
end

function Clips.pose(clip: Clip, frame: number, loop: boolean): Pose
	local from, to, share = between(clip.frames, frame, loop)
	return Clips.mix(clip.poses[from], clip.poses[to], share)
end

function Clips.number(list: { number }, frame: number): number
	local from, to, share = between(#list, frame, false)
	return list[from] + (list[to] - list[from]) * share
end

function Clips.prop(clip: Clip, name: string, frame: number, loop: boolean): CFrame
	local from, to, share = between(clip.frames, frame, loop)
	local track = clip.props[name]
	return track[from]:Lerp(track[to], share)
end

return Clips
