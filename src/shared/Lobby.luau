type Rules = {
	read dropSeconds: number,
	read fastDropSeconds: number,
	read coinsPerDrop: number,
	read extraCoinsPerDrop: number,
	read coinValue: number,
	read speedCost: number,
	read quantityCost: number,
	read elevatorCost: number,
	read rideSeconds: number,
}

local Lobby = {}

function Lobby.new(rules: Rules)
	local state = { cash = 0, floor = 1, riding = false, rideElapsed = 0 }
	local speed, quantity = false, false
	local elapsed, lastId = 0, 0
	local available: { [number]: boolean } = {}

	function state:advance(seconds: number): { number }
		local drops = {}
		if state.riding then
			state.rideElapsed += seconds
			if state.rideElapsed >= rules.rideSeconds then
				state.floor = 2
				state.riding = false
			end
		elseif state.floor == 1 then
			elapsed += seconds
			local interval = if speed then rules.fastDropSeconds else rules.dropSeconds
			while elapsed >= interval do
				elapsed -= interval
				for _ = 1, rules.coinsPerDrop + (if quantity then rules.extraCoinsPerDrop else 0) do
					lastId += 1
					available[lastId] = true
					table.insert(drops, lastId)
				end
			end
		end
		return drops
	end

	function state:collect(id: number): boolean
		if not available[id] then
			return false
		end
		available[id] = nil
		state.cash += rules.coinValue
		return true
	end

	function state:buy(upgrade: string): boolean
		if state.riding or state.floor ~= 1 then
			return false
		end
		if upgrade == "speed" and not speed and state.cash >= rules.speedCost then
			state.cash -= rules.speedCost
			speed = true
		elseif upgrade == "quantity" and not quantity and state.cash >= rules.quantityCost then
			state.cash -= rules.quantityCost
			quantity = true
		else
			return false
		end
		return true
	end

	function state:pressElevator(): boolean
		if state.riding or state.floor ~= 1 or state.cash < rules.elevatorCost then
			return false
		end
		state.cash -= rules.elevatorCost
		state.riding = true
		table.clear(available)
		return true
	end

	return state
end

return Lobby
