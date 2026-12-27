-- How floor two's generator moves while it is cranked: the handles, the drum, the shaking, the sprung
-- cup the bulbs jump out of, and the three gauges. Only what you see. Knows nothing about Studio.
local BodyMoves = require("./BodyMoves")

local GeneratorMotion = {}
GeneratorMotion.__index = GeneratorMotion

export type Pose = {
	-- Radians the handles and the drum have turned.
	turn: number,
	drum: number,
	-- The whole machine: studs moved and degrees tipped.
	x: number,
	y: number,
	z: number,
	tipX: number,
	tipY: number,
	tipZ: number,
	-- Studs the cup is above its rest.
	cup: number,
	-- From 0, dead, to 1, full: how close the next bulb is, speed, and strain.
	needles: { number },
}

type State = {
	clock: number,
	turned: number,
	drum: number,
	spun: number,
	power: number,
	since: number,
}
export type Motion = typeof(setmetatable({} :: State, GeneratorMotion))

function GeneratorMotion.new(): Motion
	local state: State = { clock = 0, turned = 0, drum = 0, spun = 0, power = 0, since = 99 }
	return setmetatable(state, GeneratorMotion)
end

-- A bulb has just jumped out.
function GeneratorMotion.found(self: Motion)
	self.since = 0
end

function GeneratorMotion.resting(self: Motion): boolean
	return self.power < 0.004 and self.spun < 0.004 and self.since > 1.2
end

-- The arm is slowest just after the top.
local LATE = math.rad(35)

local function noise(t: number, seed: number): number
	return (
		math.sin(t * 71 + seed * 3.1)
		+ math.sin(t * 47.3 + seed * 5.7)
		+ 0.7 * math.sin(t * 113 + seed)
	) / 2.7
end
local function smooth(from: number, to: number, x: number): number
	local k = math.clamp((x - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

-- `speed` runs from 0 to 1 as the cranking gets going, `done` is the share of the way to the next
-- bulb, and `wait` how many seconds that takes.
function GeneratorMotion.step(
	self: Motion,
	dt: number,
	speed: number,
	done: number,
	wait: number
): Pose
	self.clock += dt
	self.since += dt
	self.power += (speed - self.power) * math.min(1, dt * 5)
	-- The heavy drum takes about five seconds to reach full speed.
	self.spun += (speed - self.spun) * (1 - math.exp(-dt * 0.8))
	local fast = math.sqrt(4 / wait)
	self.turned += speed * dt * 6.2 * fast
	self.drum += self.spun * dt * math.rad(600) * fast ^ 0.6

	local t, since, power, spun = self.clock, self.since, self.power, self.spun
	-- The last push before it lets go.
	local hard = math.max(0, 1 - (1 - done) * wait / 0.7) ^ 2 * power
	local kicked = if since < 2 then math.exp(-since * 9) else 0

	local shake = 0.0025 * spun + 0.013 * hard
	local tilt = 0.05 * spun + 0.32 * hard
	local y, rock = 0, 0
	local big = if wait < 2 then 0.75 else 1
	if since < 0.2 then
		local k = since / 0.2
		y, rock = 4 * 0.085 * big * k * (1 - k), 4 * 0.9 * big * k * (1 - k)
	elseif since < 0.32 then
		local k = (since - 0.2) / 0.12
		y, rock = 4 * 0.024 * big * k * (1 - k), -4 * 0.35 * big * k * (1 - k)
	end
	local rattle = if since >= 0.2 and since < 0.7 then 0.25 * (1 - (since - 0.2) / 0.5) else 0

	-- Cranking draws the cup down on its spring. Then it lets go.
	local cup = -0.16 * smooth(0.12, 0.95, done) * power * math.min(1, since / 0.45)
		+ noise(t, 8) * 0.012 * hard
	if since < 1.2 then
		cup += 0.2 * math.exp(-since * 7.5) * math.cos(since * 26) * math.min(1, since * 20 + 0.35)
	end

	local close = 0.96 * done ^ 1.15 * power + noise(t, 9) * (0.012 * power + 0.05 * hard)
	if since < 0.5 then
		close = math.max(close, 0.96 * math.exp(-since * 14))
			- 0.03 * math.sin(since * 30) * math.exp(-since * 6)
	end
	local pace = (0.66 + 0.24 * math.clamp((4 - wait) / 2.4, 0, 1))
			* spun ^ 0.8
			* (1 + 0.035 * math.sin(self.turned * 2))
		+ noise(t, 10) * 0.012 * spun
	local strain = power * (0.34 + 0.13 * math.sin(self.turned - 0.4))
		+ 0.5 * hard
		+ noise(t, 11) * (0.02 * power + 0.05 * hard)
	if since < 1 then
		strain += 0.25 * math.exp(-since * 5) * math.cos(since * 24)
	end

	-- Whoever cranks hauls the arm over the top and throws their weight on it going down: it runs up to
	-- 15 degrees ahead or behind, or 5 at the fastest level. A turn takes as long as an even one.
	local uneven = power * math.rad(15 - 10 * BodyMoves.crankPace(wait))
	local swing = uneven * (math.sin(self.turned - LATE) + math.sin(LATE))

	local needles = { close, pace, strain }
	for index, needle in needles do
		needles[index] = math.clamp(needle, 0, 1.02)
	end
	return {
		-- It also catches just before a bulb.
		turn = self.turned + swing - 0.35 * (hard + kicked * power),
		drum = self.drum,
		x = noise(t, 1) * shake,
		y = y,
		z = noise(t, 2) * shake * 0.8,
		tipX = noise(t, 3) * tilt - 0.5 * rock + noise(t, 6) * rattle,
		tipY = noise(t, 4) * 0.5 * tilt,
		tipZ = noise(t, 5) * tilt + rock + noise(t, 7) * rattle,
		cup = cup,
		needles = needles,
	}
end

return GeneratorMotion
