-- Beating the Night Guard: what a win pays, and the new run that starts with it. Works on saves, so
-- the pay and the reset always arrive together. Knows nothing about Studio.
local Balance = require("./Balance")
local Perks = require("./Perks")
local Saves = require("./Saves")

local Restart = {}

-- Whether this player can get to him: on floor four, with enough different badges.
function Restart.open(data: Saves.Data): boolean
	local four = data.four
	if data.highest < 4 or not four then
		return false
	end
	local kinds = 0
	for _, amount in four.badges do
		kinds += if amount > 0 then 1 else 0
	end
	return kinds >= Balance.restart.badges
end

-- Opens the way down once floor four's elevator is repaired. Says whether it just did.
function Restart.reach(state: typeof(Saves.new())): boolean
	local trip, floor = state.trip, Balance.restart.floor
	if trip.highest ~= floor - 1 or not state.badges.repaired then
		return false
	end
	trip:open(floor)
	return true
end

-- In a later run a repair is over as soon as it is paid, with no film, and the gate opens floor four at
-- once. Gives back the floor that was reached or opened, or nil when nothing was paid for, and in the
-- first run, which has its films.
function Restart.quick(state: typeof(Saves.new())): number?
	local floor, trip, generator = state.floor, state.trip, state.generator
	if state.run.wins == 0 then
		return nil
	end
	if floor.riding or state.pending or (trip.at == 2 and trip.highest < 2) then
		floor.riding, floor.floor, state.pending = false, 2, false
		-- The first bulb was found in an earlier run, and that opens everything on floor two.
		trip:open(2)
		trip:ride(2)
		return 2
	elseif generator:ride(math.huge) then
		trip:open(3)
		trip:ride(3)
		return 3
	elseif state.badges:ride(math.huge) then
		Restart.reach(state)
		trip:ride(Balance.restart.floor)
		return Balance.restart.floor
	elseif trip.at == 3 and trip.highest == 3 and not state.luggage.locked then
		trip:open(4)
		return 4
	end
	return nil
end

-- The save after a win, waiting in the lobby. Nil if there was nothing to win: he can't be reached
-- again until the new run gets that far, so no win pays twice.
function Restart.win(data: Saves.Data, now: number): Saves.Data?
	local four = data.four
	if not four or not Restart.open(data) then
		return nil
	end
	local pay = Balance.restart
	local before = data.run or { wins = 0, tokens = 0, lit = {}, bought = {}, heard = {} }
	local lit = table.clone(before.lit)
	for key, amount in data.bulbs do
		if amount > 0 then
			lit[key] = true
		end
	end
	local fresh = Saves.snapshot(Saves.new(), now)
	fresh.at = 0
	fresh.musicOff = data.musicOff
	fresh.four = { badges = table.clone(four.badges), worn = four.worn }
	fresh.run = {
		wins = before.wins + 1,
		tokens = before.tokens + (if before.wins == 0 then pay.firstTokens else pay.tokens),
		lit = lit,
		bought = table.clone(before.bought or {}),
		heard = table.clone(before.heard or {}),
	}
	-- With the head starts from the restocker.
	local state = Saves.new(fresh)
	Perks.start(state, state.run.bought, {})
	return Saves.snapshot(state, now)
end

-- Called at the strike or when the ending is skipped.
function Restart.beaten(state: typeof(Saves.new()), now: number): Saves.Data?
	if state.trip.at ~= Balance.restart.floor or state.trip.target then
		return nil -- Leave already won the race against Skip.
	end
	return Restart.win(Saves.snapshot(state, now), now)
end

return Restart
