-- When floor one's machine may start. The server counts from the moment the player's device
-- reports that the opening is playing, and gives up waiting after a while.
local Opening = {}

type Timings = { read reportLimit: number, read machine: number }

function Opening.machineAt(joined: number, reported: number?, timings: Timings): number
	local latest = joined + timings.reportLimit
	return math.min(reported or latest, latest) + timings.machine
end

-- For testing: with the attribute TestCoins on Workspace, Play in Studio skips the opening and
-- starts with that many coins. Nil means a normal start.
function Opening.testCoins(inStudio: boolean, attribute: unknown): number?
	return if inStudio and typeof(attribute) == "number" then attribute else nil
end

return Opening
