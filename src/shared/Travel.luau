-- Fast travel's rules: which floors are open, which one the player is on, and the trip under way.
-- Knows nothing about Studio.
local Balance = require("./Balance")

local Travel = {}

function Travel.new(floors: number)
	-- `lobby` once it is open, from the first win on. Its number is 0.
	local trip = { at = 1, highest = 1, target = nil :: number?, lobby = false }

	-- Opens every floor down to this one. Floors never close again.
	function trip:open(floor: number)
		trip.highest = math.clamp(floor, trip.highest, floors)
	end

	-- Starts a trip if it is allowed. The request comes from the player's device, so it can be
	-- anything.
	function trip:leave(floor: unknown): boolean
		if typeof(floor) ~= "number" or floor ~= math.floor(floor) then
			return false
		end
		local top = if trip.lobby then 0 else 1
		if trip.target or floor == trip.at or floor < top or floor > trip.highest then
			return false
		end
		if trip.at > trip.highest then
			return false -- just off the first ride: fast travel opens with the first bulb
		end
		trip.target = floor
		return true
	end

	-- Each repair opens the next floor. On two, the first bulb must open travel first.
	function trip:canRepair(number: number): boolean
		return not trip.target and trip.at == number and trip.highest == number
	end

	-- The first ride, before fast travel is open.
	function trip:ride(floor: number)
		trip.at = floor
	end

	function trip:arrive()
		trip.at = trip.target or trip.at
		trip.target = nil
	end

	return trip
end

export type Place = {
	name: string,
	picture: string,
	arrive: { x: number, y: number, z: number },
}
-- Where a number stands for: 0 is the lobby.
function Travel.place(number: number): Place?
	return if number == 0 then Balance.lobby else Balance.floors[number]
end

-- Whether the player's middle is inside this floor's elevator car.
function Travel.inElevator(floor: number, x: number, y: number, z: number): boolean
	local info, car = Travel.place(floor), Balance.travel.car
	return info ~= nil
		and floor ~= Balance.restart.floor
		and math.abs(x) <= car.halfX
		and z >= car.front
		and z <= car.back
		and math.abs(y - info.arrive.y) <= 8
end

-- How much of a floor's upgrades are bought. Rounds down, so 100 means all of them.
function Travel.percent(upgrades: { Balance.Upgrade }, levelOf: (string) -> number): number
	local bought, total = 0, 0
	for _, upgrade in upgrades do
		bought += levelOf(upgrade.key) - 1
		total += #upgrade.costs
	end
	return math.floor(100 * bought / total)
end

return Travel
