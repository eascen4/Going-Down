-- Every cost, size and timing on floor one. Check changes with tests/pacing.test.luau.
-- An upgrade's first value is what you start with; each cost buys the next value.
export type Upgrade = {
	key: string,
	name: string,
	values: { number },
	costs: { number },
}

-- In reading order across the two boards.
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

-- The other floors are straight above and below, so being beside something also means being at
-- its height. From the floor to the ceiling, in studs.
local function onFloorOne(y: number): boolean
	return y >= 0 and y <= 14
end

local function inBoardRange(x: number, y: number, z: number): boolean
	-- Interior walls, including the recessed restocking area. Coins land in a smaller area.
	local right = if z >= -18 and z <= -8 then 18 else 15
	return x >= -15 and x <= right and onFloorOne(y) and z >= -20 and z <= 20
end

return table.freeze({
	saves = { interval = 30, lease = 120, attempts = 4, retry = 2 },
	upgrades = upgrades,
	boards = {
		{ name = "Collection", items = { upgrades[1], upgrades[2], upgrades[3] } },
		{ name = "Coin value", items = { upgrades[4], upgrades[5] } },
	},
	inBoardRange = inBoardRange,
	onFloorOne = onFloorOne,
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

	repairDistance = 5,
	-- How much farther than the reach the server accepts, to allow for lag.
	pickupSlack = 8,

	-- The opening, in seconds after the loading screen has turned black and starts to clear.
	opening = {
		doorsOpen = 1.2,
		-- Two tries, then dragged open.
		doorsOpenSeconds = 3.2,
		lampsDie = 7,
		lampGap = 0.45,
		deskDies = 8.9,
		doorsClose = 9.5,
		doorsCloseSeconds = 1.4,
		drop = 11,
		worse = 12,
		bump = 13,
		jam = 14.2,
		-- In the dark the view moves down to floor one's car, whose lamps then need time to light.
		arrive = 14.8,
		weakLight = 15.9,
		reopen = 16.5,
		-- The vending machine starts; its first coins fall firstShakeSeconds later.
		machine = 18.2,
		-- How long the server waits for a device to report that its opening is playing.
		reportLimit = 30,
	},

	-- The floors in the Teleport menu, and where you land: just outside the elevator, facing the room.
	floors = {
		{
			name = "Floor One",
			picture = "",
			arrive = { x = 0, y = 3, z = 15 },
		},
		{
			name = "Floor Two",
			picture = "",
			arrive = { x = 0, y = -37, z = 15 },
		},
	},

	-- Fast travel, in seconds after choosing a floor: the brass doors slide shut, stay shut and open.
	travel = {
		close = 0.35,
		ding = 0.5,
		shut = 0.3,
		open = 0.35,
		-- How long after floor two opens the Teleport button appears for the first time.
		buttonDelay = 3,
		-- The doors open again if the server has not answered by now.
		answerLimit = 5,
		-- The camera lands this close behind the player, then eases back to their own zoom as they
		-- walk into the room, or gives up waiting after some seconds.
		landingZoom = 5.8,
		landingSeconds = 8,
		-- The inside of an elevator car, the same on every floor. Walking in opens the menu.
		car = { halfX = 4, front = 21.5, back = 30 },
	},

	-- The generator room, straight below floor one. The odds and boosts are a first try.
	floorTwo = {
		-- Where cranking counts: the marked line around the generator, at the player's middle.
		zone = { x = 0, y = -37, z = -3, halfX = 10.5, halfZ = 8, corner = 5 },
		-- Inside the walls, from the floor to the ceiling. The board sells anywhere in here.
		room = { halfX = 18, back = -26, front = 20, bottom = -40, top = -20 },
		firstFindSeconds = 3,
		-- The board, paid with floor one's coins.
		upgradeBoard = "Generator",
		upgrades = {
			{
				-- Seconds between bulbs.
				key = "crank",
				name = "Faster crank",
				values = { 4, 3, 2.2, 1.6 },
				costs = { 3000, 16000, 70000 },
			},
			{
				-- Multiplies luck, for bulbs only.
				key = "rare",
				name = "Rarer bulbs",
				values = { 1, 1.5, 2.25, 3.5 },
				costs = { 5000, 25000, 110000 },
			},
			{
				-- How many come out at once.
				key = "more",
				name = "More bulbs",
				values = { 1, 2, 3, 4 },
				costs = { 9000, 45000, 180000 },
			},
		} :: { Upgrade },
		-- From common to rarest. Weights are shares of the finds before luck; value and luck are
		-- what each one adds, so 0.03 is 3%. After `limit` of a kind, more add nothing, so
		-- the room is finished after a visit instead of paying forever.
		bulbs = {
			{
				key = "service",
				name = "Service bulb",
				limit = 25,
				weight = 55,
				value = 0.03,
				luck = 0.01,
			},
			{
				key = "frosted",
				name = "Frosted bulb",
				limit = 20,
				weight = 25,
				value = 0.05,
				luck = 0.02,
			},
			{
				key = "switchboard",
				name = "Switchboard bulb",
				limit = 15,
				weight = 12,
				value = 0.1,
				luck = 0.04,
			},
			{ key = "moth", name = "Moth bulb", limit = 10, weight = 5, value = 0.25, luck = 0.1 },
			{
				key = "guard",
				name = "Guard's bulb",
				limit = 5,
				weight = 2,
				value = 0.6,
				luck = 0.25,
			},
			{
				key = "window",
				name = "Window bulb",
				limit = 3,
				weight = 0.5,
				value = 2,
				luck = 0.75,
			},
		},
	},

	-- Reaching floor two for the first time, in seconds after the ride: the bell, the doors sliding
	-- open on the dark, a look at it, and the step back into the body.
	arrival = {
		bell = 0.3,
		doors = 0.8,
		doorsSeconds = 1.8,
		stepBack = 3.6,
		stepBackSeconds = 1.4,
	},

	-- Seconds from successful payment, including the repair and the ride.
	rideSeconds = 11,
	repair = {
		hold = 1,
		holdTolerance = 0.12,
		workPeriod = 0.72,
		shake = 3,
		joltSeconds = 0.48,
		stand = 3.25,
		upright = 4.32,
		ding = 4.45,
		firstPerson = 5,
		descent = 7,
		brakeSeconds = 0.75,
	},
})
