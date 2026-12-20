local Lobby = require("../src/shared/Lobby")
local rules = require("../src/shared/Balance")

-- Sweep up all landed coins together, buy as soon as possible, then walk to the lift.
local function simulate(order: { string }, sweep: number, walk: number): number
	local lobby = Lobby.new(rules)
	local pending: { number } = {}
	local nextBuy = 1
	local events = {}
	local readyAt: number? = nil
	local tickSeconds = 0.25
	for tick = 1, 600 / tickSeconds do
		local time = tick * tickSeconds
		for _, id in lobby:advance(tickSeconds) do
			pending[id] = time + rules.coinFallSeconds
		end
		if time % sweep == 0 and not readyAt then
			for id, landed in pending do
				if time >= landed then
					assert(lobby:collect(id), "lost pickup")
					pending[id] = nil
				end
			end
			local upgrade = order[nextBuy]
			if upgrade and lobby:buy(upgrade) then
				table.insert(events, `{upgrade} {time}s`)
				nextBuy += 1
			end
			if nextBuy > #order and lobby.cash >= rules.elevatorCost then
				readyAt = time + walk
			end
		end
		if time == readyAt then
			assert(lobby:pressElevator(), "fare rejected")
		end
		if lobby.floor == 2 then
			print(
				`Sweep every {sweep}s, walk {walk}s: {table.concat(events, ", ")} -> floor 2 at {time}s`
			)
			return time
		end
	end
	error("floor two unreachable within ten minutes")
end

for _, order in { { "speed", "quantity" }, { "quantity", "speed" } } do
	local arrival = simulate(order, 3, 4)
	assert(math.abs(arrival - 180) <= 20, "upgraded route outside three-minute target")
end
simulate({ "speed", "quantity" }, 6, 4)
simulate({}, 3, 4)
