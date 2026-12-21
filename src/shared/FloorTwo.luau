-- Floor two's rules: where cranking counts, which bulbs it finds, what they do, and the second
-- repair of the elevator.
-- Knows nothing about Studio.
local Balance = require("./Balance")
local Hold = require("./Hold")

export type Bulb = {
	key: string,
	name: string,
	limit: number,
	weight: number,
	value: number,
	luck: number,
}
type Zone = {
	read x: number,
	read y: number,
	read z: number,
	read halfX: number,
	read halfZ: number,
	read corner: number,
}
type Rules = {
	read zone: Zone,
	read firstFindSeconds: number,
	read room: {
		read halfX: number,
		read back: number,
		read front: number,
		read bottom: number,
		read top: number,
	},
	read upgrades: { Balance.Upgrade },
	read bulbs: { Bulb },
	read repairCost: number,
}
-- `counted` is false when you already have as many of this kind as you can.
export type Find = { bulb: Bulb, new: boolean, counted: boolean }

local FloorTwo = {}

-- Inside the marked line: a rectangle with round corners. A jump doesn't interrupt the crank.
function FloorTwo.inZone(rules: Rules, x: number, y: number, z: number): boolean
	local zone = rules.zone
	local overX = math.max(math.abs(x - zone.x) - (zone.halfX - zone.corner), 0)
	local overZ = math.max(math.abs(z - zone.z) - (zone.halfZ - zone.corner), 0)
	return math.abs(y - zone.y) <= 8 and overX ^ 2 + overZ ^ 2 <= zone.corner ^ 2
end

function FloorTwo.inRoom(rules: Rules, x: number, y: number, z: number): boolean
	local room = rules.room
	return math.abs(x) <= room.halfX
		and z >= room.back
		and z <= room.front
		and y >= room.bottom
		and y <= room.top
end

-- Each bulb's share of the finds. Luck multiplies the odds of all but the plainest.
function FloorTwo.chances(rules: Rules, luck: number): { number }
	local chances: { number }, total = {}, 0
	for index, bulb in rules.bulbs do
		chances[index] = bulb.weight * (if index == 1 then 1 else luck)
		total += chances[index]
	end
	for index, chance in chances do
		chances[index] = chance / total
	end
	return chances
end

-- A chance as the number in "1/20", kept to two digits so it is easy to read.
function FloorTwo.oneIn(chance: number): number
	local exact = 1 / chance
	local step = 10 ^ math.max(math.floor(math.log10(exact)) - 1, 0)
	return math.round(exact / step) * step
end

-- What all the bulbs add up to, as a multiplier: 1 before the first bulb.
function FloorTwo.boost(rules: Rules, countOf: (string) -> number, kind: "value" | "luck"): number
	local sum = 1
	for _, bulb in rules.bulbs do
		sum += countOf(bulb.key) * (if kind == "value" then bulb.value else bulb.luck)
	end
	return sum
end

function FloorTwo.new(rules: Rules, random: typeof(math.random))
	-- `riding` from the payment until floor three; `repaired` from then on.
	local room = { riding = false, repaired = false }
	local rideElapsed = 0
	local counts: { [string]: number } = {}
	local untilFind = rules.firstFindSeconds
	local levels: { [string]: number } = {}
	local upgrades: { [string]: Balance.Upgrade } = {}
	for _, upgrade in rules.upgrades do
		upgrades[upgrade.key] = upgrade
		levels[upgrade.key] = 1
	end

	function room:restore(saved: { [string]: number }, bulbs: { [string]: number })
		for key in levels do
			levels[key] = saved[key]
		end
		counts = table.clone(bulbs)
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

	-- The coins belong to floor one, so they come in as a wallet.
	function room:buyAt(
		wallet: { cash: number },
		key: string,
		shownLevel: number,
		x: number,
		y: number,
		z: number
	): boolean
		local cost = room:cost(key)
		if not cost or levels[key] ~= shownLevel or wallet.cash < cost then
			return false
		end
		if not FloorTwo.inRoom(rules, x, y, z) then
			return false
		end
		wallet.cash -= cost
		levels[key] += 1
		-- The generator answers with the next bulbs at once.
		untilFind = 0
		return true
	end

	function room:count(key: string): number
		return counts[key] or 0
	end

	local function countOf(key: string): number
		return room:count(key)
	end
	function room:coinBoost(): number
		return FloorTwo.boost(rules, countOf, "value")
	end
	function room:luck(): number
		return FloorTwo.boost(rules, countOf, "luck")
	end

	function room:roll(luck: number): Bulb
		local left = random()
		for index, chance in FloorTwo.chances(rules, luck) do
			left -= chance
			if left < 0 then
				return rules.bulbs[index]
			end
		end
		return rules.bulbs[#rules.bulbs]
	end

	-- Call only for time spent cranking. Returns the bulbs found in it.
	function room:crank(seconds: number): { Find }
		local finds = {}
		untilFind -= seconds
		while untilFind <= 0 do
			untilFind += room:value("crank")
			for _ = 1, room:value("more") do
				local bulb = room:roll(room:luck() * room:value("rare"))
				local before = room:count(bulb.key)
				local counted = before < bulb.limit
				if counted then
					counts[bulb.key] = before + 1
				end
				table.insert(finds, { bulb = bulb, new = before == 0, counted = counted })
			end
		end
		return finds
	end

	-- The share of kinds found. Rounds down, so 100 means all of them.
	function room:percent(): number
		return FloorTwo.percent(rules, function(key)
			return room:count(key)
		end)
	end

	-- The elevator is only for sale once the first bulb is in.
	local hold = Hold.new()
	function room:beginHold(now: number)
		hold:begin(now)
	end
	function room:endHold(now: number)
		hold:stop(now)
	end
	function room:finishHold(
		wallet: { cash: number },
		now: number,
		timing: { read hold: number, read holdTolerance: number }
	): boolean
		if not hold:complete(now, timing) or room.riding or room.repaired then
			return false
		end
		if room:percent() == 0 or wallet.cash < rules.repairCost then
			return false
		end
		wallet.cash -= rules.repairCost
		room.riding = true
		return true
	end

	-- True once, when the ride down ends.
	function room:ride(seconds: number): boolean
		if not room.riding then
			return false
		end
		rideElapsed += seconds
		if rideElapsed < Balance.laterRepair.rideSeconds then
			return false
		end
		room.riding, room.repaired = false, true
		return true
	end

	return room
end

function FloorTwo.percent(rules: Rules, countOf: (string) -> number): number
	local found = 0
	for _, bulb in rules.bulbs do
		found += if countOf(bulb.key) > 0 then 1 else 0
	end
	return math.floor(100 * found / #rules.bulbs)
end

return FloorTwo
