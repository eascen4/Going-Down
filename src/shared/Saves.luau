local Balance = require("./Balance")
local FloorOne = require("./FloorOne")
local FloorTwo = require("./FloorTwo")
local Travel = require("./Travel")
local Saves = {}

export type Data = {
	cash: number,
	pile: number,
	size: number,
	drops: number,
	levels: { [string]: number },
	bulbs: { [string]: number },
	at: number,
	highest: number,
	repaired: boolean,
	pending: boolean,
}

local function whole(n: any, min: number, max: number): boolean
	return type(n) == "number" and n >= min and n <= max and n % 1 == 0
end

function Saves.valid(d: any): boolean
	if
		type(d) ~= "table"
		or not whole(d.cash, 0, 2 ^ 53 - 1)
		or not whole(d.size, 0, Balance.maxOnFloor)
		or not whole(d.drops, d.size, 2 ^ 53 - 1)
		or not whole(d.pile, d.drops, 2 ^ 53 - 1)
		or (d.size == 0) ~= (d.pile == 0)
		or type(d.repaired) ~= "boolean"
		or type(d.pending) ~= "boolean"
		or not whole(d.at, 1, 2)
		or not whole(d.highest, 1, 2)
		or type(d.bulbs) ~= "table"
		or type(d.levels) ~= "table"
	then
		return false
	end
	for _, list in { Balance.upgrades, Balance.floorTwo.upgrades } do
		for _, u in list do
			if not whole(d.levels[u.key], 1, #u.values) then
				return false
			end
		end
	end
	local found = false
	for _, bulb in Balance.floorTwo.bulbs do
		if not whole(d.bulbs[bulb.key], 0, bulb.limit) then
			return false
		end
		found = found or d.bulbs[bulb.key] > 0
	end
	return (d.highest == 2) == found
		and (if d.repaired then not d.pending and (found or d.at == 2) else not found and d.at == 1)
end

function Saves.new(data: Data?)
	local floor = FloorOne.new(Balance, math.random)
	local generator = FloorTwo.new(Balance.floorTwo, math.random)
	local trip = Travel.new(#Balance.floors)
	if data then
		generator:restore(data.levels, data.bulbs)
		floor:restore(data.levels, data.pile, data.size, data.drops)
		floor.cash = data.cash
		floor.floor = if data.repaired then 2 else 1
		floor.coinBoost, floor.luck = generator:coinBoost(), generator:luck()
		trip:ride(data.at)
		trip:open(data.highest)
	end
	return {
		floor = floor,
		generator = generator,
		trip = trip,
		pending = if data then data.pending else false,
	}
end

function Saves.snapshot(state: typeof(Saves.new())): Data
	local floor, generator = state.floor, state.generator
	local levels, bulbs = {}, {}
	for _, u in Balance.upgrades do
		levels[u.key] = floor:level(u.key)
	end
	for _, u in Balance.floorTwo.upgrades do
		levels[u.key] = generator:level(u.key)
	end
	for _, b in Balance.floorTwo.bulbs do
		bulbs[b.key] = generator:count(b.key)
	end
	local pile, size, drops = floor:pile()
	local pending = state.pending or floor.riding
	return {
		cash = floor.cash,
		pile = pile,
		size = size,
		drops = drops,
		levels = levels,
		bulbs = bulbs,
		at = if pending then 1 else state.trip.at,
		highest = state.trip.highest,
		repaired = floor.floor == 2 and not pending,
		pending = pending,
	}
end

return Saves
