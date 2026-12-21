-- When floor one's machine may start. The server counts from the moment the player's device
-- reports that the opening is playing, and gives up waiting after a while.
local Opening = {}

type Timings = { read reportLimit: number, read machine: number }

function Opening.machineAt(joined: number, reported: number?, timings: Timings): number
	local latest = joined + timings.reportLimit
	return math.min(reported or latest, latest) + timings.machine
end

return Opening
