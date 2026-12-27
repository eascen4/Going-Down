-- When the Night Guard's music may change. Every track is the same eight bars of the waltz at its own
-- speed, so a change waits for the clock's next bar and carries on from the same bar in the new track.
-- Knows nothing about Studio.
-- selene: allow(unused_variable) -- only its type is used
local Balance = require("./Balance")
type Rules = typeof(Balance.nightGuard.music)

local Waltz = { BARS = 8, BEATS = 24 }

local function lengthOf(rules: Rules, name: string): number
	return (rules.seconds :: { [string]: number })[name]
end

-- `place` is how long the old track has played, counted from its beginning. Returns the seconds until
-- the change, and where in the new track to start it, one blend before the change.
function Waltz.change(rules: Rules, from: string, to: string, place: number): (number, number)
	local old, new = lengthOf(rules, from), lengthOf(rules, to)
	local bar = math.ceil((place + rules.lead) / (old / Waltz.BARS) - 1e-9)
	local start = (bar % Waltz.BARS) * new / Waltz.BARS - rules.blend
	return bar * old / Waltz.BARS - place, start % new
end

-- Seconds until the clock ticks again.
function Waltz.tick(rules: Rules, name: string, place: number): number
	local beat = lengthOf(rules, name) / Waltz.BEATS
	return math.ceil((place + 0.05) / beat - 1e-9) * beat - place
end

return Waltz
