-- The Night Guard's fight: where he and his light are, what the pillars hide, when each step begins
-- and where the punch clock comes up. Knows nothing about Studio. The server runs a fight; the
-- player's device works out what to draw from the same functions, given the phase and the time in it.
-- selene: allow(unused_variable) -- only its type is used
local Balance = require("./Balance")

export type Spot = { x: number, z: number }
-- `broken` is when in the phase it broke.
export type Pillar = { x: number, z: number, broken: number? }
export type Kind = "enter" | "calm" | "sweep" | "turn" | "circle" | "won" | "back" | "lost"
export type Phase = {
	kind: Kind,
	seconds: number,
	-- Where he is around the ring, and where he glides to during a calm or a turn.
	from: number,
	to: number,
	-- Where the punch clock stands out in the open.
	spot: Spot,
	pillars: { Pillar },
	breaks: boolean,
	-- For each sweep or lap: the pillar the punch clock hides behind, and which way he goes.
	machines: { number },
	ways: { number },
	warn: number,
	each: number,
	gap: number,
	-- When the repair reached this step's mark. The punch clock sinks and the step ends.
	done: number?,
}
export type Beam = { on: boolean, aim: number, half: number, warning: number? }
export type Machine = { x: number, z: number, up: number, pillar: number? }
export type News = { changed: boolean, caught: boolean, broke: number? }
type Rules = typeof(Balance.nightGuard)

local NightGuard = {}

local function share(value: number): number
	return math.clamp(value, 0, 1)
end
local function smooth(value: number): number
	local k = share(value)
	return k * k * (3 - 2 * k)
end

-- Where the scene in which he takes the punch clock is, and how far into that part.
export type Part = "dark" | "reach" | "rip" | "loom" | "blind"
local PARTS: { Part } = { "dark", "reach", "rip", "loom", "blind" }
function NightGuard.turnAt(rules: Rules, t: number): (Part, number)
	local seconds = rules.turn :: { [string]: number }
	for _, part in PARTS do
		if t < seconds[part] then
			return part, share(t / seconds[part])
		end
		t -= seconds[part]
	end
	return "blind", 1
