-- Floor two's rules: where cranking counts, which bulbs it finds, and what they do.
-- Knows nothing about Studio.
export type Bulb = { key: string, name: string, weight: number, value: number, luck: number }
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
	read findSeconds: number,
	read bulbs: { Bulb },
}
export type Find = { bulb: Bulb, new: boolean }

local FloorTwo = {}

-- Inside the marked line: a rectangle with round corners. A jump doesn't interrupt the crank.
function FloorTwo.inZone(rules: Rules, x: number, y: number, z: number): boolean
	local zone = rules.zone
	local overX = math.max(math.abs(x - zone.x) - (zone.halfX - zone.corner), 0)
	local overZ = math.max(math.abs(z - zone.z) - (zone.halfZ - zone.corner), 0)
	return math.abs(y - zone.y) <= 8 and overX ^ 2 + overZ ^ 2 <= zone.corner ^ 2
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

function FloorTwo.new(rules: Rules, random: typeof(math.random))
	local room = {}
	local counts: { [string]: number } = {}
	local untilFind = rules.firstFindSeconds

	function room:count(key: string): number
		return counts[key] or 0
	end

	local function boost(of: (Bulb) -> number): number
		local sum = 1
		for _, bulb in rules.bulbs do
			sum += room:count(bulb.key) * of(bulb)
		end
		return sum
	end
	-- Both are multipliers: 1 before the first bulb.
	function room:coinBoost(): number
		return boost(function(bulb)
			return bulb.value
		end)
	end
	function room:luck(): number
		return boost(function(bulb)
			return bulb.luck
		end)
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
			untilFind += rules.findSeconds
			local bulb = room:roll(room:luck())
			counts[bulb.key] = room:count(bulb.key) + 1
			table.insert(finds, { bulb = bulb, new = counts[bulb.key] == 1 })
		end
		return finds
	end

	-- The share of kinds found. Rounds down, so 100 means all of them.
	function room:percent(): number
		return FloorTwo.percent(rules, function(key)
			return room:count(key)
		end)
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
