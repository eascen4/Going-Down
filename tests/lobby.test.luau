-- The lobby after the first win: getting there and away again, what the restocker sells for tokens, and
-- when he has something new to say.
local Balance = require("../src/shared/Balance")
local Moments = require("../src/shared/Moments")
local Restart = require("../src/shared/Restart")
local Saves = require("../src/shared/Saves")
local Travel = require("../src/shared/Travel")
local function optional(path: string): any
	local found, module = pcall(function()
		return (require :: any)(path)
	end)
	return if found then module else {}
end
-- Until they exist, every test that needs them fails by itself.
local Shop: any = optional("../src/shared/Shop")
local Talk: any = optional("../src/shared/Talk")
local rules: any = (Balance :: any).restocker or {}

local failures = 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		print(`ok    {name}`)
	else
		failures += 1
		print(`FAIL  {name}\n      {problem}`)
	end
end

local NOW = 1000000
-- A player who just won for the first time, with this many tokens.
local function lobby(tokens: number): any
	local data: any = Restart.win(Moments.save("boss", NOW) :: any, NOW)
	data.run.tokens = tokens
	assert(Saves.valid(data), "the test's own save is refused")
	return Saves.new(data)
end
local function again(state: any): any
	local data = Saves.snapshot(state, NOW)
	assert(Saves.valid(data), "the save is refused")
	return Saves.new(data)
end
local function item(key: string): any
	for _, found in rules.items do
		if found.key == key then
			return found
		end
	end
	error(`he doesn't sell {key}`)
end
-- Beats the Night Guard again, starting from this state's run.
local function winAgain(state: any): any
	local data: any = Moments.save("boss", NOW)
	data.run = (Saves.snapshot(state, NOW) :: any).run
	local after = Restart.win(data, NOW)
	assert(after and Saves.valid(after), "no new run")
	return Saves.new(after)
end

test("the lobby opens with the first win, and never before", function()
	local new: any = Saves.new(Moments.save("badges", NOW))
	assert(not new.trip:leave(0), "went up without a win")
	local state = lobby(0)
	assert(state.trip.at == 0, "not in the lobby")
	assert(state.trip:leave(1), "can't go down")
	state.trip:arrive()
	assert(state.trip.at == 1 and state.trip:leave(0), "can't go back up")
	state.trip:arrive()
	assert(state.trip.at == 0 and not state.trip:leave(0), "went where they were")
	assert(not state.trip:leave(2) and not state.trip:leave(-1), "reached a closed floor")
end)

test("the lobby has an elevator to walk into, and a place to arrive", function()
	local spot = (Travel.place(0) :: Travel.Place).arrive
	assert(Travel.inElevator(0, 0, spot.y, 26), "not in the car")
	assert(not Travel.inElevator(0, 0, spot.y, spot.z), "arrives inside the car")
	assert(not Travel.inElevator(1, 0, spot.y, 26), "floor one's car reaches up here")
	assert(Travel.place(1) == Balance.floors[1] and Travel.place(9) == nil, "wrong places")
end)

