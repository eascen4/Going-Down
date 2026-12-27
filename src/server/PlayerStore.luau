local Storage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Http = game:GetService("HttpService")
local Moments = require(Storage.Shared.Moments)
local Playtest = require(script.Parent.Playtest)
local Session = require(Storage.Shared.Session)
local Saves = require(Storage.Shared.Saves)
local rules = require(Storage.Shared.Balance).saves
local studio = RunService:IsStudio()
local PlayerStore = {}
local active = 0

export type Handle = { data: Saves.Data?, save: (Saves.Data?, boolean) -> () }
function PlayerStore.open(player: Player): Handle?
	local id = Http:GenerateGUID(false)
	local userId = player.UserId
	local key = "User_" .. userId
	local sandbox = studio
		and (
			Playtest.moment ~= nil
			or workspace:GetAttribute("TestSaves") ~= true
			or workspace:GetAttribute("TestCoins") ~= nil
		)
	local memory: Session.Record? = nil
	-- Rehearse an interrupted descent without touching either data store.
	-- True is the ride to floor two, 2 the ride to floor three. 3 is a save with the sweeper.
	-- TestAway is that save too, made this many minutes ago.
	local paid = workspace:GetAttribute("TestPaidRepair")
	local away = workspace:GetAttribute("TestAway")
	if typeof(away) == "number" then
		paid = 3
	end
	local moment = Playtest.moment
	if moment then
		local data = Moments.save(moment, os.time())
		memory = if data then { version = 1, expires = 0, data = data } else nil
	elseif sandbox and (paid == true or paid == 2 or paid == 3) then
		local sample = Saves.new()
		local savedAt = os.time() - (if typeof(away) == "number" then math.round(away * 60) else 0)
		if paid == true then
			sample.pending = true
		elseif paid == 3 then
			Saves.reach(sample, 3)
			sample.luggage.sweeper = true
		else
			Saves.reach(sample, 2)
			sample.generator.riding = true
		end
		memory = { version = 1, expires = 0, data = Saves.snapshot(sample, savedAt) }
	end
	local function update(transform: (any) -> Session.Record?, loading: boolean): Session.Record?
		for attempt = 1, rules.attempts do
			if attempt > 1 then
				task.wait(rules.retry)
			end
			local ok, result = pcall(function()
				if sandbox then
					local nextRecord = transform(memory)
					if nextRecord then
						memory = nextRecord
					end
					return nextRecord
				end
				local store = game:GetService("DataStoreService")
					:GetDataStore(if studio then "StudioProgress" else "PlayerProgress")
				return store:UpdateAsync(key, function(old)
					return transform(old), { userId }
				end)
			end)
			if ok and (result or not loading) then
				return result
			end
			if not ok then
				warn("Player save request failed", userId, result)
			end
		end
		return nil
	end
	active += 1
	local record = update(function(old)
		return Session.claim(old, id, os.time())
	end, true)
	if not record then
		active -= 1
		player:Kick("We couldn't load your save. Please rejoin to try again.")
		return nil
	end
	local busy, queued, closing = false, false, false
	local latest: Saves.Data? = record.data
	-- One writer per player. Coalesce requests during a write, always finishing with the exit snapshot.
	local function save(data: Saves.Data?, release: boolean)
		if closing then
			return
		end
		latest = data or latest
		closing = release
		queued = true
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			while queued do
				queued = false
				local snapshot, final = latest, closing
				local saved = update(function(old)
					return Session.write(old, id, snapshot, os.time(), final)
				end, false)
				if not saved then
					warn("Could not commit player save", userId)
					if not final and not closing then
						player:Kick("We couldn't save your progress. Please rejoin to reconnect.")
					end
				end
				if final then
					active -= 1
				end
			end
			busy = false
		end)
	end
	return { data = record.data, save = save }
end

function PlayerStore.drain()
	while active > 0 do
		task.wait()
	end
end

return PlayerStore
