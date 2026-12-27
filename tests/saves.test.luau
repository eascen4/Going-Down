local Balance = require("../src/shared/Balance")
local Saves = require("../src/shared/Saves")
local Session = require("../src/shared/Session")

local gameState = Saves.new()
local floor = gameState.floor
floor.cash = Balance.repairCost + 17
assert(floor:pressElevator(), "payment")
for _ = 1, 2 do
	gameState = Saves.new(Saves.snapshot(gameState))
	assert(
		gameState.pending and gameState.floor.cash == 17 and gameState.trip.at == 1,
		"free replay"
	)
end
gameState.pending = false
gameState.floor.floor = 2
gameState.trip:ride(2)
local arrived = Saves.new(Saves.snapshot(gameState))
assert(arrived.trip.at == 2 and arrived.trip.highest == 1, "arrival before first bulb")
arrived.generator:crank(10)
arrived.trip:open(2)
arrived.floor:advance(600)
local data = Saves.snapshot(arrived)
data.levels.coins = 2
data.levels.crank = 2
assert(data.pile > Balance.maxOnFloor, "merged pile")
local restored = Saves.new(data)
assert(restored.floor:level("coins") == 2 and restored.generator:level("crank") == 2, "both boards")
assert(
	restored.floor.coinBoost == arrived.generator:coinBoost()
		and restored.floor.luck == arrived.generator:luck(),
	"bulb bonuses"
)
assert(restored.trip:leave(1), "return trip")
restored.trip:arrive()
local upstairs = Saves.new(Saves.snapshot(restored))
assert(
	upstairs.floor.floor == 2 and upstairs.trip.at == 1 and upstairs.trip.highest == 2,
	"repair retained"
)
for _, coin in upstairs.floor:takeGrown() do
	assert(upstairs.floor:collect(coin.id), "pickup")
end
assert(
	upstairs.floor.cash == 17 + data.pile and Saves.snapshot(upstairs).pile == 0,
	"conserved pile value"
)
-- Saves from before the floor held fewer coins still load, and lose nothing.
local full = Saves.snapshot(upstairs)
full.pile, full.size, full.drops = 5003, 110, 140
assert(Saves.valid(full), "a save from the smaller room is refused")
local shrunk = Saves.new(full).floor
local worth, coins, dropped = shrunk:pile()
assert(coins == Balance.maxOnFloor, `{coins} coins on a floor for {Balance.maxOnFloor}`)
assert(worth == 5003 and dropped == 140, "coins were made or lost")
full.size = 111
assert(not Saves.valid(full), "more coins than any floor held")
local record = Session.claim(nil, "a", 0)
assert(record and not record.data, "new player")
assert(Session.claim(record, "b", 1) == nil, "live lock")
record = Session.write(record, "a", data, 2, false)
assert(record and record.data == data, "save progress")
assert(not Session.write(record, "b", nil, 3, true), "foreign write")
local nextRecord = Session.claim(record, "b", 10000)
assert(nextRecord and nextRecord.data == data, "expired lock")
assert(not Session.write(nextRecord, "a", nil, 10001, true), "stale writer")
local released = Session.write(nextRecord, "b", nil, 10002, true)
assert(released and released.data == data and Session.claim(released, "c", 10003), "release")
assert(not Session.claim({ version = 99 }, "a", 0), "unknown version")
-- The music button's choice survives a visit, and saves from before it start with music.
local choosing = Saves.new(Saves.snapshot(arrived))
assert(not choosing.musicOff, "music starts on")
choosing.musicOff = true
local chosen = Saves.snapshot(choosing)
assert(Saves.valid(chosen) and Saves.new(chosen).musicOff, "music choice kept")
chosen.musicOff = nil
assert(Saves.valid(chosen) and not Saves.new(chosen).musicOff, "older save")
chosen.musicOff = "yes" :: any
assert(not Saves.valid(chosen), "strange music choice")
data.cash = -1
assert(not Session.claim(released, "a", 10004), "invalid cash")
print("Save round trips, interruptions, pile value, and session ownership passed")
