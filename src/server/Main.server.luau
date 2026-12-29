-- Runs the floors for each player. The server owns coins, cash, levels and bulbs; clients only
-- draw them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage.Shared.Balance)
local FloorOne = require(Storage.Shared.FloorOne)
local FloorTwo = require(Storage.Shared.FloorTwo)
local FloorThree = require(Storage.Shared.FloorThree)
local FloorFour = require(Storage.Shared.FloorFour)
local Moments = require(Storage.Shared.Moments)
local Opening = require(Storage.Shared.Opening)
local Session = require(Storage.Shared.Session)
local Saves = require(Storage.Shared.Saves)
local Sweeper = require(Storage.Shared.Sweeper)
local PlayerStore = require(script.Parent.PlayerStore)
local Playtest = require(script.Parent.Playtest)
local Restart = require(Storage.Shared.Restart)
local Shop = require(Storage.Shared.Shop)
local Talk = require(Storage.Shared.Talk)
local Travel = require(Storage.Shared.Travel)
local Victory = require(script.Parent.Victory)

type Floor = typeof(FloorOne.new(Balance, math.random))
type Generator = typeof(FloorTwo.new(Balance.floorTwo, math.random))
type Luggage = typeof(FloorThree.new(Balance.floorThree, math.random))
type Badges = typeof(FloorFour.new(Balance.floorFour, math.random))
type Trip = typeof(Travel.new(4))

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
local sweep = remote("Sweep")
local rolled = remote("BadgeRolled")
local quickPaid = remote("QuickPaid")
local openingStarted = remote("OpeningStarted")
local floors: { [Player]: Floor } = {}
local generators: { [Player]: Generator } = {}
local luggage: { [Player]: Luggage } = {}
local trips: { [Player]: Trip } = {}
-- A jump from the playtest panel brings its own save, so these test starts don't apply.
local testCoins = if Playtest.moment
	then nil
	else Opening.testCoins(RunService:IsStudio(), workspace:GetAttribute("TestCoins"))
-- For testing: with TestCoins set, the attribute TestFloor (2, 3 or 4) starts Play on that floor, and 0
-- in the lobby after a first win, with TestTokens tokens.
local testFloor: any = workspace:GetAttribute("TestFloor")
-- And TestKeys starts with that many keys.
local testKeys: any = workspace:GetAttribute("TestKeys")
-- And TestBadges with that many kinds of badges, all but the commonest: the next roll likely adds it.
local testBadges: any = workspace:GetAttribute("TestBadges")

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
	player:SetAttribute("Sweeper", room.sweeper)
	-- In a new run the ghost is there already, but the gate is shut again.
	player:SetAttribute("GateOpen", room.sweeper and not room.locked)
	for _, upgrade in Balance.floorThree.upgrades do
		player:SetAttribute(upgrade.key, room:level(upgrade.key))
	end
end

local function publishBadges(player: Player, room: Badges)
	for _, upgrade in Balance.floorFour.upgrades do
		player:SetAttribute(upgrade.key, room:level(upgrade.key))
	end
	for _, badge in Balance.floorFour.badges do
		player:SetAttribute("badge_" .. badge.key, room:count(badge.key))
	end
	player:SetAttribute("Badge", room.worn)
	player:SetAttribute("AutoRoll", room.auto)
end

-- What outlasts a run. Set `Run` last: devices undo the old run when it changes.
local function publishRun(player: Player, run: Saves.Run)
	player:SetAttribute("Tokens", run.tokens)
	for _, item in Balance.restocker.items do
		player:SetAttribute(item.key, Shop.level(run, item.key))
	end
	for _, bulb in Balance.floorTwo.bulbs do
		player:SetAttribute("lit_" .. bulb.key, run.lit[bulb.key] == true)
	end
	for who in Balance.lines do
		local line = Talk.next(run, who)
		player:SetAttribute("says_" .. who, line and line.text)
	end
	player:SetAttribute("Run", run.wins)
end

-- Which floor the player is on, and whether the Teleport button may appear.
local function publishTrip(player: Player, trip: Trip)
	player:SetAttribute("Floor", trip.at)
	player:SetAttribute("Highest", trip.highest)
	player:SetAttribute("CanTravel", trip.highest > 1)
end

