-- Runs the floors for each player. The server owns coins, cash, levels and bulbs; clients only
-- draw them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage.Shared.Balance)
local FloorOne = require(Storage.Shared.FloorOne)
local FloorTwo = require(Storage.Shared.FloorTwo)
local FloorThree = require(Storage.Shared.FloorThree)
local Opening = require(Storage.Shared.Opening)
local Travel = require(Storage.Shared.Travel)

type Floor = typeof(FloorOne.new(Balance, math.random))
type Generator = typeof(FloorTwo.new(Balance.floorTwo, math.random))
type Luggage = typeof(FloorThree.new(Balance.floorThree, math.random))
type Trip = typeof(Travel.new(2))

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = Storage
	return event
end
local drop = remote("Drop")
local collect = remote("Collect")
local found = remote("BulbFound")
local arrived = remote("LuggageArrived")
local swung = remote("LuggageSwing")
local openingStarted = remote("OpeningStarted")

local floors: { [Player]: Floor } = {}
local generators: { [Player]: Generator } = {}
local luggage: { [Player]: Luggage } = {}
local trips: { [Player]: Trip } = {}
local testCoins = Opening.testCoins(RunService:IsStudio(), workspace:GetAttribute("TestCoins"))
-- For testing: with TestCoins set, the attribute TestFloor = 3 starts Play in the lost luggage.
local testLuggage = testCoins ~= nil and workspace:GetAttribute("TestFloor") == 3

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end

-- Clients read everything they show from these attributes.
local function publish(player: Player, floor: Floor)
	player:SetAttribute("Cash", floor.cash)
	for _, upgrade in Balance.upgrades do
		player:SetAttribute(upgrade.key, floor:level(upgrade.key))
	end
end

local function publishGenerator(player: Player, generator: Generator)
	for _, upgrade in Balance.floorTwo.upgrades do
		player:SetAttribute(upgrade.key, generator:level(upgrade.key))
	end
	for _, bulb in Balance.floorTwo.bulbs do
		player:SetAttribute("bulb_" .. bulb.key, generator:count(bulb.key))
	end
end

local function publishLuggage(player: Player, room: Luggage)
	player:SetAttribute("Keys", room.keys)
	for _, upgrade in Balance.floorThree.upgrades do
		player:SetAttribute(upgrade.key, room:level(upgrade.key))
	end
end

-- Which floor the player is on, and whether the Teleport button may appear.
local function publishTrip(player: Player, trip: Trip)
	player:SetAttribute("Floor", trip.at)
	player:SetAttribute("CanTravel", trip.highest > 1)
end

local function placeAt(root: BasePart, number: number)
	local spot = if number == 3 then Balance.floorThree.arrive else Balance.floors[number].arrive
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(spot.x, spot.y, spot.z)
end

-- When each player's opening began, as reported by their device. Only the first report counts.
local reported: { [Player]: number } = {}
openingStarted.OnServerEvent:Connect(function(player)
	reported[player] = reported[player] or os.clock()
end)

local function join(player: Player)
	local function seat(character: Model)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local floor = floors[player]
		local trip = trips[player]
		if floor and floor.riding then
			root.Anchored = true
			root.CFrame = CFrame.new(0, 3, 26.6)
		elseif trip then
			-- After dying, come back at the elevator of the floor you were on.
			placeAt(root, trip.at)
		end
	end
	player.CharacterAdded:Connect(seat)
	-- Wait until the player's device has loaded, so the first coins are seen.
	while player.Presence ~= Enum.PlayerPresence.Connected or not player.Character do
		task.wait(0.1)
		if not player.Parent then
			return
		end
	end
	-- The machine stands still until the opening has shown it.
	local joined = os.clock()
	while
		not testCoins
		and os.clock() < Opening.machineAt(joined, reported[player], Balance.opening)
	do
		task.wait()
		if not player.Parent then
			return
		end
	end
	local floor = FloorOne.new(Balance, math.random)
	floor.cash = testCoins or floor.cash
	local trip = Travel.new(#Balance.floors)
	trips[player] = trip
	floors[player] = floor
	local generator = FloorTwo.new(Balance.floorTwo, math.random)
	generators[player] = generator
	publishGenerator(player, generator)
	local room = FloorThree.new(Balance.floorThree, math.random)
	luggage[player] = room
	publishLuggage(player, room)
	local resting = {}
	for _, case in room.cases do
		table.insert(resting, case)
	end
	arrived:FireClient(player, resting)
	publish(player, floor)
	if testLuggage then
		trip:ride(3)
		local root = rootOf(player)
		if root then
			placeAt(root, 3)
		end
	end
	publishTrip(player, trip)
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	floors[player] = nil
	generators[player] = nil
	luggage[player] = nil
	trips[player] = nil
	reported[player] = nil
end)

local buy = remote("BuyUpgrade")
local call =
	workspace:WaitForChild("FloorOne"):WaitForChild("Elevator"):WaitForChild("CallButton") :: BasePart
local repair = Instance.new("ProximityPrompt")
repair.Name = "Repair"
repair.ActionText = "Repair elevator"
repair.ObjectText = `{Balance.repairCost} coins`
repair.HoldDuration = Balance.repair.hold
repair.MaxActivationDistance = Balance.repairDistance
repair.RequiresLineOfSight = false
repair.Parent = call

local function nearby(player: Player): BasePart?
	local root = rootOf(player)
	return if root
			and (root.Position - call.Position).Magnitude <= repair.MaxActivationDistance
		then root
		else nil
end

