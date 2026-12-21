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
	-- Wait until the player's device has loaded, so the first coins are seen.
	while player.Presence ~= Enum.PlayerPresence.Connected or not player.Character do
		task.wait(0.1)
		if not player.Parent then
			return
		end
	end
	-- The machine stands still until the opening has shown it.
	local joined = os.clock()
	while os.clock() < Opening.machineAt(joined, reported[player], Balance.opening) do
		task.wait()
		if not player.Parent then
			return
		end
	end
	local floor = FloorOne.new(Balance, math.random)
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

local wall = workspace:WaitForChild("FloorOne"):WaitForChild("UpgradeWall")
for index, upgrade in Balance.upgrades do
	local button = wall:WaitForChild(`Panel{index}`):WaitForChild("Button") :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Buy"
	prompt.ObjectText = upgrade.name
	prompt.ActionText = "Buy"
	prompt.MaxActivationDistance = Balance.buyDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = button
	prompt.Triggered:Connect(function(player)
		local floor, root = floors[player], rootOf(player)
		if
			floor
			and root
			and (root.Position - button.Position).Magnitude <= Balance.buyDistance + 4
			and floor:buy(upgrade.key)
		then
			publish(player, floor)
		end
	end)
end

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