local function placeAt(root: BasePart, number: number)
	local spot = (Travel.place(number) :: Travel.Place).arrive
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(spot.x, spot.y, spot.z)
end

-- During a ride: standing still inside a floor's car.
local function holdInCar(root: BasePart, number: number)
	root.Anchored = true
	root.CFrame = CFrame.new(0, (Travel.place(number) :: Travel.Place).arrive.y, 26.6)
end

-- When each player's opening began, as reported by their device. Only the first report counts.
local reported: { [Player]: number } = {}
openingStarted.OnServerEvent:Connect(function(player)
	reported[player] = reported[player] or os.clock()
end)

local sessions: {
	[Player]: {
		store: PlayerStore.Handle,
		state: typeof(Saves.new()),
		ready: boolean,
		finished: boolean,
		-- From the moment a win is paid until the elevator has reached the lobby.
		rising: boolean,
	},
} =
	{}
local shuttingDown = false
-- Until when each player is watching the gate open, or riding down behind the doors.
local gateUntil: { [Player]: number } = {}

local function watching(player: Player): boolean
	return os.clock() < (gateUntil[player] or 0)
end

local function holdAtGate(root: BasePart)
	local stand = Balance.gate.stand
	root.Anchored = true
	root.CFrame = CFrame.new(stand.x, stand.y, stand.z)
end

local function checkpoint(player: Player, release: boolean)
	local session = sessions[player]
	if session then
		session.store.save(
			if session.finished then Saves.snapshot(session.state, os.time()) else nil,
			release
		)
	end
end

local function beginRide(player: Player, root: BasePart)
	local session = sessions[player]
	session.state.pending = true
	holdInCar(root, 1)
	player:SetAttribute("RepairStarted", workspace:GetServerTimeNow())
	publish(player, session.state.floor)
	checkpoint(player, false)
end

-- The second repair, on floor two. The machine upstairs keeps running.
local function beginLaterRide(player: Player, root: BasePart)
	holdInCar(root, 2)
	player:SetAttribute("LaterRepairStarted", workspace:GetServerTimeNow())
	publish(player, sessions[player].state.floor)
	checkpoint(player, false)
end

-- In a later run there are no films: whatever was just paid for is done at once. Says whether it was.
local function quick(player: Player): boolean
	local session = sessions[player]
	local state = session.state
	local number = Restart.quick(state)
	if not number then
		return false
	end
	player:SetAttribute("Repaired", true)
	publish(player, state.floor)
	if number == 4 then
		publishLuggage(player, state.luggage)
		publishTrip(player, state.trip)
	elseif number == 2 then
		drop:FireClient(player, {}, true, true) -- paying cleared the floor
	end
	quickPaid:FireClient(player, number)
	checkpoint(player, false)
	if number == 4 then
		return true
	end
	local root = rootOf(player)
	if root then
		root.Anchored = true
	end
	local seconds = Balance.quickRide.move
	gateUntil[player] = os.clock() + seconds
	-- Behind the shut doors.
	task.delay(seconds, function()
		if sessions[player] ~= session or session.state ~= state then
			return
		end
		publishTrip(player, state.trip)
		local now = rootOf(player)
		if now then
			placeAt(now, state.trip.at)
			now.Anchored = false
		end
	end)
	return true
end

-- Floor four's repair. The ride goes to the Night Guard.
local function beginDeepRide(player: Player, root: BasePart)
	holdInCar(root, 4)
	player:SetAttribute("DeepRepairStarted", workspace:GetServerTimeNow())
end

-- What the sweeper just did, for the player's device to draw.
local function showSweeper(player: Player, news: Sweeper.News, taken: number)
	local sweeper = sessions[player].state.sweeper
	local x, z = sweeper:pileAt()
	sweep:FireClient(player, {
		leg = news.leg,
		gathered = news.gathered,
		poured = news.poured,
		taken = taken,
		drops = sweeper.drops,
		x = x,
		z = z,
	})
end

local function ready(player: Player)
	local session = sessions[player]
	if
		not session
		or not Session.canStart(
			session.ready,
			session.finished,
			session.rising,
			floors[player] ~= nil
		)
	then
		return
	end
	local state = session.state
	local root = rootOf(player)
	if not root then
		return
	end
	floors[player] = state.floor
	generators[player] = state.generator
	trips[player] = state.trip
	if state.pending then
		state.floor.riding = true
		beginRide(player, root)
	elseif state.generator.riding then
		beginLaterRide(player, root)
	else
		root.Anchored = false
	end
	if state.luggage.sweeper then
		showSweeper(player, { leg = state.sweeper:leg(), gathered = {}, poured = 0 }, 0)
	end
