-- Which coin model shows for a coin's value, whether it is golden, and how many coins joined it.
local Balance = require("../src/shared/Balance")
local CoinLooks = require("../src/shared/CoinLooks")

assert(CoinLooks.showDrop(false, false), "ordinary heap hidden")
assert(not CoinLooks.showDrop(true, false), "a growing heap can be picked up twice")
assert(CoinLooks.showDrop(true, true), "a refusal did not return the heap")

-- The models that exist.
local made = { Coin = true, GoldenCoin = true }
for discs = 2, 9 do
	made[if discs <= 4 then `Stack{discs}` else `Heap{discs}`] = true
	made[`GoldenStack{discs}`] = if discs <= 6 then true else nil
end

local function look(stack: number, golden: boolean, drops: number): (string, number)
	return CoinLooks.pick(stack, golden, drops)
end

assert(look(1, false, 1) == "Coin", "wrong model for a Coin")
assert(look(1, true, 1) == "GoldenCoin", "wrong model for a GoldenCoin")
assert(look(4, true, 1) == "GoldenCoin", "a golden coin is one big coin, whatever its value")
assert(look(3, false, 1) == "Stack3", "wrong model for a Stack3")
assert(look(2, false, 2) == "Stack3", "a coin that another joined is one disc taller")
assert(look(4, false, 2) == "Heap5", "wrong model for a Heap5")
assert(look(1, true, 4) == "GoldenStack3", "wrong model for a GoldenStack3")

local levels = 0
for _, upgrade in Balance.upgrades do
	levels = if upgrade.key == "value" then #upgrade.values else levels
end
assert(levels > 0, "no coin value upgrade")
for stack = 1, levels do
	for _, golden in { false, true } do
		local before = 0
		for _, drops in { 1, 2, 3, 4, 7, 8, 16, 31, 32, 1000, 1000000 } do
			local name, size = look(stack, golden, drops)
			assert(made[name], `no model called {name}`)
			assert(size >= before, "a heap shrank as it grew")
			before = size
		end
		local _, single = look(stack, golden, 1)
		assert(single == 1, "a single coin keeps its own size")
		assert(before == 1.8, "a heap stops growing at the same size as before")
	end
end
print("coin looks: ok")