repair.PromptButtonHoldBegan:Connect(function(player)
	local floor = floors[player]
	if floor and nearby(player) then
		floor:beginHold(os.clock())
	end
end)
repair.PromptButtonHoldEnded:Connect(function(player)
	local floor = floors[player]
	if floor then
		floor:endHold(os.clock())
	end
end)
repair.Triggered:Connect(function(player)
	local floor, root = floors[player], nearby(player)
	local trip = trips[player]
	if
		floor
		and root
		and trip
		and not trip.target
		and floor:finishHold(os.clock(), Balance.repair)
	then
		root.Anchored = true
		root.CFrame = CFrame.new(0, 3, 26.6)
		player:SetAttribute("RepairStarted", workspace:GetServerTimeNow())
		publish(player, floor)
	end
end)

-- The device shuts the doors while this waits, then opens them once it has moved the player.
local travel = Instance.new("RemoteFunction")
travel.Name = "Travel"
travel.Parent = Storage
travel.OnServerInvoke = function(player: Player, number: unknown): boolean
	local floor, trip, root = floors[player], trips[player], rootOf(player)
	if not floor or floor.riding or not root or not trip or not trip:leave(number) then
		return false
	end
	root.Anchored = true
	task.wait(Balance.travel.close)
	trip:arrive()
	if trip.at == 1 then
		-- The whole pile, before the doors open on it.
		drop:FireClient(player, floor:takeGrown(), true)
	end
	publishTrip(player, trip)
	local now = rootOf(player)
	if now then
		placeAt(now, trip.at)
		now.Anchored = false
	end
	return true
end

buy.OnServerEvent:Connect(function(player, key, shownLevel)
	if typeof(key) ~= "string" or typeof(shownLevel) ~= "number" then
		return
	end
	local floor, root = floors[player], rootOf(player)
	local generator, room = generators[player], luggage[player]
	if floor and generator and room and root then
		local pos = root.Position
		if floor:buyAt(key, shownLevel, pos.X, pos.Y, pos.Z) then
			publish(player, floor)
		elseif generator:buyAt(floor, key, shownLevel, pos.X, pos.Y, pos.Z) then
			publish(player, floor)
			publishGenerator(player, generator)
		elseif room:buyAt(key, shownLevel, pos.X, pos.Y, pos.Z) then
			publishLuggage(player, room)
		end
	end
end)

collect.OnServerEvent:Connect(function(player, ids)
	local floor = floors[player]
	if not floor or typeof(ids) ~= "table" or #ids > Balance.maxOnFloor then
		return
	end
	local trip = trips[player]
	-- Nobody picks up coins from another floor, or behind the doors.
	local root = if trip and trip.at == 1 and not trip.target then rootOf(player) else nil
	local refused = {}
	for _, id in ids do
		local coin = floor:coin(id)
		if coin then
			local pos = root and root.Position
			if pos and floor:canReach(id, pos.X, pos.Y, pos.Z) then
				floor:collect(id)
			else
				table.insert(refused, coin)
			end
		end
	end
	player:SetAttribute("Cash", floor.cash)
	if #refused > 0 then
		-- Put back coins the client took from too far away.
		drop:FireClient(player, refused, true)
	end
end)

-- The end of the first ride: into floor two's car, held still until the player's device has shown
-- the doors opening and stepped back into the body.
local function reachFloorTwo(player: Player, trip: Trip)
	trip:ride(2)
	publishTrip(player, trip)
	local root = rootOf(player)
	if not root then
		return -- the next character starts outside the elevator
	end
	root.Anchored = true
	root.CFrame = CFrame.new(0, Balance.floors[2].arrive.y, 26.6)
	local arrival = Balance.arrival
	task.delay(arrival.stepBack + arrival.stepBackSeconds, function()
		root.Anchored = false
	end)
end

local function crank(player: Player, trip: Trip, dt: number)
	local floor, generator, root = floors[player], generators[player], rootOf(player)
	if not root or root.Anchored then
		return
	end
	local pos = root.Position
	if not FloorTwo.inZone(Balance.floorTwo, pos.X, pos.Y, pos.Z) then
		return
	end
	local finds = generator:crank(dt)
	if #finds > 0 then
		floor.coinBoost, floor.luck = generator:coinBoost(), generator:luck()
		publishGenerator(player, generator)
		local keys, extras = {}, {}
		for _, find in finds do
			table.insert(if find.counted then keys else extras, find.bulb.key)
		end
		found:FireClient(player, keys, extras)
		if trip.highest < 2 then
			trip:open(2)
			publishTrip(player, trip)
		end
	end
end

local function sortLuggage(player: Player, room: Luggage, dt: number)
	local root = rootOf(player)
	local pos = if root and not root.Anchored then root.Position else nil
	local spot = if pos then { x = pos.X, y = pos.Y, z = pos.Z } else nil
	local news = room:advance(dt, spot)
	if #news.arrived > 0 then
		arrived:FireClient(player, news.arrived)
	end
	if news.swing then
		swung:FireClient(player, news.swing.hits)
		player:SetAttribute("Keys", room.keys)
	end
end

RunService.Heartbeat:Connect(function(dt)
	for player, floor in floors do
		local trip = trips[player]
		if not trip then
			continue
		end
		local riding = floor.riding
		-- The machine keeps going while the player is on another floor.
		for _, coins in floor:advance(dt) do
			drop:FireClient(player, coins, false)
		end
		if riding and not floor.riding then
			reachFloorTwo(player, trip)
		end
		if trip.at == 1 and not trip.target then
			local grown = floor:takeGrown()
			if #grown > 0 then
				drop:FireClient(player, grown, true)
			end
		elseif trip.at == 2 and not trip.target then
			crank(player, trip, dt)
		elseif trip.at == 3 and not trip.target then
			sortLuggage(player, luggage[player], dt)
		end
	end
end)