end

remote("ViewFinished").OnServerEvent:Connect(function(player)
	local session = sessions[player]
	if session then
		session.finished = true
		ready(player)
	end
end)

-- The music button. The choice is saved with the rest.
remote("MusicOff").OnServerEvent:Connect(function(player, off: unknown)
	local session = sessions[player]
	if session and type(off) == "boolean" then
		session.state.musicOff = off
	end
end)

local function join(player: Player)
	if shuttingDown then
		return
	end
	local store = PlayerStore.open(player)
	if not store then
		return
	end
	if shuttingDown or not player.Parent then
		store.save(nil, true)
		return
	end
	local state = Saves.new(store.data)
	if testCoins and testFloor == 0 then
		state = Saves.new(Moments.save("lobby", os.time()))
		state.run.tokens = tonumber(workspace:GetAttribute("TestTokens")) or state.run.tokens
	end
	Restart.reach(state)
	Restart.quick(state)
	local away = if store.data then Saves.payAway(state, store.data, os.time()) else 0
	local session =
		{ store = store, state = state, ready = false, finished = false, rising = false }
	sessions[player] = session
	player:SetAttribute("MusicOff", state.musicOff)
	local returning = store.data ~= nil or testCoins ~= nil
	task.spawn(function()
		while sessions[player] == session do
			task.wait(Balance.saves.interval)
			if sessions[player] == session then
				checkpoint(player, false)
			end
		end
	end)
	local function seat(character: Model)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local floor = floors[player]
		local trip = trips[player]
		-- A win starts a new run, so not the one from joining.
		local current = session.state
		if session.rising and not trip then
			return -- a new body during his ending; the way up takes it along
		elseif floor and floor.riding then
			holdInCar(root, 1)
		elseif trip and current.generator.riding then
			holdInCar(root, 2)
		elseif trip and trip.at == 3 and watching(player) and player:GetAttribute("GatePaid") then
			holdAtGate(root)
		elseif trip and current.badges.riding then
			holdInCar(root, 4)
		elseif returning and not trip then
			placeAt(root, current.trip.at)
			root.Anchored = true
			ready(player)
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
	local room = state.luggage
	luggage[player] = room
	if testCoins and typeof(testKeys) == "number" then
		room.keys = testKeys
	end
	publishLuggage(player, room)
	publishBadges(player, state.badges)
	publishRun(player, state.run)
	local resting = {}
	for _, case in room.cases do
		table.insert(resting, case)
	end
	arrived:FireClient(player, resting)
	if returning then
		if testCoins and (testFloor == 2 or testFloor == 3 or testFloor == 4) then
			Saves.reach(state, testFloor)
			if typeof(testBadges) == "number" and testBadges > 0 then
				local levels, badges = {}, {}
				for _, upgrade in Balance.floorFour.upgrades do
					levels[upgrade.key] = 1
				end
				for index = 2, math.min(testBadges + 1, #Balance.floorFour.badges) do
					badges[Balance.floorFour.badges[index].key] = 1
				end
				state.badges:restore(levels, badges, Balance.floorFour.badges[2].key)
				Saves.share(state)
				publishBadges(player, state.badges)
			end
			publishLuggage(player, room)
		end
		if RunService:IsStudio() and workspace:GetAttribute("TestBoss") == true then
			-- For testing: straight to the Night Guard.
			if testCoins then
				Saves.reach(state, 4)
				publishLuggage(player, room)
			end
			state.trip:open(Balance.restart.floor)
			state.trip:ride(Balance.restart.floor)
		end
		state.floor.cash = testCoins or state.floor.cash
		player:SetAttribute("Away", if testCoins then 0 else away)
		seat(player.Character :: Model)
		publishGenerator(player, state.generator)
		publish(player, state.floor)
		publishTrip(player, state.trip)
		player:SetAttribute("Repaired", state.floor.floor == 2)
		session.ready = true
	end
	-- A new player, who sees the opening, has -1. The lobby is 0.
	player:SetAttribute("ResumeFloor", if returning then state.trip.at else -1)
	if returning then
		return
	end
	-- The machine stands still until the opening has shown it.
	local joined = os.clock()
	while os.clock() < Opening.machineAt(joined, reported[player], Balance.opening) do
		task.wait()
		if not player.Parent then
			return
		end
	end
	local floor, trip, generator = state.floor, state.trip, state.generator
	floors[player] = floor
	trips[player] = trip
	generators[player] = generator
	publishGenerator(player, generator)
	publish(player, floor)
	publishTrip(player, trip)
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
local function leave(player: Player)
	checkpoint(player, true)
	sessions[player] = nil
	floors[player] = nil
	generators[player] = nil
	luggage[player] = nil
	trips[player] = nil
	reported[player] = nil
	gateUntil[player] = nil
end
Players.PlayerRemoving:Connect(leave)
game:BindToClose(function()
	shuttingDown = true
	for player in sessions do
		leave(player)
	end
	PlayerStore.drain()
end)

-- The clock struck six. The pay and the new run are one save, so nobody can get only half of it.
function Victory.beaten(player: Player): boolean
	local session = sessions[player]
	local now = os.time()
	local after = session and Restart.beaten(session.state, now)
	if not session or not after then
		return false
	end
	session.state = Saves.new(after)
	session.rising = true
	-- Nothing of the hotel runs until the new run begins.
	floors[player], generators[player] = nil, nil
	luggage[player], trips[player] = nil, nil
	checkpoint(player, false)
	return true
end

-- Up to the lobby, where the new run begins. The device undoes the old run behind the white light.
function Victory.over(player: Player)
	local session, root = sessions[player], rootOf(player)
	if not session or not session.rising then
		return
	end
	local state = session.state
	if root then
		holdInCar(root, 0)
	end
	player:SetAttribute("NewRunStarted", workspace:GetServerTimeNow())
	for _, name in { "RepairStarted", "LaterRepairStarted", "DeepRepairStarted", "GatePaid" } do
		player:SetAttribute(name, nil)
	end
	player:SetAttribute("Repaired", false)
	floors[player], generators[player] = state.floor, state.generator
	luggage[player], trips[player] = state.luggage, state.trip
	publish(player, state.floor)
	publishGenerator(player, state.generator)
	publishLuggage(player, state.luggage)
	publishBadges(player, state.badges)
	drop:FireClient(player, state.floor:takeGrown(), true, true)
	arrived:FireClient(player, state.luggage.cases, true)
	publishTrip(player, state.trip)
	publishRun(player, state.run)
	showSweeper(player, { leg = state.sweeper:leg(), gathered = {}, poured = 0 }, 0)
	task.delay(Balance.newRun.seconds, function()
		if sessions[player] == session and session.state == state then
			session.rising = false
			local now = rootOf(player)
			if now then
				now.Anchored = false
			end
		end
	end)
end

-- In the lobby, the restocker sells his upgrades and people say their lines.
remote("BuyPerk").OnServerEvent:Connect(function(player, key: unknown, shownLevel: unknown)
	local trip, root = trips[player], rootOf(player)
	if
		typeof(key) ~= "string"
		or typeof(shownLevel) ~= "number"
		or not trip
		or trip.at ~= 0
		or trip.target
		or not root
	then
		return
	end
	local seller = Balance.restocker
	local away = root.Position - Vector3.new(seller.at.x, root.Position.Y, seller.at.z)
	local state = sessions[player].state
	-- A little further than the window stays open, for lag.
	if away.Magnitude <= seller.far + 4 and Shop.buy(state, key, shownLevel) then
		publish(player, state.floor)
		publishGenerator(player, state.generator)
		publishRun(player, state.run)
		checkpoint(player, false)
	end
end)
remote("Heard").OnServerEvent:Connect(function(player, who: unknown)
	local session, trip = sessions[player], trips[player]
	if session and trip and trip.at == 0 and typeof(who) == "string" then
		if Talk.hear(session.state.run, who) then
			publishRun(player, session.state.run)
		end
	end
end)

local buy = remote("BuyUpgrade")
local function canRepair(player: Player, number: number): boolean
	local trip = trips[player]
	return trip ~= nil
		and trip:canRepair(number)
		and sessions[player].finished
		and not watching(player)
end

-- The prompt on a floor's call button that repairs its elevator.
local function repairPrompt(floorName: string, number: number)
	local call = workspace
		:WaitForChild(floorName)
		:WaitForChild("Elevator")
		:WaitForChild("CallButton") :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Repair"
	prompt.ActionText = "Repair elevator"
	prompt.HoldDuration = Balance.repair.hold
	prompt.MaxActivationDistance = Balance.repairDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = call
	local function nearby(player: Player): BasePart?
		if not canRepair(player, number) then
			return nil
		end
		local root = rootOf(player)
		return if root
				and (root.Position - call.Position).Magnitude <= prompt.MaxActivationDistance
			then root
			else nil
	end
	return prompt, nearby
end

local repair, atRepair = repairPrompt("FloorOne", 1)
repair.PromptButtonHoldBegan:Connect(function(player)
	local floor = floors[player]
	if floor and atRepair(player) then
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
	local floor, root = floors[player], atRepair(player)
	if floor and root and floor:finishHold(os.clock(), Balance.repair) then
		if not quick(player) then
			beginRide(player, root)
		end
	end
end)

local later, atLater = repairPrompt("FloorTwo", 2)
later.PromptButtonHoldBegan:Connect(function(player)
	local generator = generators[player]
	if generator and atLater(player) then
		generator:beginHold(os.clock())
	end
end)
later.PromptButtonHoldEnded:Connect(function(player)
	local generator = generators[player]
	if generator then
		generator:endHold(os.clock())
	end
end)
later.Triggered:Connect(function(player)
	local floor, generator, root = floors[player], generators[player], atLater(player)
	if floor and generator and root and generator:finishHold(floor, os.clock(), Balance.repair) then
		if not quick(player) then
			beginLaterRide(player, root)
		end
	end
end)

-- Floor four's elevator: free, for whoever has enough different badges.
local deep, atDeep = repairPrompt("FloorFour", 4)
local function deepRoom(player: Player): (Badges?, BasePart?)
	local root = atDeep(player)
	if root then
		return sessions[player].state.badges, root
	end
	return nil, nil
end
deep.PromptButtonHoldBegan:Connect(function(player)
	local badges = deepRoom(player)
	if badges then
		badges:beginHold(os.clock())
	end
end)
deep.PromptButtonHoldEnded:Connect(function(player)
	local session = sessions[player]
	if session then
		session.state.badges:endHold(os.clock())
	end
end)
deep.Triggered:Connect(function(player)
	local badges, root = deepRoom(player)
	if badges and root and badges:finishHold(os.clock(), Balance.repair) then
		if not quick(player) then
			beginDeepRide(player, root)
		end
	end
end)

-- The lock on floor three's gate. Behind it waits the sweeper.
local lock = workspace
	:WaitForChild("FloorThree")
	:WaitForChild("Cage")
	:WaitForChild("Gate")
	:WaitForChild("LockPlate") :: BasePart
local unlock = Instance.new("ProximityPrompt")
unlock.Name = "Unlock"
unlock.ActionText = "Unlock the gate"
unlock.HoldDuration = Balance.repair.hold
unlock.MaxActivationDistance = Balance.floorThree.gateDistance
unlock.RequiresLineOfSight = false
unlock.Parent = lock
local function atGate(player: Player): BasePart?
	local root = rootOf(player)
	local near = root and (root.Position - lock.Position).Magnitude <= unlock.MaxActivationDistance
	return if near and canRepair(player, 3) then root else nil
end
unlock.PromptButtonHoldBegan:Connect(function(player)
	local room = luggage[player]
	if room and atGate(player) then
		room:beginHold(os.clock())
	end
end)
unlock.PromptButtonHoldEnded:Connect(function(player)
	local room = luggage[player]
	if room then
		room:endHold(os.clock())
	end
end)
unlock.Triggered:Connect(function(player)
	local room, root = luggage[player], atGate(player)
	if not (room and root and room:finishHold(os.clock(), Balance.repair)) then
		return
	end
	if quick(player) then
		return
	end
	local scene = Balance.gate
	-- Held still, beside the way out, while the device shows the gate opening.
	holdAtGate(root)
	gateUntil[player] = os.clock() + scene.seconds
	player:SetAttribute("GatePaid", workspace:GetServerTimeNow())
	publishLuggage(player, room)
	checkpoint(player, false)
	task.delay(scene.seconds, function()
		-- A replacement root may already be held before its Humanoid is ready.
		local character = player.Character
		local now = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now and trips[player] and trips[player].at == 3 and not trips[player].target then
			now.Anchored = false
		end
	end)
	-- Then the elevator comes back by itself, able to go one floor lower. Whoever leaves before
	-- that finds it waiting.
	local session = sessions[player]
	local state = session.state
	task.delay(scene.seconds + Balance.floorFour.elevatorSeconds, function()
		if sessions[player] == session and session.state == state then
			state.trip:open(4)
			publishTrip(player, state.trip)
			checkpoint(player, false)
		end
	end)
end)

remote("TakePile").OnServerEvent:Connect(function(player)
	local floor, trip, root = floors[player], trips[player], rootOf(player)
	if not floor or not trip or not root or trip.at ~= 1 or trip.target then
		return
	end
	local pos = root.Position
	local sweeper = sessions[player].state.sweeper
	local value = sweeper:take(pos.X, pos.Y, pos.Z)
	if value > 0 then
		player:SetAttribute("Cash", floor.cash)
		showSweeper(player, { leg = sweeper:leg(), gathered = {}, poured = 0 }, value)
	end
end)

-- The device shuts the doors while this waits, then opens them once it has moved the player.
local travel = Instance.new("RemoteFunction")
travel.Name = "Travel"
travel.Parent = Storage
travel.OnServerInvoke = function(player: Player, number: unknown): boolean
	local floor, trip, root = floors[player], trips[player], rootOf(player)
	if not floor or floor.riding or generators[player].riding or watching(player) then
		return false
	end
	if sessions[player].state.badges.riding or sessions[player].rising then
		return false
	end
	if not root or not trip or not trip:leave(number) then
		return false
	end
	root.Anchored = true
	task.wait(Balance.travel.close)
	if trips[player] ~= trip then
		return false
	end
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
		else
			local badges = sessions[player].state.badges
			if badges:buyAt(room, key, shownLevel, pos.X, pos.Y, pos.Z) then
				publishLuggage(player, room)
				publishBadges(player, badges)
			end
		end
	end
end)

