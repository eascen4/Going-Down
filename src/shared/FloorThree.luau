-- Floor three's rules: the luggage on the floor, what the wrench hits, and what bursts and pays.
-- Knows nothing about Studio.
local Balance = require("./Balance")
local Hold = require("./Hold")

export type Kind = "case" | "big" | "golden" | "trunk"
export type Case = {
	id: number,
	kind: Kind,
	look: string,
	x: number,
	z: number,
	turn: number,
	lying: boolean,
	tough: number,
	left: number,
	-- Seconds until it has slid into place.
	landsIn: number,
}
-- `keys` is set when the hit burst it.
export type Hit = {
	id: number,
	kind: Kind,
	left: number,
	tough: number,
	keys: number?,
	-- Where the case stands, for whoever turns to it.
	x: number,
	z: number,
}
export type Swing = { hits: { Hit } }
export type Spot = { x: number, y: number, z: number }
type Rules = typeof(Balance.floorThree)

local FloorThree = {}

function FloorThree.inRoom(rules: Rules, x: number, y: number, z: number): boolean
	local room = rules.room
	return math.abs(x) <= room.halfX
		and z >= room.back
		and z <= room.front
		and y >= room.bottom
		and y <= room.top
end

function FloorThree.new(rules: Rules, random: typeof(math.random))
	local cases: { [number]: Case } = {}
	-- `sweeper` once the gate is paid for. It stays in later runs, where the gate is `locked` again.
	-- `luck` comes from the bulbs and badges, `keyBoost` from the badge being worn.
	local room = {
		keys = 0,
		opened = false,
		sweeper = false,
		locked = false,
		luck = 1,
		keyBoost = 1,
		cases = cases,
	}
	local lastId = 0
	local untilCase, untilTrunk, untilSwing = 0, rules.trunkSeconds, 0
	local levels: { [string]: number } = {}
	local upgrades: { [string]: Balance.Upgrade } = {}
	for _, upgrade in rules.upgrades do
		upgrades[upgrade.key] = upgrade
		levels[upgrade.key] = 1
	end

	-- The luggage itself isn't saved: every visit starts with a fresh floor and a whole trunk.
	function room:restore(
		saved: { [string]: number },
		keys: number,
		opened: boolean,
		sweeper: boolean
	)
		for key in levels do
			levels[key] = saved[key]
		end
		room.keys, room.opened, room.sweeper = keys, opened, sweeper
	end

	function room:value(key: string): number
		return upgrades[key].values[levels[key]]
	end

	function room:level(key: string): number
		return levels[key]
	end

	-- Nil when the upgrade is unknown or fully bought.
	function room:cost(key: string): number?
		local upgrade = upgrades[key]
		return upgrade and upgrade.costs[levels[key]]
	end

	function room:buyAt(key: string, shownLevel: number, x: number, y: number, z: number): boolean
		local cost = room:cost(key)
		if not cost or levels[key] ~= shownLevel or room.keys < cost then
			return false
		end
		if not FloorThree.inRoom(rules, x, y, z) then
			return false
		end
		room.keys -= cost
		levels[key] += 1
		if key == "luggage" then
			untilCase = 0 -- the chute answers at once
		end
		return true
	end

	-- The gate, held open like the elevator repairs.
	local hold = Hold.new()
	function room:beginHold(now: number)
		hold:begin(now)
	end
	function room:endHold(now: number)
		hold:stop(now)
	end
	function room:finishHold(
		now: number,
		timing: { read hold: number, read holdTolerance: number }
	): boolean
		if not hold:complete(now, timing) or room.keys < rules.gateCost then
			return false
		end
		if room.sweeper and not room.locked then
			return false
		end
		room.keys -= rules.gateCost
		room.sweeper, room.locked = true, false
		return true
	end

	-- The roomiest of a few random spots, so cases don't pile onto each other.
	-- With `near`, a spot right beside that case, so one swing can hit both.
	local function findSpot(near: Case?): (number, number)
		local floor, chute = rules.floor, rules.chute
		local bestX, bestZ, best = 0, 0, -1
		for _ = 1, 12 do
			local x = floor.left + random() * (floor.right - floor.left)
			local z = floor.back + random() * (floor.front - floor.back)
			if near then
				local angle = random() * 2 * math.pi
				x = math.clamp(near.x + math.cos(angle) * rules.bunch, floor.left, floor.right)
				z = math.clamp(near.z + math.sin(angle) * rules.bunch, floor.back, floor.front)
			end
			if x > chute.left and z > chute.back and z < chute.front then
				continue
			end
			local gap = math.sqrt((x - rules.trunk.x) ^ 2 + (z - rules.trunk.z) ^ 2) - 1.5
			for _, other in cases do
				gap = math.min(gap, math.sqrt((other.x - x) ^ 2 + (other.z - z) ^ 2))
			end
			if gap > best then
				bestX, bestZ, best = x, z, gap
			end
			if gap >= rules.spacing then
				break
			end
		end
		return bestX, bestZ
	end

	local function pick(names: { string }): string
		return names[math.min(math.floor(random() * #names) + 1, #names)]
	end

	local function add(kind: Kind, landsIn: number, near: Case?): Case
		lastId += 1
		local x, z = findSpot(near)
		local bag = kind == "case" and random() < rules.bagShare
		local tough = rules.kinds[kind].tough
		local case: Case = {
			id = lastId,
			kind = kind,
			look = if kind == "trunk"
				then "HeavyTrunk"
				elseif bag then pick(rules.bags)
				else pick(rules.suitcases),
			x = x,
			z = z,
			turn = (random() - 0.5) * 2.4,
			lying = kind ~= "trunk" and not bag and random() < 0.45,
			tough = tough,
			left = tough,
			landsIn = landsIn,
		}
		cases[case.id] = case
		return case
	end

	local function plain(): Kind
		return if random() < rules.bigShare then "big" else "case"
	end
	for _ = 1, rules.startCases do
		add(plain(), 0)
	end
	local first = add("trunk", 0)
	first.x, first.z, first.turn = rules.trunk.x, rules.trunk.z, rules.trunk.turn

	local function count(trunks: boolean): number
		local total = 0
		for _, case in cases do
			total += if (case.kind == "trunk") == trunks then 1 else 0
		end
		return total
	end

	-- One swing from here. Nil when nothing is close enough.
	function room:swing(x: number, y: number, z: number): Swing?
		if not FloorThree.inRoom(rules, x, y, z) then
			return nil
		end
		local hits: { Hit } = {}
		for id, case in cases do
			local grown = if case.kind == "big" then rules.bigSize else 1
			local size = rules.caseSize * (if case.kind == "trunk" then 3 else grown)
			local reach = rules.circle + size
			if case.landsIn > 0 or (case.x - x) ^ 2 + (case.z - z) ^ 2 > reach * reach then
				continue
			end
			case.left = math.max(case.left - room:value("swing"), 0)
			local hit: Hit = {
				id = id,
				kind = case.kind,
				left = case.left,
				tough = case.tough,
				x = case.x,
				z = case.z,
			}
			if case.left == 0 then
				local pay =
					math.round(rules.kinds[case.kind].keys * room:value("worth") * room.keyBoost)
				hit.keys = pay
				room.keys += pay
				room.opened = room.opened or case.kind == "trunk"
				cases[id] = nil
			end
			table.insert(hits, hit)
		end
		return if #hits > 0 then { hits = hits } else nil
	end

	-- `at` is the player, or nil while they are elsewhere or can't swing.
	function room:advance(seconds: number, at: Spot?): { arrived: { Case }, swing: Swing? }
		for _, case in cases do
			case.landsIn = math.max(case.landsIn - seconds, 0)
		end
		local arrived: { Case } = {}
		untilCase -= seconds
		-- Waits for space for the whole drop, so it always lands as a bunch.
		if
			untilCase <= 0
			and count(false) + room:value("luggage") <= rules.limits[levels.luggage]
		then
			untilCase = rules.caseSeconds
			local lead: Case? = nil
			for index = 0, room:value("luggage") - 1 do
				local golden = room.opened
					and random() < math.min(rules.goldenShare * room.luck, rules.goldenMost)
				local landsIn = rules.slideSeconds + index * rules.dropGap
				local case = add(if golden then "golden" else plain(), landsIn, lead)
				lead = lead or case
				table.insert(arrived, case)
			end
		end
		if room.opened and count(true) == 0 then
			untilTrunk -= seconds
			if untilTrunk <= 0 then
				untilTrunk = rules.trunkSeconds
				table.insert(arrived, add("trunk", rules.slideSeconds))
			end
		end
		untilSwing = math.max(untilSwing - seconds, 0)
		local swing = if at and untilSwing < 1e-9 then room:swing(at.x, at.y, at.z) else nil
		if swing then
			untilSwing = rules.swingSeconds
		end
		return { arrived = arrived, swing = swing }
	end

	return room
end

return FloorThree
