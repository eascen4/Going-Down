-- Runs floor one for each player. The server owns coins, cash and levels; clients only draw them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage.Shared.Balance)
local FloorOne = require(Storage.Shared.FloorOne)
local Opening = require(Storage.Shared.Opening)

type Floor = typeof(FloorOne.new(Balance, math.random))

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = Storage
	return event
end
local drop = remote("Drop")
local collect = remote("Collect")
local openingStarted = remote("OpeningStarted")

local floors: { [Player]: Floor } = {}
local testCoins = Opening.testCoins(RunService:IsStudio(), workspace:GetAttribute("TestCoins"))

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

-- When each player's opening began, as reported by their device. Only the first report counts.
local reported: { [Player]: number } = {}
openingStarted.OnServerEvent:Connect(function(player)
	reported[player] = reported[player] or os.clock()
end)

local function join(player: Player)
	local function seat(character: Model)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local floor = floors[player]
		if floor and (floor.riding or floor.floor == 2) then
			root.Anchored = true
			root.CFrame = CFrame.new(0, 3, 26.6)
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
	floors[player] = floor
	publish(player, floor)
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	floors[player] = nil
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
	if floor and root and floor:finishHold(os.clock(), Balance.repair) then
		root.Anchored = true
		root.CFrame = CFrame.new(0, 3, 26.6)
		player:SetAttribute("RepairStarted", workspace:GetServerTimeNow())
		publish(player, floor)
	end
end)

buy.OnServerEvent:Connect(function(player, key, shownLevel)
	if typeof(key) ~= "string" or typeof(shownLevel) ~= "number" then
		return
	end
	local floor, root = floors[player], rootOf(player)
	if floor and root then
		local pos = root.Position
		if floor:buyAt(key, shownLevel, pos.X, pos.Y, pos.Z) then
			publish(player, floor)
		end
	end
end)

collect.OnServerEvent:Connect(function(player, ids)
	local floor = floors[player]
	if not floor or typeof(ids) ~= "table" or #ids > Balance.maxOnFloor then
		return
	end
	local root = rootOf(player)
	local allowed = floor:value("reach") + Balance.pickupSlack
	local refused = {}
	for _, id in ids do
		local coin = floor:coin(id)
		if coin then
			local away = if root
				then math.sqrt((root.Position.X - coin.x) ^ 2 + (root.Position.Z - coin.z) ^ 2)
				else math.huge
			if away <= allowed then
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

RunService.Heartbeat:Connect(function(dt)
	for player, floor in floors do
		for _, coins in floor:advance(dt) do
			drop:FireClient(player, coins, false)
		end
	end
end)