-- Where the player's body is, unless a scene or the doors hold it.
local function spotOf(player: Player): FloorFour.Spot?
	local root = rootOf(player)
	if not root or root.Anchored then
		return nil
	end
	local pos = root.Position
	return { x = pos.X, y = pos.Y, z = pos.Z }
end

-- The badge counts at once. The device then shows the names sliding for as long as a roll takes.
local function showRoll(player: Player, floor: Floor, badges: Badges, roll: FloorFour.Roll)
	Saves.share(sessions[player].state)
	player:SetAttribute("Cash", floor.cash)
	rolled:FireClient(player, roll.badge.key, roll.new, badges:rollSeconds(), roll.chance)
	publishBadges(player, badges)
	local enough = roll.new and badges:kinds() == Balance.restart.badges
	if enough or (roll.new and roll.badge.oneIn >= 1000) then
		checkpoint(player, false) -- too much to lose to a stopped server
	end
end

-- The player's floor and badges, while they are on floor four.
local function atBadges(player: Player): (Floor?, Badges?)
	local floor, trip = floors[player], trips[player]
	if floor and trip and trip.at == 4 and not trip.target then
		return floor, sessions[player].state.badges
	end
	return nil, nil
end
remote("RollBadge").OnServerEvent:Connect(function(player)
	local floor, badges = atBadges(player)
	local roll = if floor and badges then badges:roll(floor, spotOf(player)) else nil
	if floor and badges and roll then
		showRoll(player, floor, badges, roll)
	end
end)
remote("AutoRollBadges").OnServerEvent:Connect(function(player, on: unknown)
	local _, badges = atBadges(player)
	if badges then
		badges:setAuto(on == true, spotOf(player))
		player:SetAttribute("AutoRoll", badges.auto)
	end
end)
-- Badges can be changed on any floor.
remote("WearBadge").OnServerEvent:Connect(function(player, key: unknown)
	local session = sessions[player]
	if
		session
		and floors[player]
		and typeof(key) == "string"
		and session.state.badges:wear(key)
	then
		Saves.share(session.state)
		publishBadges(player, session.state.badges)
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
	local refused, paid = {}, {}
	for _, id in ids do
		local coin = floor:coin(id)
		if coin then
			local pos = root and root.Position
			if pos and floor:canReach(id, pos.X, pos.Y, pos.Z) then
				floor:collect(id)
				table.insert(paid, coin)
			else
				table.insert(refused, coin)
			end
		end
	end
	player:SetAttribute("Cash", floor.cash)
	if #paid > 0 or #refused > 0 then
		collect:FireClient(player, paid, refused)
	end
end)

