-- Starting a session and the pure UpdateAsync transforms. A nil transform cancels the write.
local Saves = require("./Saves")
local Balance = require("./Balance")
local Session = {}
export type Record = { version: number, owner: string?, expires: number, data: Saves.Data? }

-- During a paid ending there is no active floor, but the new run must wait for the lobby.
function Session.canStart(
	ready: boolean,
	finished: boolean,
	rising: boolean,
	active: boolean
): boolean
	return ready and finished and not rising and not active
end

local function valid(old: any): boolean
	return type(old) == "table"
		and old.version == 1
		and type(old.expires) == "number"
		and (old.owner == nil or type(old.owner) == "string")
		and (old.data == nil or Saves.valid(old.data))
end

function Session.claim(old: any, id: string, now: number): Record?
	if old ~= nil and (not valid(old) or (old.owner and old.owner ~= id and old.expires > now)) then
		return nil
	end
	return {
		version = 1,
		owner = id,
		expires = now + Balance.saves.lease,
		data = if old then old.data else nil,
	}
end

function Session.write(
	old: any,
	id: string,
	data: Saves.Data?,
	now: number,
	release: boolean
): Record?
	if not valid(old) or old.owner ~= id or (data and not Saves.valid(data)) then
		return nil
	end
	return {
		version = 1,
		owner = if release then nil else id,
		expires = now + Balance.saves.lease,
		data = data or old.data,
	}
end

return Session