end
-- Which sweep or lap this is, from 1, when it starts and when it ends.
local function round(phase: Phase, t: number): (number, number, number)
	local index = math.clamp(math.floor((t - phase.warn) / (phase.each + phase.gap)), 0, 99)
	if
		index < #phase.ways - 1
		and t >= phase.warn + index * (phase.each + phase.gap) + phase.each
	then
		index += 1
	end
	index = math.min(index, #phase.ways - 1)
	local starts = phase.warn + index * (phase.each + phase.gap)
	return index + 1, starts, starts + phase.each
end

-- The music for this moment: its name in Sounds, or nil for silence.
function NightGuard.trackAt(rules: Rules, phase: Phase, t: number): string?
	if phase.kind == "calm" or (phase.kind == "enter" and t >= rules.enter.waltz) then
		return "calm"
	elseif phase.kind == "sweep" then
		return if phase.breaks then "breaking" else "sweep"
	elseif phase.kind == "circle" then
		return `lap-{(round(phase, t))}`
	end
	return nil
end

local function angleAt(rules: Rules, phase: Phase, t: number): number
	if phase.kind == "calm" then
		return phase.from + (phase.to - phase.from) * smooth(t / (phase.seconds * 0.75))
	elseif phase.kind == "turn" then
		return if NightGuard.turnAt(rules, t) == "blind" then phase.to else phase.from
	elseif phase.kind == "circle" then
		local angle = phase.from
		local index, starts = round(phase, t)
		for lap = 1, index do
			local lit = if lap == index then math.clamp(t - starts, 0, phase.each) else phase.each
			angle += phase.ways[lap] * rules.circle.speeds[lap] * lit
		end
		return angle
	end
	return phase.from
end

-- The night running backwards after his ending: how many minutes before six the giant clock shows, and
-- how far its light has grown, from 0 to 1.
function NightGuard.minutesBack(back: typeof(Balance.nightGuard.back), t: number): (number, number)
	local minutes = 0
	for _, jerk in back.jerks do
		-- Too far, and back a little, like a heavy hand.
		local k = share((t - jerk) / 0.16)
		minutes += if t < jerk then 0 else k + 0.35 * math.sin(k * math.pi)
	end
	local k = share((t - back.run) / (back.white - back.run))
	return minutes + (back.minutes - #back.jerks) * k ^ 2.2, k ^ 3
end

-- Whether the player may skip this. The first time, everybody sees the night turn back.
function NightGuard.canSkip(kind: Kind, wins: number): boolean
	return kind == "enter" or kind == "won" or (kind == "back" and wins > 0)
end

function NightGuard.guardAt(rules: Rules, phase: Phase, t: number): Spot
	local angle = angleAt(rules, phase, t)
	if phase.kind == "turn" then
		local part = NightGuard.turnAt(rules, t)
		if part ~= "dark" and part ~= "blind" then
			-- Right behind the punch clock, with the giant clock at his back.
			return { x = phase.spot.x, z = phase.spot.z - 4.5 }
		end
	end
	return { x = math.cos(angle) * rules.ring, z = math.sin(angle) * rules.ring }
end

-- `warning` runs from 0 to 1 while the light is about to come on.
function NightGuard.beamAt(rules: Rules, phase: Phase, t: number): Beam
	local aim = angleAt(rules, phase, t) + math.pi
	local lap = phase.kind == "circle"
	local half = math.rad(if lap then rules.circle.beamHalf else rules.beamHalf)
	if not lap and phase.kind ~= "sweep" then
		return { on = false, aim = aim, half = half }
	end
	local index, starts, ends = round(phase, t)
	if not lap then
		local across = share((t - starts) / phase.each) * 2 - 1
		aim += phase.ways[index] * across * math.rad(rules.sweepHalf)
	end
	-- A sweep already under way can finish. No new one starts after the repair.
	if phase.done and starts > phase.done then
		return { on = false, aim = aim, half = half }
	end
	if t >= starts and t < ends and t < phase.seconds then
		return { on = true, aim = aim, half = half }
	end
	local lead = if index == 1 then phase.warn else phase.gap
	local warning = if t < starts and not phase.done then share(1 - (starts - t) / lead) else nil
	return { on = false, aim = aim, half = half, warning = warning }
end

-- Moves one ring, rests, then the next.
local function ticking(rules: Rules, value: number): number
	local rings = share(value) * rules.pillarRings
	local whole = math.floor(rings)
	return (whole + smooth((rings - whole) / 0.45)) / rules.pillarRings
end

-- From 0, in the floor, to 1.
function NightGuard.pillarUp(rules: Rules, phase: Phase, pillar: Pillar, t: number): number
	local up = math.min(
		ticking(rules, (t - rules.markSeconds) / (rules.riseSeconds - rules.markSeconds)),
		ticking(rules, (phase.seconds - t) / rules.sinkSeconds)
	)
	return if pillar.broken then up * (1 - smooth((t - pillar.broken) / 0.35)) else up
end

-- A place in a pillar's shadow, this much deeper than where the punch clock stands.
function NightGuard.behind(rules: Rules, guard: Spot, pillar: Spot, deeper: number): Spot
	local dx, dz = pillar.x - guard.x, pillar.z - guard.z
	local away = math.sqrt(dx * dx + dz * dz)
	local out = (rules.pillarRadius + rules.shadowGap + deeper) / away
	return { x = pillar.x + dx * out, z = pillar.z + dz * out }
end

-- Nil while it is in the floor, or in his hands.
function NightGuard.machineAt(rules: Rules, phase: Phase, t: number): Machine?
	local move = rules.moveSeconds
	local x, z, up, pillar = phase.spot.x, phase.spot.z, 0, nil :: number?
	if phase.kind == "calm" then
		up = share(t / move) * share((phase.seconds - t) / move)
	elseif phase.kind == "turn" then
		up = if t < rules.turn.dark + rules.turn.reach then share(t / move) else 0
	elseif phase.kind == "sweep" or phase.kind == "circle" then
		local index, starts, ends = round(phase, t)
		local rises = if index == 1 then rules.riseSeconds * 0.5 else starts - phase.gap + move
		if index > 1 and phase.machines[index] == phase.machines[index - 1] then
			-- The same pillar again, so it stays up.
			rises = -math.huge
		elseif t < rises and index > 1 then
			-- The last one is still sinking.
			index, ends = index - 1, starts - phase.gap
			rises = -math.huge
		end
		up = share((t - rises) / move) * share((ends + move - t) / move)
		pillar = phase.machines[index]
		local at = NightGuard.behind(
			rules,
			NightGuard.guardAt(rules, phase, t),
			phase.pillars[pillar :: number] or { x = 0, z = 0 },
			0
		)
		x, z = at.x, at.z
	end
	if phase.done then
		up *= share((phase.done + move - t) / move)
	end
	return if up > 0 then { x = x, z = z, up = up, pillar = pillar } else nil
end

function NightGuard.inBeam(
	_rules: Rules,
	guard: Spot,
	beam: Beam,
	spot: Spot,
	extra: number?
): boolean
	local turn = math.atan2(spot.z - guard.z, spot.x - guard.x) - beam.aim
	turn = (turn + math.pi) % (2 * math.pi) - math.pi
	return math.abs(turn) <= beam.half + (extra or 0)
end

-- The standing pillar between him and this place, if there is one.
function NightGuard.hiding(
	rules: Rules,
	pillars: { Pillar },
	guard: Spot,
	spot: Spot,
	t: number
): number?
	local dx, dz = spot.x - guard.x, spot.z - guard.z
	local length = math.sqrt(dx * dx + dz * dz)
	for index, pillar in pillars do
		if pillar.broken and t >= pillar.broken then
			continue
		end
		local px, pz = pillar.x - guard.x, pillar.z - guard.z
		local along = (px * dx + pz * dz) / length
		local aside = math.abs(px * dz - pz * dx) / length
		if along > 0 and along < length and aside < rules.pillarRadius then
			return index
		end
	end
	return nil
end

function NightGuard.new(rules: Rules, random: typeof(math.random))
	local function between(low: number, high: number): number
		return low + random() * (high - low)
	end
	local function way(): number
		return if random() < 0.5 then -1 else 1
	end
	local last: Spot = { x = 0, z = 0 }

	local function openSpot(): Spot
		local best, bestGap = { x = 0, z = 0 }, -1
		for _ = 1, 6 do
			local angle, out = between(0, 2 * math.pi), rules.openRadius * math.sqrt(random())
			local spot = { x = math.cos(angle) * out, z = math.sin(angle) * out }
			local gap = math.sqrt((spot.x - last.x) ^ 2 + (spot.z - last.z) ^ 2)
			if gap > 14 and gap < 34 then
				return spot
			elseif gap > bestGap then
				best, bestGap = spot, gap
			end
		end
		return best
	end

	local function phaseOf(kind: Kind, seconds: number, from: number): Phase
		return {
			kind = kind,
			seconds = seconds,
			from = from,
			to = from,
			spot = { x = 0, z = 0 },
			pillars = {},
			breaks = false,
			machines = {},
			ways = {},
			warn = 0,
			each = 1,
			gap = 0,
		}
	end
	local NORTH = -math.pi / 2

	local fight = {
		phase = phaseOf("enter", rules.enter.seconds, NORTH),
		elapsed = 0,
		-- 1: one sweep. 2: pillars break. 3: he circles.
		stage = 1,
		hearts = rules.hearts,
		progress = 0,
		working = false,
	}
	local mercy, seen, taken = 0, 0, false
	-- He is beaten, and the win hasn't been handed out yet.
	local winning = false
	-- The pillar that is hiding the player from this sweep.
	local shield: number? = nil

	local function standPillars(phase: Phase, count: number, near: number, far: number)
		local turn = between(0, 2 * math.pi)
		for index = 1, count do
			local angle = turn + index * 2 * math.pi / count + between(-0.2, 0.2)
			local out = between(near, far)
			phase.pillars[index] = { x = math.cos(angle) * out, z = math.sin(angle) * out }
		end
	end
	-- A different standing pillar for each sweep from this one on.
	local function place(phase: Phase, first: number)
		local free = {}
		for index, pillar in phase.pillars do
			if not pillar.broken and index ~= phase.machines[first - 1] then
				table.insert(free, index)
			end
		end
		for index = first, #phase.ways do
			phase.machines[index] = table.remove(free, math.floor(random() * #free) + 1) :: number
		end
	end

	local function sweep(from: number): Phase
		local kind = if fight.stage == 1 then rules.sweep else rules.breaking
		local rounds = kind.sweeps * kind.seconds + (kind.sweeps - 1) * kind.gap
		local phase = phaseOf("sweep", kind.warn + rounds + rules.sinkSeconds + 0.3, from)
		phase.warn, phase.each, phase.gap, phase.breaks =
			kind.warn, kind.seconds, kind.gap, kind.breaks
		local first = way()
		for index = 1, kind.sweeps do
			phase.ways[index] = if index % 2 == 1 then first else -first
		end
		standPillars(phase, kind.pillars, 15, 25)
		place(phase, 1)
		return phase
	end
	local function circle(from: number): Phase
		local kind = rules.circle
		local rounds = kind.bouts * kind.seconds + (kind.bouts - 1) * kind.gap
		local phase = phaseOf("circle", kind.warn + rounds + rules.sinkSeconds + 0.3, from)
		phase.warn, phase.each, phase.gap = kind.warn, kind.seconds, kind.gap
		for index = 1, kind.bouts do
			phase.ways[index] = way()
		end
		-- One pillar for the whole step, so there is never a wrong one to run to.
		standPillars(phase, kind.pillars, 8, 16)
		for index = 1, kind.bouts do
			phase.machines[index] = 1
		end
		return phase
	end

	local function begin(phase: Phase)
		fight.phase, fight.elapsed = phase, 0
		seen, shield = 0, nil
	end
	local function following(): Phase
		local phase = fight.phase
		local from = angleAt(rules, phase, phase.seconds)
		if phase.done then
			fight.stage += 1
		end
		if fight.stage == 3 and not taken then
			taken = true
			local turn = rules.turn
			local seconds = turn.dark + turn.reach + turn.rip + turn.loom + turn.blind
			local taking = phaseOf("turn", seconds, from)
			taking.to = from + way() * between(1.4, 2.4)
			taking.spot = openSpot()
			return taking
		elseif phase.kind == "calm" then
			return if fight.stage == 3 then circle(from) else sweep(from)
		elseif phase.kind == "turn" then
			return circle(from)
		end
		local calm = phaseOf("calm", rules.calmSeconds, from)
		calm.to = from + way() * between(0.9, 2.2)
		calm.spot = openSpot()
		return calm
	end

	function fight:restart()
		fight.stage, fight.hearts, fight.progress = 1, rules.hearts, 0
		fight.working = false
		mercy, taken, winning = 0, false, false
		begin(phaseOf("enter", rules.enter.seconds, NORTH))
	end
	-- The repair is done, and his ending begins.
	function fight:win()
		winning = true
		fight.progress, fight.working = rules.marks[#rules.marks], false
		begin(phaseOf("won", math.huge, angleAt(rules, fight.phase, fight.elapsed)))
	end
	-- After his ending, or instead of the rest of it: the night runs backwards.
	function fight:turnBack()
		begin(phaseOf("back", rules.back.seconds, NORTH))
	end
	-- True once for each win: when the clock strikes in his ending, or when the ending is skipped.
	function fight:takeWin(): boolean
		local ending = fight.phase.kind == "won"
		if not winning or (ending and fight.elapsed < Balance.restart.strike) then
			return false
		end
		winning = false
		return true
	end
	-- Leaves out the rest of his entrance or his ending. Says whether there was any.
	function fight:skip(): boolean
		if fight.phase.kind == "won" then
			-- A deliberate skip still earns the strike, unlike a character reset.
			local pending = winning
			fight:restart()
			winning = pending
			return true
		end
		if fight.phase.kind ~= "enter" then
			return false
		end
		begin(following())
		return true
	end

	-- `at` is the player, or nil while they can't be seen or work.
	function fight:advance(seconds: number, at: Spot?): News
		local news: News = { changed = false, caught = false }
		local phase = fight.phase
		fight.working = false
		fight.elapsed += seconds
		mercy = math.max(mercy - seconds, 0)
		if phase.kind == "won" or phase.kind == "back" or phase.kind == "lost" then
			return news
		end
		if fight.elapsed >= phase.seconds then
			begin(following())
			phase = fight.phase
			news.changed = true
		end
		if not at then
			seen = 0
			return news
		end
		last = at
		local t = fight.elapsed
		local guard = NightGuard.guardAt(rules, phase, t)

		-- The light.
		local beam = NightGuard.beamAt(rules, phase, t)
		local inside = NightGuard.inBeam(rules, guard, beam, at)
		local behind = NightGuard.hiding(rules, phase.pillars, guard, at, t)
		if beam.on then
			local away = math.sqrt((at.x - guard.x) ^ 2 + (at.z - guard.z) ^ 2)
			local sideX = -(at.z - guard.z) / away * rules.bodyHalf
			local sideZ = (at.x - guard.x) / away * rules.bodyHalf
			local lit = true
			for _, side in { -1, 1 } do
				local edge = { x = at.x + sideX * side, z = at.z + sideZ * side }
				lit = lit
					and NightGuard.inBeam(rules, guard, beam, edge)
					and not NightGuard.hiding(rules, phase.pillars, guard, edge, t)
			end
			-- One position sample cannot tell us where the player was during a stall.
			seen = if lit then seen + math.min(seconds, rules.seenSample) else 0
			if inside and behind then
				shield = behind
			end
		else
			seen = 0
		end
		if seen >= rules.seenSeconds and mercy <= 0 then
			seen, mercy = 0, rules.mercySeconds
			fight.hearts -= 1
			news.caught = true
			if fight.hearts <= 0 then
				begin(phaseOf("lost", math.huge, angleAt(rules, phase, t)))
				news.changed = true
				return news
			end
		end
		-- A pillar gives way once the light has moved on from the player behind it.
		local past = not NightGuard.inBeam(rules, guard, beam, at, math.rad(4))
		if phase.breaks and shield and (past or not beam.on) then
			phase.pillars[shield].broken = t
			news.broke, news.changed = shield, true
			shield = nil
			local index, _, ends = round(phase, t)
			if beam.on or t >= ends then
				index += 1
			end
			if index <= #phase.ways then
				place(phase, index)
			end
		end

		-- The repair.
		local machine = NightGuard.machineAt(rules, phase, t)
		if not machine or machine.up < 1 or phase.done or phase.kind == "turn" then
			return news
		end
		if math.sqrt((at.x - machine.x) ^ 2 + (at.z - machine.z) ^ 2) > rules.workDistance then
			return news
		end
		fight.working = true
		local mark = rules.marks[fight.stage]
		local part = mark - (rules.marks[fight.stage - 1] or 0)
		fight.progress =
			math.min(fight.progress + seconds * part / rules.workSeconds[fight.stage], mark)
		if fight.progress >= mark then
			news.changed = true
			if fight.stage == #rules.marks then
				fight:win()
				return news
			end
			phase.done = t
			-- Let a sweep that has started finish, then clear the floor.
			local _, _, ends = round(phase, t)
			phase.seconds = (if beam.on then ends else t) + rules.sinkSeconds + 0.3
		end
		return news
	end

	return fight
end

return NightGuard