-- The end of a first ride down: into the new floor's car, held still until the player's device has
-- shown the doors opening and stepped back into the body.
local function reach(player: Player, trip: Trip, number: number, arrival: typeof(Balance.arrival))
	trip:ride(number)
	publishTrip(player, trip)
	local root = rootOf(player)
	if not root then
		return -- the next character starts outside the elevator
	end
	holdInCar(root, number)
	task.delay(arrival.stepBack + arrival.stepBackSeconds, function()
		root.Anchored = false
	end)
end

local function reachFloorTwo(player: Player, trip: Trip)
	local session = sessions[player]
	local arrival = Balance.arrival
	task.delay(arrival.stepBack + arrival.stepBackSeconds, function()
		if sessions[player] == session then
			session.state.pending = false
			checkpoint(player, false)
		end
	end)
	reach(player, trip, 2, arrival)
end

local function reachFloorThree(player: Player, trip: Trip)
	trip:open(3)
	reach(player, trip, 3, Balance.laterArrival)
	checkpoint(player, false)
end

-- Down with the Night Guard: his own script takes over from here.
local function reachGuard(player: Player, trip: Trip)
	Restart.reach(sessions[player].state)
	trip:ride(Balance.restart.floor)
	publishTrip(player, trip)
	local root = rootOf(player)
	if root then
		placeAt(root, trip.at)
		root.Anchored = false
	end
	checkpoint(player, false)
