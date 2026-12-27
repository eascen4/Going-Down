-- How a coin moves: out of the machine onto its edge, a wobble until it lies flat, and the hop to the
-- player. Plain functions of time; the coin's own place is the middle of its underside.
local FLIGHT = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Balance")
).coinFlightSeconds
local CoinMotion = {}

-- Landed, it hops once on its edge, then spins down like a real disc for this long.
local HOP, RING = 0.17, 1.08
local EDGE, TILT = math.rad(82), math.rad(62)
CoinMotion.settled = FLIGHT + HOP + RING

local function lean(u: number): number
	if u < HOP then
		return EDGE + (TILT - EDGE) * u / HOP
	end
	return TILT * math.clamp(1 - (u - HOP) / RING, 0, 1) ^ 0.72
end

-- How far its low point has run round, faster and faster, and how far the coin itself has turned.
local STEPS = 64
local rounds: { number }, turns: { number } = { 0 }, { 0 }
for step = 1, STEPS do
	local each = (HOP + RING) / STEPS
	local u = (step - 0.5) * each
	local left = math.clamp(1 - (u - HOP) / RING, 0, 1)
	local rate = 2 * math.pi * (1.5 + 3.4 * (1 - left) ^ 1.6)
	table.insert(rounds, rounds[step] + rate * each)
	table.insert(turns, turns[step] - rate * math.cos(lean(u)) * each)
end
local function read(list: { number }, u: number): number
	local at = math.clamp(u / (HOP + RING), 0, 1) * STEPS
	local from = math.min(math.floor(at), STEPS - 1)
	return list[from + 1] + (list[from + 2] - list[from + 1]) * (at - from)
end

local function arc(t: number, from: Vector3, to: Vector3): Vector3
	local k = math.clamp(t / FLIGHT, 0, 1)
	local height = 3.2 + (to - from).Magnitude * 0.12
	return from:Lerp(to, k) + Vector3.new(0, 4 * height * k * (1 - k), 0)
end

function CoinMotion.spill(
	t: number,
	from: Vector3,
	to: Vector3,
	radius: number,
	height: number
): CFrame
	local away = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	away = if away.Magnitude > 0.01 then away.Unit else Vector3.zAxis
	local yaw = math.atan2(away.X, away.Z)
	local middle: Vector3, turn: CFrame
	if t < FLIGHT then
		local k = t / FLIGHT
		local tilt = EDGE - (1 - k) * 4 * math.pi
		turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
		middle = arc(t, from, to - away * 0.75)
			+ Vector3.new(0, (radius * math.abs(math.sin(tilt)) + height / 2) * k, 0)
	else
		local u = t - FLIGHT
		local tilt = lean(u)
		local hop = if u < HOP then 0.42 * 4 * (u / HOP) * (1 - u / HOP) else 0
		local along = -0.75 * (1 - math.clamp(u / (HOP + 0.55), 0, 1)) ^ 2
		turn = CFrame.Angles(0, yaw + read(rounds, u), 0)
			* CFrame.Angles(tilt, 0, 0)
			* CFrame.Angles(0, read(turns, u), 0)
		middle = to
			+ away * along
			+ Vector3.new(0, radius * math.sin(tilt) + height / 2 * math.cos(tilt) + hop, 0)
	end
	return turn + (middle - turn.UpVector * height / 2)
end

-- For stacks and heaps, which can't stand on an edge: the same flight and one small bounce.
local BOUNCE = 0.2
function CoinMotion.toss(t: number, from: Vector3, rest: CFrame): CFrame
	if t < FLIGHT then
		return CFrame.new(arc(t, from, rest.Position))
			* rest.Rotation
			* CFrame.Angles((1 - t / FLIGHT) * 14, 0, 0)
	end
	local k = math.min((t - FLIGHT) / BOUNCE, 1)
	return rest + Vector3.new(0, 3 * k * (1 - k), 0)
end

-- It hops and shows its face to the camera, hangs a moment, then whips to the chest and shrinks.
-- Gives where it is and its size, or nothing once it has arrived.
local FACE = CFrame.Angles(math.rad(62), 0, 0)
function CoinMotion.collect(
	t: number,
	start: CFrame,
	root: Vector3,
	side: Vector3,
	golden: boolean,
	camera: Vector3
): (CFrame?, number)
	local up, hang, whip = 0.13, 0.03, 0.2
	if golden then
		up, hang, whip = 0.24, 0.09, 0.25
	end
	if t >= up + hang + whip then
		return nil, 0
	end
	local k = 1 - (1 - math.clamp(t / up, 0, 1)) ^ 3
	local sag = math.clamp((t - up) / hang, 0, 1)
	local at = start.Position + Vector3.new(0, (if golden then 2.9 else 1.55) * k - 0.1 * sag, 0)
	local eye = camera - start.Position
	local show = CFrame.Angles(0, math.atan2(eye.X, eye.Z), 0) * FACE
	local turn = CFrame.Angles(0, 2 * math.pi * (if golden then 2 else 1) * (k - 1), 0)
		* start.Rotation:Lerp(show, k)
	local size = 1 + (if golden then 0.32 else 0.18) * k
	if t > up + hang then
		local w = (t - up - hang) / whip
		at = at:Lerp(root + Vector3.new(0, 0.35, 0), w ^ 2.4)
			+ (side + Vector3.new(0, 0.7, 0)) * math.sin(math.pi * w ^ 1.3) * 0.8
		turn *= CFrame.Angles(w * w * 2.5 * math.pi, 0, 0)
		local shrink = math.clamp((w - 0.35) / 0.65, 0, 1)
		size *= 1 - 0.78 * shrink * shrink * (3 - 2 * shrink)
	end
	return turn + at, size
end

return CoinMotion
