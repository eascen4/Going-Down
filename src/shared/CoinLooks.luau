-- Which coin model to show. Knows nothing about Studio.
-- Coin value shows as a taller stack, one disc for each level; a golden coin is one big disc.
-- A coin that others joined grows taller and wider, up to a limit.
local CoinLooks = {}

-- A heap update can cross its pickup request. Only a refusal puts it back.
function CoinLooks.showDrop(pending: boolean, refused: boolean): boolean
	return not pending or refused
end

function CoinLooks.pick(stack: number, golden: boolean, drops: number): (string, number)
	local joined = math.min(math.log(drops, 2), 5)
	local discs = (if golden then 1 else stack) + math.floor(joined)
	local size = 1 + 0.16 * joined
	if golden then
		return if discs == 1 then "GoldenCoin" else `GoldenStack{discs}`, size
	elseif discs == 1 then
		return "Coin", size
	end
	return if discs <= 4 then `Stack{discs}` else `Heap{discs}`, size
end

return CoinLooks
