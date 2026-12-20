local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local rules = require(Storage.Shared.Balance)
local lobby = require(Storage.Shared.Lobby).new(rules)
local room = require(script.Parent.Room)
local buy = Instance.new("RemoteEvent")
buy.Name = "BuyUpgrade"
buy.Parent = Storage

local prompt = Instance.new("ProximityPrompt")
prompt.ObjectText = `Floor 2 · ${rules.elevatorCost}`
prompt.ActionText = "Repair and descend"
prompt.MaxActivationDistance = 7
prompt.RequiresLineOfSight = false
prompt.Parent = room.button

local sign = Instance.new("SurfaceGui")
sign.Face = Enum.NormalId.Back
sign.CanvasSize = Vector2.new(780, 165)
sign.Parent = room.lobby:WaitForChild("Lintel")
local price = Instance.new("TextLabel")
price.Size = UDim2.fromScale(1, 1)
price.BackgroundTransparency = 1
price.TextSize = 108
price.Font = Enum.Font.GothamMedium
price.TextColor3 = Color3.fromRGB(255, 229, 177)
price.Text = prompt.ObjectText
price.Parent = sign

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
player:SetAttribute("Cash", 0)
player:SetAttribute("Floor", 1)
local function characterRoot(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return humanoid.RootPart
end

buy.OnServerEvent:Connect(function(sender, upgrade)
	if sender == player and typeof(upgrade) == "string" and lobby:buy(upgrade) then
		player:SetAttribute(upgrade, true)
		player:SetAttribute("Cash", lobby.cash)
	end
end)

local coins: { [number]: Part } = {}
local function drop(id: number, lane: number)
	local coin = room.coinDrop()
	-- Split a double drop across the machine so both coins stay visible.
	local offset = if lane == 0 then math.random(-4, 4) else lane * math.random(1, 4)
	local target = Vector3.new(coin.Position.X + offset, 0.2, math.random(-5, -1))
	local tween = TweenService:Create(
		coin,
		TweenInfo.new(rules.coinFallSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = target }
	)
	tween.Completed:Once(function()
		if lobby.floor == 1 and not lobby.riding then
			coins[id] = coin
		else
			coin:Destroy()
		end
	end)
	tween:Play()
end

local passenger: BasePart? = nil
local start = room.rideStart
prompt.Triggered:Connect(function(sender)
	local root = characterRoot()
	if
		sender ~= player
		or not root
		or (root.Position - room.button.Position).Magnitude > prompt.MaxActivationDistance
	then
		return
	end
	if not lobby:pressElevator() then
		return
	end
	prompt.Enabled = false
	player:SetAttribute("Cash", lobby.cash)
	player:SetAttribute("Riding", true)
	for _, coin in coins do
		coin:Destroy()
	end
	table.clear(coins)
	passenger = root
	root.Anchored = true
	root.CFrame = start
end)

RunService.Heartbeat:Connect(function(dt)
	local root = characterRoot()
	if lobby.floor == 2 or (not root and not lobby.riding) then
		return
	end
	local drops = lobby:advance(dt)
	for index, id in drops do
		drop(id, if #drops == 1 then 0 elseif index % 2 == 1 then -1 else 1)
	end
	if lobby.riding or lobby.floor == 2 then
		local t = lobby.rideElapsed
		local door = rules.doorSeconds
		local progress = math.clamp((t - door) / (rules.rideSeconds - 2 * door), 0, 1)
		local closed = math.clamp(math.min(t, rules.rideSeconds - t) / door, 0, 1)
		room.move(progress, closed)
		if root then
			root.Anchored = true
			root.CFrame = start - Vector3.new(0, room.depth * progress, 0)
		end
		if lobby.floor == 2 then
			room.arrive()
			if root then
				root.Anchored = false
			end
			if passenger and passenger.Parent then
				passenger.Anchored = false
			end
			player:SetAttribute("Floor", 2)
			player:SetAttribute("Riding", false)
		end
	elseif root then
		for id, coin in coins do
			if (root.Position - coin.Position).Magnitude <= 5 and lobby:collect(id) then
				coins[id] = nil
				coin:Destroy()
				player:SetAttribute("Cash", lobby.cash)
			end
		end
	end
end)