end

local function crank(player: Player, trip: Trip, dt: number)
	local generator, root = generators[player], rootOf(player)
	if not root or root.Anchored then
		return
	end
	local pos = root.Position
	if not FloorTwo.inZone(Balance.floorTwo, pos.X, pos.Y, pos.Z) then
		return
	end
	local finds = generator:crank(dt)
	if #finds > 0 then
		Saves.share(sessions[player].state)
		publishGenerator(player, generator)
		local keys, extras = {}, {}
		for _, find in finds do
			table.insert(if find.counted then keys else extras, find.bulb.key)
		end
		found:FireClient(player, keys, extras)
		if trip.highest < 2 then
			trip:open(2)
			checkpoint(player, false)
			publishTrip(player, trip)
		end
	end
end

local function runSweeper(player: Player, floor: Floor, dt: number)
	local sweeper = sessions[player].state.sweeper
	local before = sweeper.drops
	local news = sweeper:advance(dt)
	if Sweeper.changed(news, before, sweeper.drops) then
		showSweeper(player, news, 0)
	end
	if news.poured > 0 then
		player:SetAttribute("Cash", floor.cash)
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

local function runBadges(player: Player, floor: Floor, dt: number)
	local badges = sessions[player].state.badges
	local before = badges.auto
	local here = trips[player].at == 4 and not trips[player].target
	for _, roll in badges:advance(dt, floor, if here then spotOf(player) else nil) do
		showRoll(player, floor, badges, roll)
	end
	if badges.auto ~= before then
		player:SetAttribute("AutoRoll", badges.auto)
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
		if generators[player]:ride(dt) then
			reachFloorThree(player, trip)
		end
		if sessions[player].state.badges:ride(dt) then
			reachGuard(player, trip)
		end
		-- It sweeps wherever the player is.
		if luggage[player].sweeper and not watching(player) then
			runSweeper(player, floor, dt)
		end
		runBadges(player, floor, dt)
		if trip.at == 1 and not trip.target then
			local grown = floor:takeGrown()
			if #grown > 0 then
				drop:FireClient(player, grown, true)
			end
		elseif trip.at == 2 and not trip.target and not sessions[player].state.pending then
			crank(player, trip, dt)
		elseif trip.at == 3 and not trip.target and not watching(player) then
			sortLuggage(player, luggage[player], dt)
		end
	end
end)
