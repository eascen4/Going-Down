-- Draws the coins: out of the machine, onto the floor, and into the player. Asks the server for
-- each pickup, which checks it and pays.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local CoinLooks = require(Storage.Shared:WaitForChild("CoinLooks"))
local CoinMotion = require(script.Parent:WaitForChild("CoinMotion"))
local Machine = require(script.Parent:WaitForChild("Machine"))
local PickupModels = require(script.Parent:WaitForChild("PickupModels"))
local Popups = require(script.Parent:WaitForChild("Popups"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local drop = Storage:WaitForChild("Drop") :: RemoteEvent
local collect = Storage:WaitForChild("Collect") :: RemoteEvent
local sweep = Storage:WaitForChild("Sweep") :: RemoteEvent
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local FACE, GOLD_FACE = rgb(255, 205, 70), rgb(255, 236, 130)
local MOUTH = Vector3.new(Balance.mouth.x, 1.8, Balance.mouth.z - 0.3)
local SLIDE = 0.35

type Info = {
	id: number,
	x: number,
	z: number,
	value: number,
	golden: boolean,
	drops: number,
}
type Coin = {
	value: number,
	golden: boolean,
	parts: { BasePart },
	offsets: { CFrame },
	-- Its half width and height if it is one coin, which lands on its edge. Stacks don't.
	radius: number?,
	height: number,
	rest: CFrame,
	at: CFrame,
	size: number,
	phase: "wait" | "out" | "floor" | "taken" | "swept",
	since: number,
	from: Vector3,
	side: Vector3,
}
local coins: { [number]: Coin } = {}
local pending: { [number]: boolean } = {}

local folder = Instance.new("Folder")
folder.Name = "Coins"
folder.Parent = workspace

local function level(key: string): number
	return tonumber(player:GetAttribute(key)) or 1
end

local function build(coin: Coin, drops: number)
	local name, size = CoinLooks.pick(level("value"), coin.golden, drops)
	local parts, offsets = PickupModels.make(name, size)
	local rim = parts[1]
	for _, part in parts do
		rim = if part.Size.X > rim.Size.X then part else rim
	end
	coin.parts, coin.offsets, coin.size = parts, offsets, 1
	coin.radius = if name == "Coin" or name == "GoldenCoin" then rim.Size.X / 2 else nil
	coin.height = rim.Size.Y
	if coin.golden then
		Popups.sparkle:Clone().Parent = rim
		local light = Instance.new("PointLight")
		light.Color = GOLD_FACE
		light.Range = 7
		light.Brightness = 1.2
		light.Parent = rim
	end
	for _, part in parts do
		part.CFrame = CFrame.new(0, -10, 0) -- hidden between the floors until a frame places it
		part.Parent = folder
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}
local function move(coin: Coin, to: CFrame)
	coin.at = to
	for index, part in coin.parts do
		table.insert(moving, part)
		table.insert(places, to * coin.offsets[index])
	end
end
local function resize(coin: Coin, size: number)
	-- In steps, because resizing a part costs more than moving it.
	local share = size / coin.size
	if math.abs(share - 1) < 0.04 then
		return
	end
	coin.size = size
	for index, part in coin.parts do
		part.Size *= share
		local offset = coin.offsets[index]
		coin.offsets[index] = offset.Rotation + offset.Position * share
	end
end

-- The circle on the floor that shows how far you reach.
local anchor = Instance.new("Part")
anchor.Size = Vector3.one * 0.1
anchor.Transparency = 1
anchor.Anchored = true
anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
anchor.CastShadow = false
anchor.Parent = folder
local function circle(transparency: number): CylinderHandleAdornment
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = anchor
	ring.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	ring.Height = 0.02
	ring.Color3 = rgb(255, 196, 96)
	ring.Transparency = transparency
	ring.Parent = anchor
	return ring
end
local fill, edge = circle(0.9), circle(0.35)

local function reach(): number
	for _, upgrade in Balance.upgrades do
		if upgrade.key == "reach" then
			return upgrade.values[level("reach")]
		end
	end
	error("no reach upgrade")
end
local shownReach, pulse = reach(), 0
player:GetAttributeChangedSignal("reach"):Connect(function()
	pulse = if level("reach") > 1 then 1 else 0
end)

-- The machine can't be heard on the other floors.
local hum = Sounds.hum(Machine.body)
local HUM_VOLUME = hum.Volume
local function elsewhere(): boolean
	local height = workspace.CurrentCamera.CFrame.Position.Y
	return height < 0 or height > 30
end

local function clear()
	for _, coin in coins do
		for _, part in coin.parts do
			part:Destroy()
		end
	end
	table.clear(coins)
	table.clear(pending)
end

-- `fresh` starts a new run: whatever lies here is gone.
local function showDrops(list: { Info }, returned: boolean, fresh: boolean?, refused: boolean?)
	if fresh then
		clear()
	end
	local repairing = player:GetAttribute("RepairStarted") :: number?
	if repairing and workspace:GetServerTimeNow() < repairing + Balance.rideSeconds - 1 then
		return -- shaken out just before the repair
	end
	local now = os.clock()
	if not returned then
		local strength = ((level("coins") - 1) / 4 + (level("speed") - 1) / 3) / 2
		Machine.shake(Balance.rattleSeconds, strength)
		if not elsewhere() then
			Sounds.play("rattle", 0.95 + math.random() * 0.1, 0.6 + 0.5 * strength, 1)
		end
		if #list > 0 and not elsewhere() then
			local landing = Balance.rattleSeconds + Balance.coinFlightSeconds * 0.8
			task.delay(landing, Sounds.play, "clink", 1.25 + math.random() * 0.2, 1, 1)
		end
	end
	for index, info in list do
		-- A heap that grew, or a coin the server gave back, replaces what is there.
		if not CoinLooks.showDrop(pending[info.id] == true, refused == true) then
			continue
		end
		pending[info.id] = nil
		local there = coins[info.id]
		if there and (there.phase == "wait" or there.phase == "out") then
			-- Still on its way: it carries on as the bigger heap.
			for _, part in there.parts do
				part:Destroy()
			end
			there.value = info.value
			there.golden = info.golden
			build(there, info.drops)
			continue
		elseif there then
			for _, part in there.parts do
				part:Destroy()
			end
		end
		local turn = CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local rest = CFrame.new(info.x, 0.02, info.z) * turn
		local coin: Coin = {
			value = info.value,
			golden = info.golden,
			parts = {},
			offsets = {},
			radius = nil,
			height = 0,
			rest = rest,
			at = rest,
			size = 1,
			phase = if returned then "floor" else "wait",
			since = now + Balance.rattleSeconds + (index - 1) * 0.16 / #list,
			from = MOUTH + Vector3.new((math.random() - 0.5) * 3, 0, 0),
			side = Vector3.zero,
		}
		coins[info.id] = coin
		-- Waiting coins stay under the floor until the machine kicks.
		build(coin, info.drops)
		if returned then
			move(coin, coin.rest)
		end
	end
end
drop.OnClientEvent:Connect(showDrops)

-- Show the value the server actually paid, even if the heap grew on the way.
collect.OnClientEvent:Connect(function(paid: { Info }, refused: { Info })
	for _, info in paid do
		if pending[info.id] then
			pending[info.id] = nil
			local text = if info.golden then `GOLDEN! +{info.value}` else `+{info.value}`
			Popups.show(Vector3.new(info.x, 0.62, info.z), text, info.golden)
		end
	end
	if #refused > 0 then
		showDrops(refused, true, false, true)
	end
end)

-- What the sweeper's broom gathers slides into its pile.
sweep.OnClientEvent:Connect(function(news: { gathered: { number }, x: number, z: number })
	for _, id in news.gathered do
		pending[id] = nil
		local coin = coins[id]
		if coin and coin.phase ~= "taken" then
			coin.phase, coin.since = "swept", os.clock()
			coin.side = Vector3.new(news.x, 0.1, news.z)
		end
	end
end)

player:GetAttributeChangedSignal("RepairStarted"):Connect(clear)

local function addTrail(coin: Coin)
	local part = coin.parts[1]
	local size = Vector3.new(if coin.golden then 0.6 else 0.28, 0, 0)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = size, -size
	top.Parent, bottom.Parent = part, part
	local streak = Instance.new("Trail")
	streak.Attachment0 = top
	streak.Attachment1 = bottom
	streak.FaceCamera = true
	streak.Lifetime = 0.22
	streak.LightEmission = 0.8
	streak.LightInfluence = 0
	streak.Color = ColorSequence.new(if coin.golden then GOLD_FACE else FACE)
	streak.Transparency = NumberSequence.new(0.25, 1)
	streak.WidthScale = NumberSequence.new(1, 0)
	streak.Parent = part
end

RunService.PreRender:Connect(function(dt)
	local now = os.clock()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
	if player:GetAttribute("InScene") or (player:GetAttribute("Floor") or 1) ~= 1 then
		root = nil -- no sweeping, and no circle on the floor, during scenes or on other floors
	end
	hum.Volume = if elsewhere() then 0 else HUM_VOLUME

	pulse = math.max(0, pulse - dt * 1.2)
	shownReach += (reach() - shownReach) * math.min(1, dt * 7)
	fill.Visible, edge.Visible = root ~= nil, root ~= nil
	if root then
		anchor.CFrame = CFrame.new(root.Position.X, 0.1, root.Position.Z)
		fill.Radius, edge.Radius = shownReach, shownReach
		fill.Transparency = 0.9 - 0.35 * pulse
		edge.InnerRadius = shownReach - 0.1 - 0.35 * pulse
	end

	local taken = {}
	for id, coin in coins do
		local t = now - coin.since
		local flight = Balance.coinFlightSeconds
		if coin.phase == "wait" and t >= 0 then
			coin.phase = "out"
		end
		if coin.phase == "out" then
			local radius = coin.radius
			if radius then
				move(coin, CoinMotion.spill(t, coin.from, coin.rest.Position, radius, coin.height))
			else
				move(coin, CoinMotion.toss(t, coin.from, coin.rest))
			end
			if t >= CoinMotion.settled then
				coin.phase = "floor"
			end
		end

		-- It can be picked up from the moment it touches the floor, also while it still wobbles.
		local landed = coin.phase == "floor" or (coin.phase == "out" and t >= flight)
		if root and landed then
			local x, z = coin.rest.X - root.Position.X, coin.rest.Z - root.Position.Z
			if x * x + z * z <= shownReach * shownReach then
				pending[id] = true
				table.insert(taken, id)
				coin.phase, coin.since, t = "taken", now, 0
				coin.rest = coin.at
				coin.side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
				addTrail(coin)
			end
		end

		if coin.phase == "swept" then
			local k = t / SLIDE
			if k < 1 then
				move(coin, CFrame.new(coin.rest.Position:Lerp(coin.side, k)) * coin.at.Rotation)
			else
				for _, part in coin.parts do
					part:Destroy()
				end
				coins[id] = nil
			end
		end

		if coin.phase == "taken" then
			local at: CFrame?, size = nil, 0
			if root then
				local camera = workspace.CurrentCamera.CFrame.Position
				at, size =
					CoinMotion.collect(t, coin.rest, root.Position, coin.side, coin.golden, camera)
			end
			if at then
				-- A stack or heap is big enough already, so it only shrinks.
				resize(coin, if coin.radius then size else math.min(size, 1))
				move(coin, at)
			else
				for _, part in coin.parts do
					part:Destroy()
				end
				coins[id] = nil
				Sounds.coin(coin.golden)
				if root then
					Popups.arrive(root.Position + Vector3.new(0, 0.35, 0), coin.golden)
				end
			end
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
	if #taken > 0 then
		collect:FireServer(taken)
	end
end)
