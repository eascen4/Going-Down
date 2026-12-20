-- Every cost, size and timing on floor one. Check changes with tests/pacing.test.luau.
-- An upgrade's first value is what you start with; each cost buys the next value.
export type Upgrade = {
	key: string,
	name: string,
	values: { number },
	costs: { number },
}

-- In panel order, from the machine to the elevator.
local upgrades: { Upgrade } = {
	{
		key = "coins",
		name = "More coins",
		values = { 2, 4, 6, 9, 13 },
		costs = { 20, 50, 130, 300 },
	},
	{
		key = "speed",
		name = "Faster shakes",
		values = { 3, 2.3, 1.7, 1.2 },
		costs = { 25, 75, 190 },
	},
	{
		key = "reach",
		name = "Wider reach",
		values = { 4.5, 6.5, 8.5, 11 },
		costs = { 30, 80, 200 },
	},
	{
		key = "value",
		name = "Coin value",
		values = { 1, 2, 3, 4 },
		costs = { 50, 140, 350 },
	},
	{
		key = "golden",
		name = "Golden coins",
		-- The share of coins that land golden.
		values = { 0, 0.05, 0.1, 0.15 },
		costs = { 160, 320, 600 },
	},
}

return table.freeze({
	upgrades = upgrades,
	repairCost = 2000,
	goldenTimes = 10,

	firstShakeSeconds = 1.5,
	-- The machine rattles for this long before the coins fly out.
	rattleSeconds = 0.35,
	coinFlightSeconds = 0.55,
	-- The machine stops dropping at this many, so an idle game can't fill up.
	maxOnFloor = 110,

	-- How far coins fly from the machine, for each level of more coins.
	spread = { 15, 19, 24, 29, 34 },
	-- The open floor, in studs. Coins never land outside it.
	mouth = { x = 0, z = -15.5 },
	floor = { left = -12.5, right = 12, back = -14, front = 17 },

	-- Short enough that only the panel you stand at offers to sell. Roblox otherwise picks
	-- the prompt the camera faces, which can be the neighbour.
	buyDistance = 5,
	-- How much farther than the reach the server accepts, to allow for lag.
	pickupSlack = 8,

	-- For step 3, the elevator ride.
	rideSeconds = 6,
})
