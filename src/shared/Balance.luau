-- Every cost, size and timing on floor one. Check changes with tests/pacing.test.luau.
-- An upgrade's first value is what you start with; each cost buys the next value.
export type Upgrade = {
	key: string,
	name: string,
	values: { number },
	costs: { number },
}

-- Something the restocker sells for tokens. `text` says what one level does.
export type Perk = Upgrade & { text: string }
-- Something a person in the lobby says, once the player has won this often.
export type Line = { wins: number, text: string }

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
		-- The share of coins that land golden, before the luck from bulbs.
		values = { 0, 0.02, 0.04, 0.06 },
		costs = { 120, 240, 400 },
	},
}

-- The other floors are straight above and below, so being beside something also means being at
-- its height. From the floor to the ceiling, in studs.
local function onFloorOne(y: number): boolean
	return y >= 0 and y <= 16
end

local function inBoardRange(x: number, y: number, z: number): boolean
	-- Interior walls, including the recessed restocking area. Coins land in a smaller area.
	local right = if z >= -28 and z <= -18 then 22 else 19
	return x >= -19 and x <= right and onFloorOne(y) and z >= -30 and z <= 20
end

-- What the restocker sells, in the order of his window. The first value is not having it. All of it,
-- amounts and prices, is a stand-in until the balancing.
local perks: { Perk } = {
	{
		key = "shopCoins",
		name = "Double Coins",
		text = "Coins are worth 2× more per level",
		values = { 1, 2, 4, 8 },
		costs = { 2, 5, 12 },
	},
	{
		key = "shopKeys",
		name = "Double Keys",
		text = "Luggage gives 2× more keys per level",
		values = { 1, 2, 4, 8 },
		costs = { 3, 7, 15 },
	},
	{
		key = "shopGhost",
		name = "Faster Ghost",
		text = "It sweeps 50% faster per level",
		values = { 1, 1.5, 2, 2.5 },
		costs = { 2, 4, 8 },
	},
	{
		key = "shopBulbs",
		name = "Faster Bulbs",
		text = "The generator makes bulbs 50% faster per level",
		values = { 1, 1.5, 2, 2.5 },
		costs = { 2, 4, 8 },
	},
	{
		key = "shopRolls",
		name = "Faster Rolls",
		text = "Badges roll 50% faster per level",
		values = { 1, 1.5, 2, 2.5 },
		costs = { 4, 8, 16 },
	},
	{
		key = "startCoins",
		name = "Starting Coins",
		text = "Start every run with coins: 500, 2,000, then 10,000",
		values = { 0, 500, 2000, 10000 },
		costs = { 1, 3, 6 },
	},
	{
		-- The value is the level every upgrade on that floor starts at.
		key = "startOne",
		name = "Floor One Kit",
		text = "Every floor one upgrade starts a level higher",
		values = { 1, 2, 3 },
		costs = { 2, 5 },
	},
	{
		key = "startTwo",
		name = "Floor Two Kit",
		text = "Every floor two upgrade starts a level higher",
		values = { 1, 2, 3 },
		costs = { 5, 10 },
	},
}

