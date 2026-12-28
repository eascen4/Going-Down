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

return Restart
