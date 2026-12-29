-- The moments the playtest panel can jump to, each as a save with what a player would have by then.
-- Knows nothing about Studio.
local Balance = require("./Balance")
local Restart = require("./Restart")
local Saves = require("./Saves")

local Moments = {}

-- Limit the whole note by bytes, never cut a UTF-8 character or discard a suffix.
Moments.noteBytes = 1000
function Moments.note(text: string): string?
	if #text > Moments.noteBytes or not string.find(text, "%S") or not utf8.len(text) then
		return nil
	end
	return text
end

-- In the order of the game.
Moments.list = {
	{ key = "new", name = "New player, opening" },
	{ key = "repair", name = "First repair" },
	{ key = "dark", name = "Floor two, dark" },
	{ key = "bulbs", name = "Second repair" },
	{ key = "luggage", name = "Floor three" },
	{ key = "gate", name = "The gate" },
	{ key = "away", name = "Back after 2 hours" },
	{ key = "badges", name = "Floor four" },
	{ key = "boss", name = "Night Guard" },
	{ key = "win", name = "Beating him" },
	{ key = "lobby", name = "Lobby, new run" },
}

function Moments.known(key: unknown): boolean
	for _, moment in Moments.list do
		if moment.key == key then
			return true
		end
	end
	return false
end

-- Nil for a new player, who has no save, and for anything unknown.
function Moments.save(key: string, now: number): Saves.Data?
	if key == "new" or not Moments.known(key) then
		return nil
	end
	local data = Saves.snapshot(Saves.new(), now)
	local function finish(upgrades: { Balance.Upgrade })
		for _, upgrade in upgrades do
			data.levels[upgrade.key] = #upgrade.values
		end
	end
	-- Nobody repairs the elevator before buying out floor one.
	finish(Balance.upgrades)
	if key == "repair" then
		data.cash = Balance.repairCost
		return data
	end
	data.repaired, data.at = true, 2
	if key == "dark" then
		return data
	end
	finish(Balance.floorTwo.upgrades)
	-- The Guard's and Window bulbs need more luck than most players have by then.
	for index, bulb in Balance.floorTwo.bulbs do
		data.bulbs[bulb.key] = if index <= 4 then bulb.limit else 0
	end
	data.highest = 2
	if key == "bulbs" then
		data.cash = Balance.floorTwo.repairCost
		return data
	end
	data.highest, data.at = 3, 3
	local three = { keys = 0, opened = false, paid = true, sweeper = false :: boolean? }
	data.three = three
	if key == "luggage" then
		return data
	end
	finish(Balance.floorThree.upgrades)
	three.opened = true -- the first trunk has burst
	if key == "gate" then
		three.keys = Balance.floorThree.gateCost
		return data
	end
	three.sweeper = true
	if key == "away" then
		data.at = 1 -- where the sweeper is
		data.savedAt = now - Balance.sweeper.away.most
	end
	if key == "badges" then
		data.highest, data.at = 4, 4
		data.cash = 100000
	end
	if key == "boss" or key == "win" or key == "lobby" then
		data.highest, data.at = 4, 4
		local four: any = { badges = {}, worn = nil }
		for index = 1, Balance.restart.badges do
			local badge = Balance.floorFour.badges[index].key
			four.badges[badge], four.worn = 1, badge
		end
		data.four = four
	end
	return if key == "lobby" then Restart.win(data, now) else data
end

return Moments
