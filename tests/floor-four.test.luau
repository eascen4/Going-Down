-- Floor four: rolling for badges, wearing one, and what it does on the other floors.
local Balance = require("../src/shared/Balance")
local FloorFour = require("../src/shared/FloorFour")
local Luck = require("../src/shared/Luck")
local Moments = require("../src/shared/Moments")
local Saves = require("../src/shared/Saves")

local rules = Balance.floorFour
local plate = rules.plate
local on = { x = plate.x, y = plate.y, z = plate.z }
local off = { x = plate.x, y = plate.y, z = plate.z + plate.radius + 1 }
local common, second = rules.badges[1].key, rules.badges[2].key
local rarest = rules.badges[#rules.badges].key

local function lucky(): number
	return 0
end
local function unlucky(): number
	return 1 - 1e-13
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

-- The list: common to rarest, short names, and nothing that gives the ending away.
assert(#rules.badges == 20, `{#rules.badges} badges`)
local seen: { [string]: boolean } = {}
for index, badge in rules.badges do
	assert(not seen[badge.key] and not seen[badge.name], `{badge.name} is in the list twice`)
	seen[badge.key], seen[badge.name] = true, true
	assert(#string.split(badge.name, " ") <= 3, `{badge.name} is too long`)
	assert(
		badge.name ~= "The Last Repairman" and badge.name ~= "Last Repairman",
		"spoils the ending"
	)
	assert(badge.luck > 1, `{badge.name} gives no luck`)
	assert(badge.coins > 1 or badge.keys > 1, `{badge.name} boosts nothing else`)
	local last = rules.badges[index - 1]
	if last then
		assert(badge.oneIn > last.oneIn, `{badge.name} is not rarer than {last.name}`)
		assert(badge.luck > last.luck, `{badge.name} is not luckier than {last.name}`)
	end
end
assert(rules.badges[#rules.badges].name == "Still Here", "the rarest badge")
for index = 1, 5 do
	local badge = rules.badges[index]
	assert((badge.coins > 1) ~= (badge.keys > 1), `{badge.name} boosts both this early`)
end
for index = 9, #rules.badges do
	local badge = rules.badges[index]
	assert(badge.coins > 1 and badge.keys > 1, `{badge.name} does not boost both`)
end

-- A roll is paid, gives one badge, and has to finish before the next.
local room = FloorFour.new(rules, unlucky)
local wallet = { cash = rules.rollCost * 2 }
assert(room.worn == nil and room:luck() == 1, "a badge before the first roll")
assert(not room:roll(wallet, off) and wallet.cash == rules.rollCost * 2, "rolled off the plate")
assert(not room:roll(wallet, nil), "rolled without a body")
local weights = {}
for index, badge in rules.badges do
	weights[index] = badge.oneIn
end
local rolledChance = Luck.chances(weights, room:rollLuck())[#weights]
local first = room:roll(wallet, on)
assert(first and first.badge.key == rarest and first.new, "the first roll")
assert(first.chance == rolledChance, "missing odds at payment")
assert(first.chance ~= Luck.chances(weights, room:rollLuck())[#weights], "odds changed with luck")
assert(wallet.cash == rules.rollCost and room:count(rarest) == 1, "a roll is paid once")
assert(room.worn == rarest, "the first badge is not put on")
assert(not room:roll(wallet, on) and wallet.cash == rules.rollCost, "rolled during a roll")
room:advance(room:value("rolls"), wallet, on)
local again = room:roll(wallet, on)
assert(again and not again.new and room:count(rarest) == 2, "a repeat only adds to the count")
room:advance(room:value("rolls"), wallet, on)
assert(wallet.cash == 0 and not room:roll(wallet, on), "rolled for free")

-- Later badges wait until the player chooses them, and only found ones can be worn.
local draws = { 0, unlucky() }
local turn = 0
local mixed = FloorFour.new(
	rules,
	function()
		turn += 1
		return draws[turn]
	end :: any
)
local rich = { cash = 1e9 }
local start = mixed:roll(rich, on)
assert(start and start.badge.key == common, "the commonest comes first")
mixed:advance(10, rich, on)
mixed:roll(rich, on)
assert(mixed.worn == common, "a new badge was put on by itself")
assert(not mixed:wear(second) and not mixed:wear("nothing") and mixed.worn == common, "not found")
assert(mixed:wear(rarest) and mixed.worn == rarest, "wearing a found badge")
assert(mixed:kinds() == 2 and mixed:percent() == 10, "kinds found")

-- Luck: the worn badge, a little for each kind found, the board, and what comes from the bulbs.
local worn = rules.badges[#rules.badges]
assert(near(mixed:luck(), worn.luck * (1 + 2 * rules.luckPerKind)), "luck from badges")
assert(mixed:boost("coins") == worn.coins and mixed:boost("keys") == worn.keys, "boosts")
mixed.bulbLuck = 3
assert(near(mixed:rollLuck(), 3 * mixed:luck() * mixed:value("badgeLuck")), "luck of a roll")

-- Auto goes on until it is switched off or the coins run out. Off the plate it only waits.
local auto = FloorFour.new(rules, lucky)
local purse = { cash = rules.rollCost * 3 }
assert(#auto:advance(60, purse, on) == 0, "rolled without being asked")
auto:setAuto(true, off)
assert(not auto.auto, "Auto started off the plate")
auto:setAuto(true, on)
local rolls = 0
for _ = 1, 100 do
	rolls += #auto:advance(0.5, purse, on)
end
assert(rolls == 3 and purse.cash == 0 and not auto.auto, "Auto ends with the coins")
purse.cash = 1e6
assert(#auto:advance(60, purse, on) == 0, "Auto started again by itself")
auto:setAuto(true, on)
auto:advance(0.1, purse, on)
auto:advance(0.1, purse, off)
assert(
	#auto:advance(60, purse, off) == 0 and #auto:advance(60, purse, nil) == 0,
	"rolled off the plate"
)
assert(auto.auto and #auto:advance(0.1, purse, on) == 1, "Auto goes on back on the plate")
auto:setAuto(true, on)
auto:setAuto(false, on)
assert(#auto:advance(60, purse, on) == 0, "Auto goes on after it was switched off")
-- A long pause on the server doesn't take a pile of rolls at once.
auto:setAuto(true, on)
assert(#auto:advance(600, purse, on) == 1, "many rolls at once")

-- The board, paid with keys, from anywhere in the room.
local inside = { x = 0, y = plate.y, z = 0 }
local shop = FloorFour.new(rules, lucky)
local ring = { keys = 1e6 }
local price = shop:cost("badgeLuck") :: number
assert(not shop:buyAt(ring, "badgeLuck", 1, 0, -77, 0), "bought from the floor above")
assert(not shop:buyAt(ring, "badgeLuck", 2, inside.x, inside.y, inside.z), "bought a stale level")
assert(not shop:buyAt({ keys = price - 1 }, "badgeLuck", 1, inside.x, inside.y, inside.z), "poor")
assert(shop:buyAt(ring, "badgeLuck", 1, inside.x, inside.y, inside.z), "buying luck")
assert(ring.keys == 1e6 - price and shop:level("badgeLuck") == 2, "paid in keys")
for _, upgrade in rules.upgrades do
	assert(#upgrade.costs == #upgrade.values - 1, `{upgrade.name}'s prices`)
end

-- The pace: about a quarter of the list on reaching the Night Guard, and the rarest out of reach.
-- Worked out from the odds, not played out.
local function chance(index: number, luck: number, count: number): number
	local oneIn = {}
	for at, badge in rules.badges do
		oneIn[at] = badge.oneIn
	end
	return 1 - (1 - Luck.chances(oneIn, luck)[index]) ^ count
end
-- Four kinds of bulb give 3.2, half the board about 2, a common badge and five kinds about 1.4.
local luck, tries = 3.2 * 2 * 1.4, 300
assert(chance(5, luck, tries) > 0.9, "the fifth badge is too rare")
assert(chance(6, luck, tries) < 0.5, "the sixth badge is too common")
assert(chance(#rules.badges, luck, 1e6) < 0.001, "the rarest is within reach in layer one")

-- What a badge does on the other floors.
local state = Saves.new(Moments.save("badges", 0))
assert(state.trip.at == 4 and state.trip.highest == 4, "the badge floor's start")
local coinBoost, floorLuck, keyBoost =
	state.floor.coinBoost, state.floor.luck, state.luggage.keyBoost
assert(keyBoost == 1 and state.badges.bulbLuck == state.generator:luck(), "before the first badge")
state.badges:restore({ badgeLuck = 1, rolls = 1 }, { [rarest] = 1 }, rarest)
Saves.share(state)
assert(near(state.floor.coinBoost, coinBoost * worn.coins), "coins")
assert(near(state.floor.luck, floorLuck * state.badges:luck()), "golden coins")
assert(state.luggage.keyBoost == worn.keys, "keys")
assert(near(state.generator.badgeLuck, state.badges:luck()), "bulbs")
assert(near(state.luggage.luck, state.floor.luck), "golden luggage")

-- Badges, the worn one and the board survive leaving.
state.trip:ride(4)
local data = Saves.snapshot(state, 5)
assert(Saves.valid(data), "a save with badges is refused")
local back = Saves.new(data)
assert(back.badges.worn == rarest and back.badges:count(rarest) == 1, "badges are lost")
assert(back.floor.coinBoost == state.floor.coinBoost and back.trip.at == 4, "boosts are lost")

-- Saves from before this floor: whoever paid for the gate finds the elevator waiting.
local old = Saves.snapshot(state)
old.four, old.highest, old.at = nil, 3, 3
old.levels.badgeLuck, old.levels.rolls = nil, nil
assert(Saves.valid(old), "a save from before floor four is refused")
assert(Saves.new(old).trip.highest == 4, "the gate is paid but floor four is shut")
assert(old.three, "floor three is in the save")
old.three.sweeper = false
assert(Saves.new(old).trip.highest == 3, "floor four is open without the gate")

-- Broken saves.
local function broken(why: string, change: (any) -> ())
	local copy: any = Saves.snapshot(state)
	change(copy)
	assert(not Saves.valid(copy), why)
end
broken("wearing a badge that was never found", function(save)
	save.four.worn = second
end)
broken("badges but none worn", function(save)
	save.four.worn = nil
end)
broken("half a badge", function(save)
	save.four.badges[rarest] = 0.5
end)
broken("a badge that does not exist", function(save)
	save.four.badges.boss = 1
end)
broken("floor four without the gate", function(save)
	save.three.sweeper = false
end)
broken("a level that does not exist", function(save)
	save.levels.rolls = 99
end)
print("floor four ok")
