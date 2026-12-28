-- Floor one's rules: what drops, what it pays, and what can be bought. Knows nothing about Studio.
local Balance = require("./Balance")
local Hold = require("./Hold")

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
-- `drops` is how many coins are in it: more than one makes it a heap.
export type Coin = {
	id: number,
	x: number,
	z: number,
	value: number,
	golden: boolean,
	drops: number,
	-- When it is down, on the floor's own clock. Nil for coins that were already lying there.
	lands: number?,
}

local FloorOne = {}

function FloorOne.new(rules: Rules, random: typeof(math.random))
	-- Once the elevator is repaired `floor` stays 2, wherever the player goes.
	-- The boost and the luck come from floor two's bulbs.
	local state = { cash = 0, floor = 1, riding = false, rideElapsed = 0, coinBoost = 1, luck = 1 }
	local levels: { [string]: number } = {}
	local upgrades: { [string]: Balance.Upgrade } = {}
	for _, upgrade in rules.upgrades do
		upgrades[upgrade.key] = upgrade
		levels[upgrade.key] = 1
	end
	local untilShake, lastId, count = rules.firstShakeSeconds, 0, 0
	local goldenOwed = false
	local clock = 0
	local onFloor: { [number]: Coin } = {}
	local grown: { [number]: Coin } = {}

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

	function state:pile(): (number, number, number)
		local total, drops = 0, 0
		for _, coin in onFloor do
			total += coin.value
			drops += coin.drops
		end
		return total, count, drops
	end

	-- What the sweeper takes in this time, without playing it out: what the machine drops, up to
	-- what it can carry, at the average worth of a coin.
	function state:swept(seconds: number, pace: number?): number
		local coins = math.min(
			state:value("coins") / state:value("speed"),
			Balance.sweeper.away.coinsASecond * (pace or 1)
		)
		local golden = math.min(state:value("golden") * state.luck, 1)
		local average = state:value("value")
			* state.coinBoost
			* (1 + golden * (rules.goldenTimes - 1))
		return math.floor(coins * average * seconds)
	end

	-- Lifts every upgrade to at least this level.
	function state:raise(level: number)
		for key in levels do
			levels[key] = math.max(levels[key], math.min(level, #upgrades[key].values))
		end
	end

	function state:put(coin: Coin)
		onFloor[coin.id] = coin
		count += 1
	end

	-- Restore the total and size of the pile without rerolling its payout. A save from when the
	-- floor held more comes back as fewer, bigger heaps.
	function state:restore(saved: { [string]: number }, total: number, size: number, drops: number)
		for key in levels do
			levels[key] = saved[key]
		end
		for left = math.min(size, rules.maxOnFloor), 1, -1 do
			lastId += 1
			local x, z = landing()
			local value, depth = math.floor(total / left), math.floor(drops / left)
			local coin: Coin =
				{ id = lastId, x = x, z = z, value = value, golden = false, drops = depth }
			state:put(coin)
			grown[lastId] = coin
			total -= value
			drops -= depth
		end
	end

	-- What a coin pays. A fraction is settled by chance, so small boosts count from the first bulb
	-- on and coins still pay whole numbers.
	local function worth(golden: boolean): number
		local exact = state:value("value")
			* (if golden then rules.goldenTimes else 1)
			* state.coinBoost
		local whole = math.floor(exact + 1e-9)
		local rest = exact - whole
		return if rest > 1e-9 and random() < rest then whole + 1 else whole
	end

	-- The floor is full: the coin joins one that is already lying there.
	local function merge(value: number)
		local skip = math.floor(random() * count)
		for id, coin in onFloor do
			if skip <= 0 then
				coin.value += value
				coin.drops += 1
				grown[id] = coin
				return
			end
			skip -= 1
		end
	end

	-- Returns one list of new coins per shake that happened in this time.
	function state:advance(seconds: number): { { Coin } }
		local shakes = {}
		clock += seconds
		if state.riding then
			state.rideElapsed += seconds
			if state.rideElapsed >= rules.rideSeconds then
				state.floor = 2
				state.riding = false
			end
		else
			untilShake -= seconds
			while untilShake <= 0 do
				untilShake += state:value("speed")
				local coins = {}
				for _ = 1, state:value("coins") do
					local golden = goldenOwed or random() < state:value("golden") * state.luck
					goldenOwed = false
					if count >= rules.maxOnFloor then
						merge(worth(golden))
						continue
					end
					lastId += 1
					local x, z = landing()
					local coin: Coin = {
						id = lastId,
						x = x,
						z = z,
						value = worth(golden),
						golden = golden,
						drops = 1,
						lands = clock + Balance.rattleSeconds + Balance.coinFlightSeconds,
					}
					state:put(coin)
					table.insert(coins, coin)
				end
				table.insert(shakes, coins)
			end
		end
		return shakes
	end

	-- The heaps that grew since the last call, so the player's device can redraw them.
	function state:takeGrown(): { Coin }
		local list = {}
		for _, coin in grown do
			table.insert(list, coin)
		end
		table.clear(grown)
		return list
	end

	function state:coin(id: number): Coin?
		return onFloor[id]
	end

	-- Everything lying on the floor, without what is still in the air.
	function state:landed(): { [number]: Coin }
		local down = {}
		for id, coin in onFloor do
			if not coin.lands or coin.lands <= clock then
				down[id] = coin
			end
		end
		return down
	end

	-- Takes up to this many coins off a heap, with their share of its value. `gone` when none are left.
	function state:bite(id: number, most: number): (number, number, boolean)
		local coin = onFloor[id]
		if not coin then
			return 0, 0, false
		end
		if coin.drops <= most then
			onFloor[id], grown[id] = nil, nil
			count -= 1
			return coin.value, coin.drops, true
		end
		local value = math.floor(coin.value * most / coin.drops)
		coin.value -= value
		coin.drops -= most
		grown[id] = coin
		return value, most, false
	end

	function state:collect(id: number): boolean
		local coin = onFloor[id]
		if not coin then
			return false
		end
		onFloor[id] = nil
		grown[id] = nil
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
		if state.riding or not cost or state.cash < cost then
			return false
		end
		state.cash -= cost
		levels[key] += 1
		-- The machine answers at once, and golden coins start with a sure one.
		untilShake = 0
		goldenOwed = goldenOwed or key == "golden"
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
		table.clear(grown)
		count = 0
		return true
	end

	local hold = Hold.new()
	function state:beginHold(now: number)
		hold:begin(now)
	end
	function state:endHold(now: number)
		hold:stop(now)
	end
	function state:finishHold(
		now: number,
		timing: { read hold: number, read holdTolerance: number }
	): boolean
		return hold:complete(now, timing) and state:pressElevator()
	end

	return state
end

return FloorOne