return table.freeze({
	-- `mostCoins` is the most heaps a floor ever held. Never lower it: older saves would be refused.
	saves = { interval = 30, lease = 120, attempts = 4, retry = 2, mostCoins = 110 },
	-- The background music of layer one: one piece per floor, looping. Later layers get one for all their
	-- floors. Times in seconds. What decides from these is Tune.luau.
	music = {
		-- How loud next to the other sounds: as loud as the first music, whose volume the user approved.
		volume = 0.56,
		-- After the doors open or a scene ends, only the room is heard for this long.
		wait = 3,
		fadeIn = 1.5,
		fadeOut = 1.65,
		-- What is left of it once the player is on another floor: Teleport's ride takes only a second.
		leave = 0.5,
		-- Where a second piano answers once the ghost sweeps. Its recording runs in step with the piece.
		ghostFloor = 1,
		-- Quieter while a badge is rolled.
		rolling = { level = 0.35, down = 0.22, up = 1.1 },
		-- How long each piece is, and where in it a visit can start.
		floors = {
			{ seconds = 169, starts = { 0, 26, 78, 143 } },
			{ seconds = 179.4, starts = { 0, 27.6, 82.8, 151.8 } },
			{ seconds = 169, starts = { 0, 26, 78, 143 } },
			{ seconds = 169, starts = { 0, 26, 78, 143 } },
		},
	},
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
	maxOnFloor = 90,

	-- How far coins fly from the machine, for each level of more coins.
	spread = { 13, 16.5, 20.5, 25, 29 },
	mouth = { x = 0, z = -25.5 },
	-- Where coins may land, in studs: in front of the machine, not all over the room.
	floor = { left = -12, right = 12, back = -24, front = 1.3 },

	repairDistance = 5,
	-- How much farther than the reach the server accepts, to allow for lag.
	pickupSlack = 8,

	-- The opening is a film (client/shots/Opening), in seconds after the loading screen has turned black
	-- and starts to clear. Only what the server has to know stands here.
	opening = {
		-- The vending machine starts; its first coins fall firstShakeSeconds later, as in the film.
		machine = 18.4,
		-- How long the server waits for a device to report that its opening is playing.
		reportLimit = 30,
	},

	-- The floors in the Teleport menu, and where you land: just outside the elevator, facing the room.
	floors = {
		{
			name = "Floor One",
			picture = "rbxassetid://77421871300719",
			arrive = { x = 0, y = 3, z = 15 },
		},
		{
			name = "Floor Two",
			picture = "rbxassetid://125928776341444",
			arrive = { x = 0, y = -37, z = 15 },
		},
		{
			name = "Floor Three",
			picture = "rbxassetid://71423522004655",
			arrive = { x = 0, y = -77, z = 15 },
		},
		{
			name = "Floor Four",
			picture = "rbxassetid://101029970604842",
			arrive = { x = 0, y = -117, z = 15 },
		},
		{
			-- The Night Guard's arena: nobody says who is there.
			name = "? ? ?",
			picture = "",
			arrive = { x = 0, y = -296.8, z = 35.7 },
		},
	},

	-- Straight above floor one. Open from the first win on; its number is 0.
	lobby = {
		name = "Lobby",
		picture = "rbxassetid://135305419482950",
		arrive = { x = 0, y = 43, z = 15 },
	},
	-- The very first view of the game again after a win, in seconds: still white, the white fades until
	-- `clear`, a ding, the elevator doors open on the lobby, and the view steps back.
	newRun = {
		white = 1.1,
		clear = 2.5,
		ding = 2.6,
		open = 3,
		opened = 4.7,
		seconds = 6.1,
	},
	-- How far players can zoom out, everywhere.
	farthestZoom = 26,

	-- The restocker in his corner of the lobby, facing the middle of the room.
	restocker = {
		at = { x = -13.5, z = -17.5 },
		-- How close opens his window, and how far closes it again.
		near = 7,
		far = 10,
		items = perks,
	},
	-- What the people in the lobby say, in order. Each line is said once.
	lines = {
		restocker = {
			{ wins = 1, text = "Oh, hi. First day? I don't think we've met." },
		},
	} :: { [string]: { Line } },
	-- Seconds the view takes to reach whoever talks, and how long the line stays once it is written out.
	talk = { reach = 0.6, letter = 0.04, stay = 1.8 },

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
		zone = { x = 0, y = -37, z = -9, halfX = 10.5, halfZ = 8, corner = 5 },
		-- Inside the walls, from the floor to the ceiling. The board sells anywhere in here.
		room = { halfX = 22.5, back = -38, front = 20, bottom = -40, top = -18 },
		firstFindSeconds = 3,
		-- Repairing the elevator again, to go one deeper. Paid with floor one's coins.
		repairCost = 60000,
		-- The board, paid with floor one's coins.
		upgradeBoard = "Generator",
		upgrades = {
			{
				-- Seconds between bulbs.
				key = "crank",
				name = "Faster crank",
				values = { 4, 3, 2.2, 1.6 },
				costs = { 2500, 8000, 22000 },
			},
			{
				-- Multiplies luck, for bulbs only.
				key = "rare",
				name = "Rarer bulbs",
				values = { 1, 1.5, 2.25, 3.5 },
				costs = { 4000, 12000, 30000 },
			},
			{
				-- How many come out at once.
				key = "more",
				name = "More bulbs",
				values = { 1, 2, 3, 4 },
				costs = { 7000, 18000, 45000 },
			},
		} :: { Upgrade },
		-- From common to rarest. `oneIn` is the odds before luck, used as Luck.luau describes; value
		-- and luck are what each one adds, so 0.03 is 3%. After `limit` of a kind, more add
		-- nothing. The Window bulb is meant to wait for the luck of the next layer.
		bulbs = {
			{
				key = "service",
				name = "Service bulb",
				limit = 25,
				oneIn = 1,
				value = 0.03,
				luck = 0.01,
			},
			{
				key = "frosted",
				name = "Frosted bulb",
				limit = 20,
				oneIn = 4,
				value = 0.05,
				luck = 0.02,
			},
			{
				key = "switchboard",
				name = "Switchboard bulb",
				limit = 15,
				oneIn = 8,
				value = 0.1,
				luck = 0.04,
			},
			{ key = "moth", name = "Moth bulb", limit = 10, oneIn = 120, value = 0.25, luck = 0.1 },
			{
				key = "guard",
				name = "Guard's bulb",
				limit = 5,
				oneIn = 8000,
				value = 0.6,
				luck = 0.25,
			},
			{
				key = "window",
				name = "Window bulb",
				limit = 3,
				oneIn = 500000,
				value = 2,
				luck = 0.75,
			},
		},
	},

	-- The lost luggage, straight below floor two. Positions are the player's middle.
	floorThree = {
		room = { halfX = 23.5, back = -34, front = 20, bottom = -80, top = -64 },
		-- Where cases come to rest: the middle of the room, no wider than before the room grew, so
		-- a swing still reaches as many.
		floor = { left = -15, right = 16, back = -25, front = 9 },
		-- The bottom of the chute, kept clear, and where cases come out of the wall.
		chute = { left = 15, back = -16, front = -6 },
		chuteTop = { x = 25.5, y = -75, z = -11 },
		chuteEnd = { x = 18, y = -79.3, z = -11 },
		trunk = { x = -12, z = -20, turn = 0.35 },
		-- How far apart cases try to land.
		spacing = 4.5,
		-- Half a case, so touching one with the circle is enough.
		caseSize = 0.8,
		-- The circle's radius, in studs. No upgrade changes it.
		circle = 6,
		swingSeconds = 0.6,
		-- From the start of a swing until the wrench lands.
		windUp = 0.2,
		slideSeconds = 1.3,
		-- Cases come down together: seconds between drops, between the cases of one drop, and how
		-- far apart those land.
		caseSeconds = 2.5,
		dropGap = 0.18,
		bunch = 3.2,
		startCases = 14,
		-- How much each kind takes, and pays in keys.
		kinds = {
			case = { tough = 5, keys = 2 },
			big = { tough = 20, keys = 10 },
			golden = { tough = 5, keys = 20 },
			trunk = { tough = 100, keys = 70 },
		} :: { [string]: { tough: number, keys: number } },
		-- One new case in five is a big suitcase, from the start.
		bigShare = 0.2,
		bigSize = 1.5,
		-- Both start once the first trunk has burst.
		-- Times luck, which is about 3 by then.
		goldenShare = 0.017,
		goldenMost = 0.5,
		trunkSeconds = 25,
		-- Models in ReplicatedStorage.Luggage. About two in three are ordinary suitcases.
		suitcases = {
			"SuitcaseTan",
			"SuitcaseGreen",
			"SuitcaseRed",
			"SuitcaseHoney",
			"SuitcaseBrown",
		},
		bags = { "HatBox", "DoctorsBag", "ViolinCase", "CarpetBag" },
		bagShare = 1 / 3,
		-- The most cases on the floor, not counting trunks, for each level of More luggage.
		limits = { 16, 20, 27, 36 },
		-- What the gate, and the sweeper behind it, cost.
		gateCost = 4000,
		gateDistance = 7,
		upgradeBoard = "Lost Luggage",
		upgrades = {
			{
				-- Damage to everything in the circle.
				key = "swing",
				name = "Harder swing",
				values = { 1, 2, 3, 5 },
				costs = { 25, 150, 700 },
			},
			{
				-- Multiplies what every case pays, rounded to whole keys.
				key = "worth",
				name = "More keys",
				values = { 1, 1.5, 2.5, 4 },
				costs = { 45, 220, 900 },
			},
			{
				-- Cases in one drop.
				key = "luggage",
				name = "More luggage",
				values = { 1, 2, 3, 4 },
				costs = { 35, 120, 500 },
			},
		} :: { Upgrade },
	},

	-- The badge machine, straight below floor three. Positions are the player's middle.
	floorFour = {
		room = { halfX = 23, back = -29, front = 20, bottom = -120, top = -100 },
		-- The round plate on top of the steps, where rolling counts.
		plate = { x = 0, y = -115.2, z = -17.5, radius = 3.6 },
		-- Coins. Cheap, so Auto can stay on: about what the sweeper brings in at the fastest rolls.
		rollCost = 250,
		-- For each different badge ever found.
		luckPerKind = 0.02,
		-- How long after the gate scene the elevator comes back by itself.
		elevatorSeconds = 4,
		upgradeBoard = "Badge Machine",
		-- Paid in keys.
		upgrades = {
			{
				-- Multiplies luck, for badges only.
				key = "badgeLuck",
				name = "Badge luck",
				values = { 1, 1.5, 2, 2.75, 3.5 },
				costs = { 600, 2000, 5000, 12000 },
			},
			{
				-- Seconds a roll takes.
				key = "rolls",
				name = "Faster rolls",
				values = { 2.5, 2, 1.5, 1.1, 0.8 },
				costs = { 500, 1500, 4000, 9000 },
			},
		} :: { Upgrade },
		-- From common to rarest, with the odds before luck, used as Luck.luau describes. The others
		-- multiply while the badge is worn. The fifth or so is where most players are when they
		-- reach the Night Guard; the last ones need the luck of many layers.
		badges = {
			{
				key = "trainee",
				name = "Trainee",
				oneIn = 1,
				luck = 1.05,
				coins = 1.1,
				keys = 1,
			},
			{
				key = "porter",
				name = "Porter",
				oneIn = 4,
				luck = 1.1,
				coins = 1,
				keys = 1.25,
			},
			{
				key = "sweeper",
				name = "Sweeper",
				oneIn = 12,
				luck = 1.15,
				coins = 1.25,
				keys = 1,
			},
			{
				key = "bellhop",
				name = "Bellhop",
				oneIn = 60,
				luck = 1.2,
				coins = 1,
				keys = 1.6,
			},
			{
				key = "housekeeper",
				name = "Housekeeper",
				oneIn = 400,
				luck = 1.3,
				coins = 1.6,
				keys = 1,
			},
			{
				key = "luggageHandler",
				name = "Luggage Handler",
				oneIn = 8000,
				luck = 1.4,
				coins = 1,
				keys = 2.2,
			},
			{
				key = "doorman",
				name = "Doorman",
				oneIn = 30000,
				luck = 1.5,
				coins = 2,
				keys = 1,
			},
			{
				key = "phoneOperator",
				name = "Phone Operator",
				oneIn = 100000,
				luck = 1.6,
				coins = 1,
				keys = 2.8,
			},
			{
				key = "headPorter",
				name = "Head Porter",
				oneIn = 400000,
				luck = 1.8,
				coins = 2.5,
				keys = 2.5,
			},
			{
				key = "nightManager",
				name = "Night Manager",
				oneIn = 1.5e6,
				luck = 2,
				coins = 3,
				keys = 3,
			},
			{
				key = "nightPorter",
				name = "Night Porter",
				oneIn = 5e6,
				luck = 2.3,
				coins = 3.5,
				keys = 3.5,
			},
			{
				key = "lampLighter",
				name = "Lamp Lighter",
				oneIn = 2e7,
				luck = 2.6,
				coins = 4,
				keys = 4,
			},
			{
				key = "keyKeeper",
				name = "Key Keeper",
				oneIn = 7.5e7,
				luck = 3,
				coins = 4,
				keys = 7,
			},
			{
				key = "floor13Porter",
				name = "Floor 13 Porter",
				oneIn = 2.5e8,
				luck = 3.5,
				coins = 6,
				keys = 6,
			},
			{
				key = "nobodysBellhop",
				name = "Nobody's Bellhop",
				oneIn = 1e9,
				luck = 4,
				coins = 8,
				keys = 8,
			},
			{
				key = "roomZero",
				name = "Room Zero",
				oneIn = 4e9,
				luck = 5,
				coins = 11,
				keys = 11,
			},
			{
				key = "wrongFloor",
				name = "Wrong Floor",
				oneIn = 1.5e10,
				luck = 6,
				coins = 15,
				keys = 15,
			},
			{
				key = "notOnFile",
				name = "Not On File",
				oneIn = 5e10,
				luck = 8,
				coins = 20,
				keys = 20,
			},
			{
				key = "neverClockedOut",
				name = "Never Clocked Out",
				oneIn = 2e11,
				luck = 10,
				coins = 30,
				keys = 30,
			},
			{
				key = "stillHere",
				name = "Still Here",
				oneIn = 1e12,
				luck = 15,
				coins = 50,
				keys = 50,
			},
		},
	},

	-- The sweeper on floor one. `load` and the speeds set its income: about a third of sweeping by hand.
	sweeper = {
		grate = { x = -11, z = 4 },
		-- Where its feet may go.
		room = { left = -17, right = 17, back = -24, front = 17.5 },
		walkSpeed = 5,
		pushSpeed = 3.3,
		-- How far in front of its feet the pile is, and how wide the broom gathers.
		ahead = 2.8,
		width = 2.6,
		-- The size of the patch of coins it aims for.
		patch = 5,
		-- The most coins in one trip, and from one heap.
		load = 46,
		bite = 12,
		pourSeconds = 1.6,
		restSeconds = 1.5,
		-- How close a player must walk to take the pile by hand, and the server's allowance for lag.
		grab = 3,
		grabSlack = 5,
		-- While the player is away it earns for this many seconds at most, once they have been gone
		-- a minute. It sweeps up to this many coins a second, measured in tests/away.test.luau.
		away = { most = 7200, least = 60, coinsASecond = 3.9 },
	},

	-- The gate opening is a film as well (client/shots/Gate). In seconds from the payment: the film,
	-- half a second in the dark while everything goes back, and the light returning.
	gate = {
		seconds = 36.2,
		-- Where the player stands afterwards, in front of the gate.
		stand = { x = 0, y = -77, z = -28.5 },
	},

	-- The repairs are films (client/shots/RepairFirst and RepairLater). Seconds from the payment until
	-- the next floor, which are the films' own, so these can't change without them.
	rideSeconds = 11,
	repair = {
		hold = 1,
		holdTolerance = 0.12,
	},
	-- The second repair is a quick refit in about five seconds.
	laterRepair = { rideSeconds = 5 },
	-- A repair on a floor that was repaired in an earlier run has no film. In seconds from the payment: a
	-- clunk, a ding, the Teleport menu's doors start to shut, and behind them the player moves.
	quickRide = { clunk = 0, ding = 0.3, close = 0.4, move = 0.95 },
	-- The gate in a later run: it clicks open, and this long after that the elevator is ready.
	quickGate = 0.9,
	-- When the film's last picture on the next floor comes, in seconds after the ride, and how long the
	-- step back into the normal view takes from there.
	arrival = { stepBack = 3.6, stepBackSeconds = 1.4 },
	laterArrival = { stepBack = 1.7, stepBackSeconds = 1 },

	-- Beating him and starting over. The tokens are stand-ins until the balancing.
	restart = {
		-- His place in the list of floors. It has no elevator to walk into, and isn't saved.
		floor = 5,
		-- How many different badges open the way down to him.
		badges = 5,
		-- What the first win pays, and every later one.
		firstTokens = 3,
		tokens = 5,
		-- Seconds into his ending when the clock strikes 6:00 and the win counts. The moment is set by
		-- the film (client/EndingShot).
		strike = 3.6,
	},

	-- The Night Guard's fight. Distances in studs from the middle of the arena, times in seconds.
	-- The arena sits far below the other floors.
	nightGuard = {
		center = { x = 0, y = -300, z = 0 },
		-- The player stays inside this circle; he glides around outside it.
		arena = 42,
		ring = 64,
		hearts = 3,
		-- After losing a heart, nothing can hurt you for this long.
		mercySeconds = 2.5,
		-- How long the light must rest on you before it counts, which also covers lag.
		seenSeconds = 0.22,
		seenSample = 0.1,
		-- Both sides of the body, this far apart, must be lit.
		bodyHalf = 0.9,

		-- Seconds of work in each step, and how near the punch clock you must be.
		-- The last step is longer: the punch clock is always beside you there, so there is little waiting.
		workSeconds = { 13.5, 13.5, 24 },
		workDistance = 7,
		-- The shares of the repair where the next step starts, and where you win.
		marks = { 1 / 3, 2 / 3, 1 },

		-- His entrance, a scene from Blender with one recording, so these can't change without them.
		-- The waltz starts with the last shot.
		enter = { seconds = 25, waltz = 21.4 },
		-- How long the end stays on screen before the next try. The ending is a scene from Blender, so
		-- it can't change without it.
		lostSeconds = 3,
		wonSeconds = 43,
		-- After the ending the night runs backwards. The big hand jumps back one minute at each jerk; from
		-- `run` on, both hands turn faster and faster, to ten o'clock at `white`, when all is light.
		back = { jerks = { 1.2, 2.2 }, run = 3, white = 6, minutes = 480, seconds = 6.9 },
		-- The calm between attacks, with the punch clock out in the open.
		calmSeconds = 6.5,
		openRadius = 28,
		-- How long the punch clock takes to sink or come up.
		moveSeconds = 0.5,

		pillarRadius = 2.5,
		pillarHeight = 16,
		-- Marks light up around the spot, then the pillar rises one ring at a time, like a clock ticking.
		markSeconds = 0.45,
		riseSeconds = 1.25,
		pillarRings = 5,
		sinkSeconds = 0.7,
		-- How long the pieces of a broken pillar lie on the floor, and then fade.
		debris = { lie = 4, fade = 1 },
		-- How far into the shadow the punch clock stands.
		shadowGap = 1.8,

		-- Half the width of his light, in degrees, and how far to each side he sweeps it.
		beamHalf = 13,
		sweepHalf = 56,
		sweep = { warn = 2.8, sweeps = 1, seconds = 4.1, gap = 0, pillars = 4, breaks = false },
		breaking = { warn = 2.6, sweeps = 3, seconds = 2.4, gap = 2, pillars = 5, breaks = true },
		-- He takes the punch clock. All light dies; his hand comes down on it; the light comes back as
		-- he tears it loose; he stands over the player with it; his flashlight blinds them, and he is gone.
		turn = { dark = 1.7, reach = 2.3, rip = 1.3, loom = 2.2, blind = 1.1 },
		-- The last step. Wide enough to light the whole arena, so only shadows are safe.
		circle = {
			warn = 2.8,
			bouts = 3,
			seconds = 7,
			gap = 2.6,
			pillars = 1,
			beamHalf = 43,
			-- Radians a second around the arena, for each bout.
			speeds = { 0.4, 0.55, 0.7 },
		},
		music = {
			-- How long each recording's eight bars last.
			seconds = {
				calm = 19,
				sweep = 15.8,
				breaking = 14.8,
				["lap-1"] = 13.44,
				["lap-2"] = 12.36,
				["lap-3"] = 11.04,
			},
			-- A change needs this long to get ready, and blends over the end of the bar before it.
			lead = 0.35,
			blend = 0.16,
			-- How long it takes to die: with the lights, under the ending's recording, and when you lose.
			lights = 0.4,
			last = 0.4,
			lost = 2,
		},
	},
})
