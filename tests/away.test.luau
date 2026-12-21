-- What the sweeper earns while the player is away.
local Balance = require("../src/shared/Balance")
local FloorOne = require("../src/shared/FloorOne")
local Saves = require("../src/shared/Saves")
local Sweeper = require("../src/shared/Sweeper")

local HOUR = 3600
local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local function levelsAt(share: number): { [string]: number }
	local levels = {}
	for _, upgrade in Balance.upgrades do
		levels[upgrade.key] = math.max(1, math.round(#upgrade.values * share))
	end
	return levels
end
-- A save that owns the sweeper, or doesn't, made at this moment.
local function saved(sweeper: boolean, at: number?): Saves.Data
	local state = Saves.new()
	Saves.reach(state, 3)
	state.luggage.sweeper = sweeper
	return Saves.snapshot(state, at)
end
local function earned(data: Saves.Data, now: number): number
	local state = Saves.new(data)
	local before = state.floor.cash
	local paid = Saves.payAway(state, data, now)
	assert(state.floor.cash == before + paid, "the total doesn't match what it reports")
	return paid
end

test("It earns while the player is away, and only with the sweeper", function()
	assert(earned(saved(true, 1000), 1000 + HOUR) > 0, "earned nothing")
	assert(earned(saved(false, 1000), 1000 + HOUR) == 0, "earned without a sweeper")
end)

test("Two hours is the most it pays", function()
	local data = saved(true, 1000)
	local one, two = earned(data, 1000 + HOUR), earned(data, 1000 + 2 * HOUR)
	assert(math.abs(two - 2 * one) <= 1, `{one} an hour, {two} in two`)
	assert(earned(data, 1000 + 50 * HOUR) == two, "went on after two hours")
end)

test("A quick rejoin, a wrong clock and an old save pay nothing", function()
	assert(earned(saved(true, 1000), 1030) == 0, "paid for half a minute")
	assert(earned(saved(true, 1000), 500) == 0, "paid for time running backward")
	local old = saved(true, nil)
	assert(old.savedAt == nil and Saves.valid(old), "an old save is refused")
	assert(earned(old, 9 * HOUR) == 0, "paid without knowing since when")
	local broken: any = saved(true, 1000)
	broken.savedAt = "yesterday"
	assert(not Saves.valid(broken), "nonsense accepted")
end)

test("The same absence isn't paid twice", function()
	local data = saved(true, 1000)
	local now = 1000 + HOUR
	local state = Saves.new(data)
	Saves.payAway(state, data, now)
	assert(earned(Saves.snapshot(state, now), now + 5) == 0, "paid again after a rejoin")
end)

-- The quick estimate against the sweeper really sweeping.
test("It pays what the sweeper would have swept", function()
	for _, case in { { 1, 1, 1 }, { 1, 3, 2 }, { 0.75, 1, 1 }, { 0.5, 1.5, 1 }, { 0, 1, 1 } } do
		math.randomseed(7)
		local floor = FloorOne.new(Balance, math.random)
		floor:restore(levelsAt(case[1]), 0, 0, 0)
		floor.coinBoost, floor.luck = case[2], case[3]
		local sweeper = Sweeper.new(Balance.sweeper, floor)
		for _ = 1, 2 * HOUR / 0.1 do
			floor:advance(0.1)
			sweeper:advance(0.1)
		end
		local guess = floor:swept(2 * HOUR)
		local off = guess / floor.cash
		print(
			string.format(
				"levels %.2f, boost %.1f: swept %d, estimate %.2f of it",
				case[1],
				case[2],
				floor.cash,
				off
			)
		)
		assert(off > 0.85 and off < 1.15, `{off} of what it sweeps`)
	end
end)

assert(failures == 0, `{failures} failed`)
print("away ok")
