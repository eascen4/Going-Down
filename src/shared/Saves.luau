local Balance = require("./Balance")
local FloorOne = require("./FloorOne")
local FloorTwo = require("./FloorTwo")
local FloorThree = require("./FloorThree")
local FloorFour = require("./FloorFour")
local Sweeper = require("./Sweeper")
local Travel = require("./Travel")
local Perks = require("./Perks")
local Talk = require("./Talk")
local Saves = {}

export type Run = {
	wins: number,
	tokens: number,
	lit: { [string]: boolean },
	-- What was bought from the restocker, and how many of their lines people have said.
	bought: Perks.Owned,
	heard: Talk.Heard,
}
-- `at` is the floor, or 0 in the lobby.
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
	-- Missing in saves from before floor three. `paid` with floor three still shut means the player
	-- left during the ride: it plays again, free.
	-- Its `sweeper` is missing in saves from before the gate opened.
	three: { keys: number, opened: boolean, paid: boolean, sweeper: boolean? }?,
	-- Missing in saves from before floor four. `repaired` is only there once its elevator is; whoever
	-- leaves during the ride repairs it again.
	four: { badges: { [string]: number }, worn: string?, repaired: boolean? }?,
	-- What outlasts a run: the tokens, and which bulbs were ever found. Missing before the first win.
	-- `bought` and `heard` are missing in the first saves with a win.
	run: {
		wins: number,
		tokens: number,
		lit: { [string]: boolean },
		bought: Perks.Owned?,
		heard: Talk.Heard?,
	}?,
	-- When it was saved, in seconds. Missing in saves from before the sweeper earned while away.
	savedAt: number?,
	-- The music button. Missing in saves from before it, and while the music is on.
	musicOff: boolean?,
}

local function whole(n: any, min: number, max: number): boolean
	return type(n) == "number" and n >= min and n <= max and n % 1 == 0
end

local function validRun(run: any): boolean
	if
		type(run) ~= "table"
		or not whole(run.wins, 1, 2 ^ 53 - 1)
		or not whole(run.tokens, 0, 2 ^ 53 - 1)
		or type(run.lit) ~= "table"
		or (run.bought ~= nil and not Perks.valid(run.bought))
		or (run.heard ~= nil and not Talk.valid(run.heard))
	then
		return false
	end
	local known = {}
	for _, bulb in Balance.floorTwo.bulbs do
		known[bulb.key] = true
	end
	for key, on in run.lit do
		if on ~= true or not known[key] then
			return false
		end
	end
	return true
end

