-- What the restocker's upgrades do: which levels a player owns, and the head starts of a new run. They
-- are bought with tokens in Shop and outlast every run. Knows nothing about Studio.
local Balance = require("./Balance")
local FloorOne = require("./FloorOne")
local FloorTwo = require("./FloorTwo")

local Perks = {}

export type Owned = { [string]: number }

local items: { [string]: Balance.Perk } = {}
for _, item in Balance.restocker.items do
	items[item.key] = item
end

function Perks.item(key: string): Balance.Perk?
	return items[key]
end

-- Level 1 is not having it.
function Perks.level(owned: Owned, key: string): number
	return owned[key] or 1
end

function Perks.value(owned: Owned, key: string): number
	return items[key].values[Perks.level(owned, key)]
end

-- Seconds on both sides of a board's upgrade arrow, rounded for the sign.
function Perks.boardValue(key: string, value: number, boost: (string) -> number): number
	if key == "crank" or key == "rolls" then
		local pace = boost(if key == "crank" then "shopBulbs" else "shopRolls")
		return math.round(value / pace * 100) / 100
	end
	return value
end

-- Whether a save may say this.
function Perks.valid(owned: any): boolean
	if type(owned) ~= "table" then
		return false
	end
	for key, level in owned do
		local item = items[key]
		if
			not item
			or type(level) ~= "number"
			or level % 1 ~= 0
			or level < 2
			or level > #item.values
		then
			return false
		end
	end
	return true
end

-- What a player starts a run with. After buying a level, `had` is what they had of it before.
function Perks.start(
	state: {
		floor: typeof(FloorOne.new(Balance, math.random)),
		generator: typeof(FloorTwo.new(Balance.floorTwo, math.random)),
	},
	owned: Owned,
	had: Owned
)
	state.floor.cash += Perks.value(owned, "startCoins") - Perks.value(had, "startCoins")
	state.floor:raise(Perks.value(owned, "startOne"))
	state.generator:raise(Perks.value(owned, "startTwo"))
end

return Perks
