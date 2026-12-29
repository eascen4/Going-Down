-- The sweeper's rules: where it walks on floor one, what its broom gathers, and what drops through the
-- grate. It pushes one pile, which holds the coins it has gathered. Knows nothing about Studio.
local Balance = require("./Balance")
local FloorOne = require("./FloorOne")

type Rules = typeof(Balance.sweeper)
type Floor = typeof(FloorOne.new(Balance, math.random))
export type Mode = "rest" | "walk" | "push" | "pour"
-- One stretch of its round, for the player's device to draw.
export type Leg = {
	mode: Mode,
	x: number,
	z: number,
	toX: number,
	toZ: number,
	seconds: number,
}
export type News = { leg: Leg?, gathered: { number }, poured: number }

local Sweeper = {}

function Sweeper.changed(news: News, before: number, after: number): boolean
	return news.leg ~= nil or #news.gathered > 0 or before ~= after
end

function Sweeper.new(rules: Rules, floor: Floor)
	local grate, room = rules.grate, rules.room
	local sweeper = {
		mode = "rest" :: Mode,
		x = grate.x,
		z = grate.z,
		toX = grate.x,
		toZ = grate.z,
		-- How much faster it is than usual, from the restocker.
		pace = 1,
		-- What it is pushing.
		value = 0,
		drops = 0,
	}
	local left, sinceLook = rules.restSeconds, 0
	-- The heaps it has already taken from on this trip.
	local touched: { [number]: boolean } = {}

	local function begin(mode: Mode, toX: number, toZ: number, seconds: number)
		sweeper.mode, sweeper.toX, sweeper.toZ, left = mode, toX, toZ, seconds
	end

	function sweeper:leg(): Leg
		return {
			mode = sweeper.mode,
			x = sweeper.x,
			z = sweeper.z,
			toX = sweeper.toX,
			toZ = sweeper.toZ,
			seconds = left,
		}
	end

	local function rest()
		begin("rest", sweeper.x, sweeper.z, rules.restSeconds)
	end

	-- Behind the thickest patch of coins, seen from the grate.
	local function setOut()
		local coins = floor:landed()
		local bestX, bestZ, most = 0, 0, 0
		for _, coin in coins do
			local near = 0
			for _, other in coins do
				if (other.x - coin.x) ^ 2 + (other.z - coin.z) ^ 2 <= rules.patch ^ 2 then
					near += math.min(other.drops, rules.bite)
				end
			end
			if near > most then
				bestX, bestZ, most = coin.x, coin.z, near
			end
		end
		if most == 0 then
			rest()
			return
		end
		local dx, dz = bestX - grate.x, bestZ - grate.z
		local away = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
		local behind = rules.ahead + rules.patch / 2
		local x = math.clamp(bestX + dx / away * behind, room.left, room.right)
		local z = math.clamp(bestZ + dz / away * behind, room.back, room.front)
		local path = math.sqrt((x - sweeper.x) ^ 2 + (z - sweeper.z) ^ 2)
		begin("walk", x, z, path / (rules.walkSpeed * sweeper.pace))
	end

	local function push()
		table.clear(touched)
		local dx, dz = grate.x - sweeper.x, grate.z - sweeper.z
		local away = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
		local path = math.max(away - rules.ahead, 0)
		local x, z = sweeper.x + dx / away * path, sweeper.z + dz / away * path
		begin("push", x, z, path / (rules.pushSpeed * sweeper.pace))
	end

	-- The middle of the pile, in front of its feet on the way to the grate.
	function sweeper:pileAt(): (number, number)
		local dx, dz = grate.x - sweeper.x, grate.z - sweeper.z
		local away = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
		local reach = math.min(rules.ahead, away)
		return sweeper.x + dx / away * reach, sweeper.z + dz / away * reach
	end

	local function gather(gathered: { number })
		local x, z = sweeper:pileAt()
		for id, coin in floor:landed() do
			local space = math.min(rules.load - sweeper.drops, rules.bite)
			if space <= 0 then
				return
			end
			-- Anything from its feet to the pile counts, so a coin in a corner isn't out of reach.
			local alongX, alongZ = x - sweeper.x, z - sweeper.z
			local share = ((coin.x - sweeper.x) * alongX + (coin.z - sweeper.z) * alongZ)
				/ math.max(alongX ^ 2 + alongZ ^ 2, 0.01)
			share = math.clamp(share, 0, 1)
			local offX = coin.x - sweeper.x - alongX * share
			local offZ = coin.z - sweeper.z - alongZ * share
			if touched[id] or offX ^ 2 + offZ ^ 2 > rules.width ^ 2 then
				continue
			end
			touched[id] = true
			local value, drops, gone = floor:bite(id, space)
			sweeper.value += value
			sweeper.drops += drops
			if gone then
				table.insert(gathered, id)
			end
		end
	end

	-- Empties the pile into the player's total.
	local function pay(): number
		local value = sweeper.value
		floor.cash += value
		sweeper.value, sweeper.drops = 0, 0
		return value
	end

	-- `leg` is set when it starts something new.
	function sweeper:advance(seconds: number): News
		local news: News = { leg = nil, gathered = {}, poured = 0 }
		local before = left
		left = math.max(left - seconds, 0)
		if before > 0 then
			local share = (before - left) / before
			sweeper.x += (sweeper.toX - sweeper.x) * share
			sweeper.z += (sweeper.toZ - sweeper.z) * share
		end
		if sweeper.mode == "push" then
			sinceLook += seconds
			if sinceLook >= 0.1 or left == 0 then
				sinceLook = 0
				gather(news.gathered)
			end
		end
		if left > 0 then
			return news
		end
		if sweeper.mode == "walk" then
			push()
		elseif sweeper.mode == "push" then
			news.poured = pay()
			begin("pour", sweeper.x, sweeper.z, rules.pourSeconds)
		else
			setOut()
		end
		news.leg = sweeper:leg()
		return news
	end

	-- A player walking through the pile takes it by hand. Returns what it paid.
	function sweeper:take(x: number, y: number, z: number): number
		local pileX, pileZ = sweeper:pileAt()
		local allowed = rules.grab + rules.grabSlack
		if
			sweeper.mode ~= "push"
			or sweeper.value == 0
			or not Balance.onFloorOne(y)
			or (x - pileX) ^ 2 + (z - pileZ) ^ 2 > allowed ^ 2
		then
			return 0
		end
		rest()
		return pay()
	end

	return sweeper
end

return Sweeper
