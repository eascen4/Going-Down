-- Buying the restocker's upgrades with tokens. Knows nothing about Studio.
local Perks = require("./Perks")
local Saves = require("./Saves")

local Shop = {}

function Shop.level(run: Saves.Run, key: string): number
	return Perks.level(run.bought, key)
end

-- Buys the next level, if the player saw the right one and has the tokens. It counts at once.
function Shop.buy(state: typeof(Saves.new()), key: string, shownLevel: number): boolean
	local run, item = state.run, Perks.item(key)
	local level = Shop.level(run, key)
	local cost = item and item.costs[level]
	if run.wins == 0 or not cost or shownLevel ~= level or run.tokens < cost then
		return false
	end
	local had = table.clone(run.bought)
	run.tokens -= cost
	run.bought[key] = level + 1
	Perks.start(state, run.bought, had)
	Saves.share(state)
	return true
end

return Shop
