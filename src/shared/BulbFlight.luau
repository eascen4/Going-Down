-- What is added to a bulb's recorded flight (src/client/moves/BulbPop.luau) so several can fly at once.
local BulbFlight = {}

export type Marks = { top: number, shoot: number, underSocket: number, seated: number, on: number }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How far aside a bulb is, as a share of its own place in the row: out while it rises, back on the
-- way to its socket.
function BulbFlight.aside(t: number, marks: Marks): number
	if t < marks.shoot then
		return smooth(t / marks.top)
	end
	return 1 - smooth((t - marks.shoot) / (marks.underSocket - marks.shoot))
end

-- A bulb you had already shrinks away where a new one would leave for the wall.
function BulbFlight.size(t: number, marks: Marks): number
	return 1 - smooth((t - marks.shoot + 0.25) / 0.25)
end

return BulbFlight
