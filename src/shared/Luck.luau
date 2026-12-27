-- The luck rule for everything found by chance: bulbs and badges. Knows nothing about Studio.
local Luck = {}

-- No kind takes more than this share of what gets to it, so great luck can't hide the common ones.
local MOST = 0.5

-- `oneIn` runs from common to rarest: 8 means 1 in 8 before luck. Each find is checked against the
-- rarest kind first, and luck divides its number. The first kind takes what is left, so its own
-- number is never used. Returns each kind's true share of the finds.
function Luck.chances(oneIn: { number }, luck: number): { number }
	local chances: { number } = table.create(#oneIn, 0)
	local left = 1
	for index = #oneIn, 2, -1 do
		chances[index] = left * math.min(luck / oneIn[index], MOST)
		left -= chances[index]
	end
	chances[1] = left
	return chances
end

-- A chance as short text such as "1/120" or "1/500K", kept to two digits so it is easy to read.
function Luck.odds(chance: number): string
	local exact = 1 / chance
	local step = 10 ^ math.max(math.floor(math.log10(exact)) - 1, 0)
	local number = math.round(exact / step) * step
	if number >= 1e12 then
		return `1/{number / 1e12}T`
	elseif number >= 1e9 then
		return `1/{number / 1e9}B`
	elseif number >= 1e6 then
		return `1/{number / 1e6}M`
	elseif number >= 1000 then
		return `1/{number / 1000}K`
	end
	return `1/{number}`
end

return Luck