test("he sells the five boosts and three head starts that were agreed", function()
	local names = {}
	for _, sold in rules.items do
		table.insert(names, sold.name)
		assert(#sold.values == #sold.costs + 1, `{sold.name} has the wrong number of prices`)
	end
	assert(
		table.concat(names, ", ")
			== "Double Coins, Double Keys, Faster Ghost, Faster Bulbs, Faster Rolls, "
				.. "Starting Coins, Floor One Kit, Floor Two Kit",
		table.concat(names, ", ")
	)
end)

test("buying takes the price once, and stops at the last level", function()
	local sold = item("shopCoins")
	local state = lobby(1000)
	for level, cost in sold.costs do
		local before = state.run.tokens
		assert(Shop.buy(state, "shopCoins", level), `level {level} refused`)
		assert(state.run.tokens == before - cost, "wrong price")
		assert(
			not Shop.buy(state, "shopCoins", level),
			"a second click on the same price paid again"
		)
	end
	assert(not Shop.buy(state, "shopCoins", #sold.values), "bought past the last level")
end)

test("too few tokens, and things he doesn't sell, are refused", function()
	local state = lobby(item("shopCoins").costs[1] - 1)
	assert(not Shop.buy(state, "shopCoins", 1), "bought without enough tokens")
	assert(not Shop.buy(lobby(99), "coins", 1), "sold a wall upgrade")
	for _, junk in { 0, -1, 1.5, 0 / 0, 99 } do
		assert(not Shop.buy(lobby(99), "shopCoins", junk), `accepted level {junk}`)
	end
	local nobody: any = Saves.new(Moments.save("badges", NOW))
	nobody.run.tokens = 99
	assert(not Shop.buy(nobody, "shopCoins", 1), "sold before he was rescued")
end)

test("each boost does what it says, at once and after coming back", function()
	local state = lobby(1000)
	local function all(): { number }
		return {
			state.floor.coinBoost,
			state.luggage.keyBoost,
			state.sweeper.pace,
			state.generator.pace,
			state.badges.pace,
		}
	end
	for index, key in { "shopCoins", "shopKeys", "shopGhost", "shopBulbs", "shopRolls" } do
		local before = all()
		assert(Shop.buy(state, key, 1), `{key} refused`)
		local after = all()
		for other in after do
			local changed = after[other] / before[other]
			local wanted = if other == index then item(key).values[2] else 1
			assert(math.abs(changed - wanted) < 1e-9, `{key} changed number {other} by {changed}`)
		end
	end
	local kept = all()
	state = again(state)
	for index, value in all() do
		assert(math.abs(value - kept[index]) < 1e-9, `number {index} was lost`)
	end
end)

test("a faster ghost earns more while away too", function()
	local slow, fast = lobby(1000), lobby(1000)
	assert(Shop.buy(fast, "shopGhost", 1), "refused")
	local data: any = Saves.snapshot(slow, NOW)
	local plain, more = Saves.payAway(slow, data, NOW + 3600), Saves.payAway(fast, data, NOW + 3600)
	-- It can't sweep more than the machine drops, so compare with a busy machine.
	assert(more >= plain, "it earned less")
	for _, state in { slow, fast } do
		local levels = {}
		for _, upgrade in Balance.upgrades do
			levels[upgrade.key] = #upgrade.values
		end
		state.floor:restore(levels, 0, 0, 0)
	end
	local usual = Saves.payAway(slow, data, NOW + 3600)
	assert(Saves.payAway(fast, data, NOW + 3600) > usual, "no faster")
end)

test("bulbs and rolls really come faster", function()
	local state = lobby(1000)
	assert(Shop.buy(state, "shopBulbs", 1) and Shop.buy(state, "shopRolls", 1), "refused")
	state.generator:crank(Balance.floorTwo.firstFindSeconds)
	local wait = Balance.floorTwo.upgrades[1].values[1] / item("shopBulbs").values[2]
	assert(#state.generator:crank(wait - 0.05) == 0, "too fast")
	assert(#state.generator:crank(0.1) == 1, "no bulb in time")
	assert(
		math.abs(
			state.badges:rollSeconds() - state.badges:value("rolls") / item("shopRolls").values[2]
		) < 1e-9,
		"the rolls"
	)
end)

test("a head start counts at once, and again in every new run", function()
	local state = lobby(1000)
	assert(Shop.buy(state, "startCoins", 1), "refused")
	local coins = item("startCoins").values
	assert(state.floor.cash == coins[2], "no coins")
	state.floor.cash = 7
	assert(Shop.buy(state, "startCoins", 2), "refused")
	assert(state.floor.cash == 7 + coins[3] - coins[2], "the second level paid the first one again")
	assert(again(state).floor.cash == state.floor.cash, "coming back paid it again")
	assert(winAgain(state).floor.cash == coins[3], "the next run starts without it")
end)

test("the kits lift wall upgrades, and never lower one", function()
	local state = lobby(1000)
	local levels = {}
	for _, upgrade in Balance.upgrades do
		levels[upgrade.key] = 1
	end
	levels.reach = 4
	state.floor:restore(levels, 90, 3, 5)
	state.floor.cash = 50
	assert(Shop.buy(state, "startOne", 1), "refused")
	local kit = item("startOne").values[2]
	assert(kit > 1, "an empty kit")
	for _, upgrade in Balance.upgrades do
		local want = math.min(kit, #upgrade.values)
		if upgrade.key == "reach" then
			want = 4
		end
		assert(state.floor:level(upgrade.key) == want, `{upgrade.key} is wrong`)
	end
	local pile, size, drops = state.floor:pile()
	assert(pile == 90 and size == 3 and drops == 5, "the coins on the floor changed")
	assert(state.floor.cash == 50, "the coins in the pocket changed")
	assert(Shop.buy(state, "startTwo", 1), "refused")
	assert(state.generator:level("crank") == item("startTwo").values[2], "floor two's kit")
	local later = winAgain(state)
	assert(later.floor:level("coins") == kit, "the next run starts without the kit")
	assert(later.generator:level("crank") == item("startTwo").values[2], "nor floor two's")
	assert(later.floor:level("reach") == kit, "a wall upgrade outlasted the run")
end)

test("what was bought and the tokens left survive a win and coming back", function()
	local state = lobby(1000)
	assert(Shop.buy(state, "shopKeys", 1), "refused")
	local left = state.run.tokens
	local later = winAgain(again(state))
	assert(Shop.level(later.run, "shopKeys") == 2, "the boost is gone")
	assert(later.run.tokens == left + Balance.restart.tokens, "wrong tokens")
end)

test("saves from before he sold anything still load, and impossible ones don't", function()
	local data: any = Saves.snapshot(lobby(5), NOW)
	data.run.bought, data.run.heard = nil, nil
	assert(Saves.valid(data), "an older save is refused")
	assert(Shop.level((Saves.new(data) :: any).run, "shopCoins") == 1, "it owns something")
	for _, bad in { { shopCoins = 99 }, { shopCoins = 0 }, { disco = 2 }, 5 } :: { any } do
		data.run.bought = bad
		assert(not Saves.valid(data), "accepted something he doesn't sell")
	end
	data.run.bought = nil
	for _, bad in { { restocker = -1 }, { nobody = 1 }, { restocker = 99 }, "x" } :: { any } do
		data.run.heard = bad
		assert(not Saves.valid(data), "accepted a line nobody says")
	end
end)

test("a line is new until it is heard, once", function()
	local state = lobby(0)
	local line = Talk.next(state.run, "restocker")
	assert(line and line.text == "Oh, hi. First day? I don't think we've met.", "nothing to say")
	assert(Talk.hear(state.run, "restocker") and not Talk.next(state.run, "restocker"), "still new")
	assert(not Talk.hear(state.run, "restocker"), "heard twice")
	assert(not Talk.next(again(state).run, "restocker"), "new again after coming back")
	assert(not Talk.next(winAgain(state).run, "restocker"), "new again in the next run")
	assert(
		not Talk.next(state.run, "nobody") and not Talk.hear(state.run, "nobody"),
		"nobody talks"
	)
	local before: any = Saves.new(Moments.save("badges", NOW))
	assert(not Talk.next(before.run, "restocker"), "he talks before he is rescued")
end)

test("the playtest panel can jump to the lobby and to a won fight's start", function()
	local data: any = Moments.save("lobby", NOW)
	assert(data and Saves.valid(data), "no save")
	assert(data.at == 0 and data.run.wins == 1, "not in the lobby")
	assert(data.run.tokens == Balance.restart.firstTokens, "wrong tokens")
end)

assert(failures == 0, `{failures} failed`)