function Saves.valid(d: any): boolean
	if
		type(d) ~= "table"
		or not whole(d.cash, 0, 2 ^ 53 - 1)
		or not whole(d.size, 0, Balance.saves.mostCoins)
		or not whole(d.drops, d.size, 2 ^ 53 - 1)
		or not whole(d.pile, d.drops, 2 ^ 53 - 1)
		or (d.size == 0) ~= (d.pile == 0)
		or type(d.repaired) ~= "boolean"
		or type(d.pending) ~= "boolean"
		or (d.musicOff ~= nil and type(d.musicOff) ~= "boolean")
		or (d.savedAt ~= nil and not whole(d.savedAt, 0, 2 ^ 53 - 1))
		or not whole(d.at, 0, 4)
		or (d.run ~= nil and not validRun(d.run))
		-- The lobby opens with the first win.
		or (d.at == 0 and d.run == nil)
		or not whole(d.highest, 1, 4)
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
	local three = d.three
	if three == nil then
		if d.highest >= 3 then
			return false
		end
	else
		if
			type(three) ~= "table"
			or not whole(three.keys, 0, 2 ^ 53 - 1)
			or type(three.opened) ~= "boolean"
			or type(three.paid) ~= "boolean"
			or (three.sweeper ~= nil and type(three.sweeper) ~= "boolean")
			or (three.sweeper and d.highest < 3)
			or (d.highest == 4 and not three.sweeper)
			or (d.highest >= 3 and not three.paid)
			or (three.paid and d.highest < 3 and (d.highest ~= 2 or d.at ~= 2))
		then
			return false
		end
		for _, u in Balance.floorThree.upgrades do
			if not whole(d.levels[u.key], 1, #u.values) then
				return false
			end
		end
	end
	local four = d.four
	if four == nil then
		if d.highest == 4 then
			return false
		end
	else
		if type(four) ~= "table" or type(four.badges) ~= "table" then
			return false
		end
		local kinds = 0
		for key, amount in four.badges do
			kinds += 1
			if
				type(key) ~= "string"
				or not FloorFour.badge(key)
				or not whole(amount, 1, 2 ^ 53 - 1)
			then
				return false
			end
		end
		if
			four.repaired ~= nil
			and (four.repaired ~= true or d.highest < 4 or kinds < Balance.restart.badges)
		then
			return false
		end
		-- Whoever has a badge wears one.
		if next(four.badges) == nil then
			if four.worn ~= nil then
				return false
			end
		elseif type(four.worn) ~= "string" or not four.badges[four.worn] then
			return false
		end
		for _, u in Balance.floorFour.upgrades do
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
	if d.run then
		-- A later run starts with bulbs, so they say nothing about how far it has come.
		found = d.highest >= 2
	end
	-- Before the first bulb the player is on floor two, which isn't open for travel yet.
	return (d.highest >= 2) == found
		and d.at <= math.max(d.highest, 2)
		and (
			if d.repaired
				then not d.pending and (found or d.at == 2 or d.at == 0)
				else not found and (d.at == 1 or (d.at == 0 and not d.pending))
		)
end

-- Passes on what the bulbs, the worn badge and the restocker's boosts do for the other floors. Call it
-- after any of them changes.
function Saves.share(state: {
	floor: typeof(FloorOne.new(Balance, math.random)),
	generator: typeof(FloorTwo.new(Balance.floorTwo, math.random)),
	luggage: typeof(FloorThree.new(Balance.floorThree, math.random)),
	badges: typeof(FloorFour.new(Balance.floorFour, math.random)),
	sweeper: typeof(Sweeper.new(Balance.sweeper, FloorOne.new(Balance, math.random))),
	run: Run,
})
	local floor, generator, badges = state.floor, state.generator, state.badges
	local luck, bought = generator:luck() * badges:luck(), state.run.bought
	floor.coinBoost = generator:coinBoost()
		* badges:boost("coins")
		* Perks.value(bought, "shopCoins")
	floor.luck = luck
	generator.badgeLuck, badges.bulbLuck = badges:luck(), generator:luck()
	state.luggage.luck = luck
	state.luggage.keyBoost = badges:boost("keys") * Perks.value(bought, "shopKeys")
	state.sweeper.pace = Perks.value(bought, "shopGhost")
	generator.pace, badges.pace = Perks.value(bought, "shopBulbs"), Perks.value(bought, "shopRolls")
end

function Saves.new(data: Data?)
	local floor = FloorOne.new(Balance, math.random)
	local generator = FloorTwo.new(Balance.floorTwo, math.random)
	local luggage = FloorThree.new(Balance.floorThree, math.random)
	local badges = FloorFour.new(Balance.floorFour, math.random)
	local trip = Travel.new(#Balance.floors)
	local run: Run = { wins = 0, tokens = 0, lit = {}, bought = {}, heard = {} }
	if data then
		local bulbs = table.clone(data.bulbs)
		for key in if data.run then data.run.lit else {} do
			-- Every kind found in an earlier run counts once from the start.
			bulbs[key] = math.max(bulbs[key] or 0, 1)
		end
		generator:restore(data.levels, bulbs)
		floor:restore(data.levels, data.pile, data.size, data.drops)
		floor.cash = data.cash
		floor.floor = if data.repaired then 2 else 1
		trip:ride(data.at)
		trip:open(data.highest)
		local three = data.three
		if three then
			luggage:restore(data.levels, three.keys, three.opened, three.sweeper == true)
			generator.repaired = data.highest >= 3
			generator.riding = three.paid and not generator.repaired
			if three.sweeper then
				-- The elevator comes back after the gate, also for those who paid before floor four.
				trip:open(4)
			end
		end
		if data.run then
			run = {
				wins = data.run.wins,
				tokens = data.run.tokens,
				lit = table.clone(data.run.lit),
				bought = table.clone(data.run.bought or {}),
				heard = table.clone(data.run.heard or {}),
			}
			trip.lobby = true
			-- The ghost from an earlier run is still sweeping, but this run's gate is shut.
			luggage.locked = not luggage.sweeper
			luggage.sweeper = true
		end
		if data.four then
			badges:restore(data.levels, data.four.badges, data.four.worn)
			badges.repaired = data.four.repaired == true
		end
	end
	local state = {
		floor = floor,
		generator = generator,
		luggage = luggage,
		badges = badges,
		sweeper = Sweeper.new(Balance.sweeper, floor),
		trip = trip,
		pending = if data then data.pending else false,
		musicOff = data ~= nil and data.musicOff == true,
		run = run,
	}
	Saves.share(state)
	return state
end

-- For test starts: puts a new player on floor two, three or four with what it takes to get there.
function Saves.reach(state: typeof(Saves.new()), number: number)
	local floor, generator = state.floor, state.generator
	local levels = {}
	for _, u in Balance.floorTwo.upgrades do
		levels[u.key] = generator:level(u.key)
	end
	if number >= 3 then
		-- Nobody gets here without buying out floor one.
		local bought = {}
		for _, u in Balance.upgrades do
			bought[u.key] = #u.values
		end
		floor:restore(bought, 0, 0, 0)
	end
	generator:restore(levels, { [Balance.floorTwo.bulbs[1].key] = 1 })
	generator.repaired = number >= 3
	state.luggage.sweeper = number == 4
	floor.floor = 2
	Saves.share(state)
	state.trip:open(number)
	state.trip:ride(number)
end

-- Pays what the sweeper earned since this save was made, and returns it.
function Saves.payAway(state: typeof(Saves.new()), data: Data, now: number): number
	local rules = Balance.sweeper.away
	local away = if data.savedAt then now - data.savedAt else 0
	if not state.luggage.sweeper or away < rules.least then
		return 0
	end
	local earned = state.floor:swept(math.min(away, rules.most), state.sweeper.pace)
	state.floor.cash += earned
	return earned
end

function Saves.snapshot(state: typeof(Saves.new()), now: number?): Data
	local floor, generator, luggage = state.floor, state.generator, state.luggage
	local levels, bulbs = {}, {}
	for _, u in Balance.upgrades do
		levels[u.key] = floor:level(u.key)
	end
	for _, u in Balance.floorTwo.upgrades do
		levels[u.key] = generator:level(u.key)
	end
	for _, u in Balance.floorThree.upgrades do
		levels[u.key] = luggage:level(u.key)
	end
	for _, b in Balance.floorTwo.bulbs do
		bulbs[b.key] = generator:count(b.key)
	end
	for _, u in Balance.floorFour.upgrades do
		levels[u.key] = state.badges:level(u.key)
	end
	local badges = {}
	for _, b in Balance.floorFour.badges do
		local have = state.badges:count(b.key)
		badges[b.key] = if have > 0 then have else nil
	end
	local pile, size, drops = floor:pile()
	local pushed = state.sweeper
	if pushed.value > 0 then
		-- What the sweeper is pushing goes back on the floor.
		pile, size, drops = pile + pushed.value, math.max(size, 1), drops + pushed.drops
	end
	local pending = state.pending or floor.riding
	return {
		cash = floor.cash,
		pile = pile,
		size = size,
		drops = drops,
		levels = levels,
		bulbs = bulbs,
		-- Whoever leaves during the Night Guard's fight comes back on floor four.
		at = if pending then 1 else math.min(state.trip.at, 4),
		highest = math.min(state.trip.highest, 4),
		repaired = floor.floor == 2 and not pending,
		pending = pending,
		three = {
			keys = luggage.keys,
			opened = luggage.opened,
			paid = generator.riding or generator.repaired,
			sweeper = luggage.sweeper and not luggage.locked,
		},
		four = {
			badges = badges,
			worn = state.badges.worn,
			repaired = if state.badges.repaired then true else nil,
		},
		run = if state.run.wins > 0
			then {
				wins = state.run.wins,
				tokens = state.run.tokens,
				lit = table.clone(state.run.lit),
				bought = table.clone(state.run.bought),
				heard = table.clone(state.run.heard),
			}
			else nil,
		savedAt = now,
		musicOff = if state.musicOff then true else nil,
	}
end

return Saves
