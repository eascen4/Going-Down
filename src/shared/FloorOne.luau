-- Floor one's rules: what drops, what it pays, and what can be bought. Knows nothing about Studio.
local Balance = require("./Balance")

type Rules = {
	read upgrades: { Balance.Upgrade },
	read repairCost: number,
	read goldenTimes: number,
	read firstShakeSeconds: number,
	read maxOnFloor: number,
	read spread: { number },
	read mouth: { read x: number, read z: number },
	read floor: {
		read left: number,
		read right: number,
		read back: number,
		read front: number,
	},
	read rideSeconds: number,
	read pickupSlack: number,
}
export type Coin = { id: number, x: number, z: number, value: number, golden: boolean }

local FloorOne = {}

function FloorOne.new(rules: Rules, random: typeof(math.random))
	local state = { cash = 0, floor = 1, riding = false, rideElapsed = 0 }
	local levels: { [string]: number } = {}
	local upgrades: { [string]: Balance.Upgrade } = {}
	for _, upgrade in rules.upgrades do
		upgrades[upgrade.key] = upgrade
		levels[upgrade.key] = 1
	end
	local untilShake, lastId, count = rules.firstShakeSeconds, 0, 0
	local goldenOwed = false
	local onFloor: { [number]: Coin } = {}

	function state:value(key: string): number
		return upgrades[key].values[levels[key]]
	end

	function state:level(key: string): number
		return levels[key]
	end

	-- Nil when the upgrade is unknown or fully bought.
	function state:cost(key: string): number?
		local upgrade = upgrades[key]
		return upgrade and upgrade.costs[levels[key]]
	end

	local function landing(): (number, number)
		local spread, floor = rules.spread[levels.coins], rules.floor
		while true do
			local angle = (random() - 0.5) * math.pi
			-- The root spreads coins evenly over the area instead of piling them at the machine.
			local distance = spread * math.sqrt(0.03 + 0.97 * random())
			local x = rules.mouth.x + math.sin(angle) * distance
			local z = rules.mouth.z + math.cos(angle) * distance
			if x > floor.left and x < floor.right and z > floor.back and z < floor.front then
				return x, z
			end
		end
	end

	-- Returns one list of coins per shake that happened in this time.
	function state:advance(seconds: number): { { Coin } }
		local shakes = {}
		if state.riding then
			state.rideElapsed += seconds
			if state.rideElapsed >= rules.rideSeconds then
				state.floor = 2
				state.riding = false
			end
		elseif state.floor == 1 then
			untilShake -= seconds
			while untilShake <= 0 do
				untilShake += state:value("speed")
				local coins = {}
				for _ = 1, math.min(state:value("coins"), rules.maxOnFloor - count) do
					lastId += 1
					count += 1
					local golden = goldenOwed or random() < state:value("golden")
					goldenOwed = false
					local x, z = landing()
					local value = state:value("value") * (if golden then rules.goldenTimes else 1)
					local coin = { id = lastId, x = x, z = z, value = value, golden = golden }
					onFloor[lastId] = coin
					table.insert(coins, coin)
				end
				table.insert(shakes, coins)
			end
		end
		return shakes
	end

	function state:coin(id: number): Coin?
		return onFloor[id]
	end

	function state:collect(id: number): boolean
		local coin = onFloor[id]
		if not coin then
			return false
		end
		onFloor[id] = nil
		count -= 1
		state.cash += coin.value
		return true
	end

	-- Whether a player standing here may pick this coin up.
	function state:canReach(id: number, x: number, y: number, z: number): boolean
		local coin = onFloor[id]
		local allowed = state:value("reach") + rules.pickupSlack
		return coin ~= nil
			and Balance.onFloorOne(y)
			and (x - coin.x) ^ 2 + (z - coin.z) ^ 2 <= allowed ^ 2
	end

	function state:buy(key: string): boolean
		local cost = state:cost(key)
		if state.riding or state.floor ~= 1 or not cost or state.cash < cost then
			return false
		end
		state.cash -= cost
		levels[key] += 1
		-- The machine answers at once, and golden coins start with a sure one.
		untilShake = 0
		goldenOwed = key == "golden"
		return true
	end

	function state:buyAt(key: string, shownLevel: number, x: number, y: number, z: number): boolean
		return Balance.inBoardRange(x, y, z) and levels[key] == shownLevel and state:buy(key)
	end

	function state:pressElevator(): boolean
		if state.riding or state.floor ~= 1 or state.cash < rules.repairCost then
			return false
		end
		state.cash -= rules.repairCost
		state.riding = true
		table.clear(onFloor)
		count = 0
		return true
	end

	-- A completed prompt can report release just before the trigger. Measure the
	-- actual hold, never the time spent waiting after an early release.
	local began: number? = nil
	local released: number? = nil
	function state:beginHold(now: number)
		began, released = now, nil
	end
	function state:endHold(now: number)
		released = released or now
	end
	function state:finishHold(
		now: number,
		timing: { read hold: number, read holdTolerance: number }
	): boolean
		local start, stop = began, released or now
		began, released = nil, nil
		return start ~= nil
			and now - stop <= timing.holdTolerance
			and stop - start >= timing.hold - timing.holdTolerance
			and state:pressElevator()
	end

	return state
end

return FloorOne
