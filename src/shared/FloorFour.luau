-- Floor four's rules: rolling for badges on the plate, which one is worn, and what it does.
-- Knows nothing about Studio.
local Balance = require("./Balance")
local Hold = require("./Hold")
local Luck = require("./Luck")

-- `luck`, `coins` and `keys` multiply while the badge is worn. `oneIn` is the odds before luck.
export type Badge = {
	key: string,
	name: string,
	oneIn: number,
	luck: number,
	coins: number,
	keys: number,
}
export type Roll = { badge: Badge, new: boolean, chance: number }
export type Spot = { x: number, y: number, z: number }
type Rules = typeof(Balance.floorFour)

local FloorFour = {}

local oneIn: { number } = {}
local byKey: { [string]: Badge } = {}
for index, badge in Balance.floorFour.badges do
	oneIn[index] = badge.oneIn
	byKey[badge.key] = badge
end

function FloorFour.badge(key: string): Badge?
	return byKey[key]
end

function FloorFour.inRoom(rules: Rules, x: number, y: number, z: number): boolean
	local room = rules.room
	return math.abs(x) <= room.halfX
		and z >= room.back
		and z <= room.front
		and y >= room.bottom
		and y <= room.top
end

-- A jump doesn't leave the plate.
function FloorFour.onPlate(rules: Rules, at: Spot?): boolean
	local plate = rules.plate
	return at ~= nil
		and math.abs(at.y - plate.y) <= 8
		and (at.x - plate.x) ^ 2 + (at.z - plate.z) ^ 2 <= plate.radius ^ 2
end

-- The luck that the badges give: the worn one's, and a little for each kind ever found.
function FloorFour.luck(rules: Rules, worn: string?, kinds: number): number
	local badge = worn and byKey[worn]
	return (if badge then badge.luck else 1) * (1 + kinds * rules.luckPerKind)
end

function FloorFour.new(rules: Rules, random: typeof(math.random))
	-- `bulbLuck` comes from floor two. `riding` lasts from the elevator's repair until the Night Guard's
	-- floor; `repaired` is from then on.
	local room = {
		worn = nil :: string?,
		auto = false,
		bulbLuck = 1,
		-- How much faster names roll, from the restocker.
		pace = 1,
		riding = false,
		repaired = false,
	}
	local rideElapsed = 0
	local counts: { [string]: number } = {}
	local untilRoll = 0
	local levels: { [string]: number } = {}
	local upgrades: { [string]: Balance.Upgrade } = {}
	for _, upgrade in rules.upgrades do
		upgrades[upgrade.key] = upgrade
		levels[upgrade.key] = 1
	end

	function room:restore(saved: { [string]: number }, badges: { [string]: number }, worn: string?)
		for key in levels do
			levels[key] = saved[key]
		end
		counts = table.clone(badges)
		room.worn = worn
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

	-- The keys belong to floor three, so they come in as a wallet.
	function room:buyAt(
		wallet: { keys: number },
		key: string,
		shownLevel: number,
		x: number,
		y: number,
		z: number
	): boolean
		local cost = room:cost(key)
		if not cost or levels[key] ~= shownLevel or wallet.keys < cost then
			return false
		end
		if not FloorFour.inRoom(rules, x, y, z) then
			return false
		end
		wallet.keys -= cost
		levels[key] += 1
		return true
	end

	function room:count(key: string): number
		return counts[key] or 0
	end

	function room:kinds(): number
		local total = 0
		for _, badge in rules.badges do
			total += if room:count(badge.key) > 0 then 1 else 0
		end
		return total
	end

	-- The share of kinds found. Rounds down, so 100 means all of them.
	function room:percent(): number
		return math.floor(100 * room:kinds() / #rules.badges)
	end

	function room:luck(): number
		return FloorFour.luck(rules, room.worn, room:kinds())
	end

	function room:boost(kind: "coins" | "keys"): number
		local badge = room.worn and byKey[room.worn]
		if not badge then
			return 1
		end
		return if kind == "coins" then badge.coins else badge.keys
	end

	function room:rollLuck(): number
		return room.bulbLuck * room:luck() * room:value("badgeLuck")
	end

	-- Only badges that were found can be worn.
	function room:rollSeconds(): number
		return room:value("rolls") / room.pace
	end

	function room:wear(key: string): boolean
		if room:count(key) == 0 or room.worn == key then
			return false
		end
		room.worn = key
		return true
	end

	local function pick(): (Badge, number)
		local left = random()
		local chances = Luck.chances(oneIn, room:rollLuck())
		for index, chance in chances do
			left -= chance
			if left < 0 then
				return rules.badges[index], chance
			end
		end
		return rules.badges[#rules.badges], chances[#rules.badges]
	end

	-- The badge is theirs as soon as it is paid. The device shows the names sliding afterwards.
	function room:roll(wallet: { cash: number }, at: Spot?): Roll?
		if untilRoll > 1e-9 or wallet.cash < rules.rollCost or not FloorFour.onPlate(rules, at) then
			return nil
		end
		wallet.cash -= rules.rollCost
		untilRoll = room:rollSeconds()
		local badge, chance = pick()
		local before = room:count(badge.key)
		counts[badge.key] = before + 1
		room.worn = room.worn or badge.key
		return { badge = badge, new = before == 0, chance = chance }
	end

	function room:setAuto(auto: boolean, at: Spot?)
		room.auto = auto and FloorFour.onPlate(rules, at)
	end

	-- Returns what Auto rolled in this time: one at most, so a pause never spends a pile of coins.
	function room:advance(seconds: number, wallet: { cash: number }, at: Spot?): { Roll }
		untilRoll = math.max(untilRoll - seconds, 0)
		if not room.auto then
			return {}
		end
		if not FloorFour.onPlate(rules, at) then
			return {} -- it goes on when the player steps back on
		end
		if wallet.cash < rules.rollCost then
			room.auto = false
			return {}
		end
		local roll = room:roll(wallet, at)
		return if roll then { roll } else {}
	end

	-- The repair costs nothing but enough different badges.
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
		if not hold:complete(now, timing) or room.riding or room.repaired then
			return false
		end
		if room:kinds() < Balance.restart.badges then
			return false
		end
		room.riding, rideElapsed = true, 0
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

return FloorFour
