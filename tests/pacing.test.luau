-- Walks a simulated player around the real floor: sweep the nearest coins, and walk to a panel
-- as soon as the cheapest upgrade is affordable. Times count from spawning in the elevator.
local FloorOne = require("../src/shared/FloorOne")
local rules = require("../src/shared/Balance")

local TICK = 0.05
local panelZ: { [string]: number } =
	{ coins = -16.2, speed = -10.6, reach = -2.7, value = 2.7, golden = 11.5 }

type Player = { speed: number, pause: number, skip: { [string]: boolean }?, save: number? }

local function simulate(player: Player, seed: number)
	math.randomseed(seed)
	local floor = FloorOne.new(rules, math.random)
	local x: number, z: number, wait = 0, 23, player.pause
	local coins: { [number]: { x: number, z: number, landed: number } } = {}
	local bought: { string } = {}
	local first, golden, repair, biggestGap, lastBuy, most = 0, 0, 0, 0, 0, 0

	for tick = 1, 900 / TICK do
		local time = tick * TICK
		for _, shake in floor:advance(TICK) do
			for _, coin in shake do
				local landed = time + rules.rattleSeconds + rules.coinFlightSeconds
				coins[coin.id] = { x = coin.x, z = coin.z, landed = landed }
			end
		end

		-- The cheapest upgrade this player still wants.
		local key: string?, price = nil, math.huge
		for _, upgrade in rules.upgrades do
			local cost = floor:cost(upgrade.key)
			local wanted = not (player.skip and player.skip[upgrade.key])
			if wanted and cost and cost < price and cost <= (player.save or math.huge) then
				key, price = upgrade.key, cost
			end
		end

		local targetX: number, targetZ: number, nearest = x, z, math.huge
		local reach, lying = floor:value("reach"), 0
		for id, coin in coins do
			lying += 1
			local distance = math.sqrt((coin.x - x) ^ 2 + (coin.z - z) ^ 2)
			if time >= coin.landed and distance <= reach then
				floor:collect(id)
				coins[id] = nil
			elseif distance < nearest then
				targetX, targetZ, nearest = coin.x, coin.z, distance
			end
		end
		most = math.max(most, lying)

		if key and floor.cash >= price then
			targetX, targetZ, nearest = -12, panelZ[key], math.huge
			if math.abs(x + 12) < 3 and math.abs(z - panelZ[key]) < 3 then
				assert(floor:buy(key), "purchase refused")
				table.insert(bought, `{key} {math.round(time)}s`)
				first = if first == 0 then time else first
				golden = if key == "golden" and golden == 0 then time else golden
				biggestGap = math.max(biggestGap, time - lastBuy)
				lastBuy = time
				wait = player.pause
			end
		elseif not key and floor.cash >= rules.repairCost then
			repair = time
			break
		end

		wait -= TICK
		if wait <= 0 then
			local dx, dz = targetX - x, targetZ - z
			local distance = math.sqrt(dx * dx + dz * dz)
			local step = math.min(distance, player.speed * TICK)
			if distance > 0.1 then
				x += dx / distance * step
				z += dz / distance * step
			end
		end
	end
	assert(repair > 0, "repair unreachable within fifteen minutes")
	return {
		first = first,
		golden = golden,
		repair = repair,
		gap = biggestGap,
		most = most,
		bought = bought,
	}
end

local function average(name: string, player: Player)
	local runs = 20
	local first, golden, repair, gap, most = 0, 0, 0, 0, 0
	local bought: { string } = {}
	for seed = 1, runs do
		local run = simulate(player, seed)
		first += run.first / runs
		golden += run.golden / runs
		repair += run.repair / runs
		gap = math.max(gap, run.gap)
		most = math.max(most, run.most)
		bought = run.bought
	end
	print(
		string.format(
			"%-28s first %3.0fs  golden %3.0fs  repair %3.0fs  longest wait %2.0fs  most coins %d",
			name,
			first,
			golden,
			repair,
			gap,
			most
		)
	)
	return first, repair, bought
end

-- Walking speed is 16 studs a second; nobody steers perfectly, so these are a bit slower.
local first, repair, bought = average("Typical, buys everything", { speed = 12, pause = 1.5 })
print("  " .. table.concat(bought, ", "))
average("Quick, buys everything", { speed = 16, pause = 0.5 })
average("Slow, buys everything", { speed = 7, pause = 4 })
average("Typical, no golden coins", { speed = 12, pause = 1.5, skip = { golden = true } })
average("Typical, skips the dearest", { speed = 12, pause = 1.5, save = 400 })
assert(math.abs(first - 30) <= 8, "the first upgrade is not around 0:30")
assert(math.abs(repair - 240) <= 25, "the repair is not around 4:00")
