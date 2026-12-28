-- What the people in the lobby have to say. Every line is new once; it stays heard in later runs.
-- Knows nothing about Studio.
local Balance = require("./Balance")

local Talk = {}

export type Heard = { [string]: number }
type Run = { wins: number, heard: Heard }

-- The line this person has for the player, or nil when there is nothing new.
function Talk.next(run: Run, who: string): Balance.Line?
	local lines = Balance.lines[who]
	local line = lines and lines[(run.heard[who] or 0) + 1]
	return if line and run.wins >= line.wins then line else nil
end

-- Says whether there was anything new to hear.
function Talk.hear(run: Run, who: string): boolean
	if not Talk.next(run, who) then
		return false
	end
	run.heard[who] = (run.heard[who] or 0) + 1
	return true
end

-- Whether a save may say this.
function Talk.valid(heard: any): boolean
	if type(heard) ~= "table" then
		return false
	end
	for who, count in heard do
		local lines = Balance.lines[who]
		if
			not lines
			or type(count) ~= "number"
			or count % 1 ~= 0
			or count < 1
			or count > #lines
		then
			return false
		end
	end
	return true
end

return Talk
