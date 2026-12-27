-- The luck rule: checked from the rarest kind down, and luck divides each kind's "1 in" number.
local Luck = require("../src/shared/Luck")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end
-- From common to rarest. The first takes what is left.
local kinds = { 1, 4, 100, 1000 }

local plain = Luck.chances(kinds, 1)
assert(near(plain[4], 1 / 1000), "the rarest is not checked first")
assert(near(plain[3], (1 - 1 / 1000) / 100), "the next one does not get the rest")
local lucky = Luck.chances(kinds, 10)
assert(near(lucky[4], 1 / 100), "luck does not divide the rarest kind's number")

for _, luck in { 1, 3, 50, 1e6 } do
	local total = 0
	for index, chance in Luck.chances(kinds, luck) do
		total += chance
		assert(chance > 0, `kind {index} cannot be found at luck {luck}`)
	end
	assert(near(total, 1), `the chances do not add up at luck {luck}`)
	assert(Luck.chances(kinds, luck)[4] <= 0.5, "one kind takes more than half")
end

for chance, text in
	{
		[1 / 4.6] = "1/5",
		[1 / 119.6] = "1/120",
		[1 / 8000] = "1/8K",
		[1 / 1234] = "1/1.2K",
		[1 / 15873] = "1/16K",
		[1 / 500000] = "1/500K",
		[1 / 999999] = "1/1M",
		[1 / 1.5e9] = "1/1.5B",
		[1 / 1e12] = "1/1T",
	}
do
	assert(Luck.odds(chance) == text, `{Luck.odds(chance)} instead of {text}`)
end
print("luck ok")
