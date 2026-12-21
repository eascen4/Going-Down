-- Draws the coins: out of the machine, onto the floor, and into the player. Asks the server for
-- each pickup, which checks it and pays.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Machine = require(script.Parent:WaitForChild("Machine"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local drop = Storage:WaitForChild("Drop") :: RemoteEvent
local collect = Storage:WaitForChild("Collect") :: RemoteEvent
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local RIM, FACE = rgb(196, 132, 30), rgb(255, 205, 70)
local GOLD_RIM, GOLD_FACE = rgb(255, 150, 20), rgb(255, 236, 130)
local FLAT = CFrame.Angles(0, 0, math.pi / 2)
local MOUTH = Vector3.new(Balance.mouth.x, 1.8, Balance.mouth.z - 0.3)
local BOUNCE, POP, FLY = 0.2, 0.13, 0.27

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
	rest: CFrame,
	phase: "wait" | "out" | "floor" | "taken",
	since: number,
	from: Vector3,
	side: Vector3,
}
local coins: { [number]: Coin } = {}

local folder = Instance.new("Folder")
folder.Name = "Coins"
folder.Parent = workspace

local function disc(width: number, height: number, color: Color3, neon: boolean): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, width, width)
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local function marker(): Part
	local part = disc(0.1, 0.1, FACE, false)
	part.Transparency = 1
	part.Parent = folder
	return part
end

local sparkle = Instance.new("ParticleEmitter")
sparkle.Color = ColorSequence.new(GOLD_FACE)
sparkle.LightEmission = 1
sparkle.LightInfluence = 0
sparkle.Size = NumberSequence.new(0.35, 0)
sparkle.Lifetime = NumberRange.new(0.5, 0.9)
sparkle.Speed = NumberRange.new(1, 3)
sparkle.SpreadAngle = Vector2.new(180, 180)
sparkle.Rate = 9

-- Coin value shows as a taller stack, one disc for each level. A golden coin is one big disc.
-- A heap that other coins joined grows taller and wider, up to a limit.
local function build(stack: number, golden: boolean, drops: number): ({ BasePart }, { CFrame })
	local heap = math.min(math.log(drops, 2), 5)
	local discs = (if golden then 1 else stack) + math.floor(heap)
	local width = (if golden then 1.9 else 1.15) * (1 + 0.16 * heap)
	local thick = (if golden then 0.32 else 0.22) * (1 + 0.08 * heap)
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	for level = 1, discs do
		local slip = if level == 1 then 0 else 0.08
		local at = CFrame.new(
			math.sin(level * 2.4) * slip,
			(level - 0.5) * (thick + 0.03),
			math.cos(level * 2.4) * slip
		) * FLAT
		table.insert(parts, disc(width, thick, if golden then GOLD_RIM else RIM, golden))
		table.insert(offsets, at)
		if level == discs then
			local color = if golden then GOLD_FACE else FACE
			table.insert(parts, disc(width * 0.8, thick + 0.04, color, golden))
			table.insert(offsets, at)
		end
	end
	if golden then
		sparkle:Clone().Parent = parts[1]
		local light = Instance.new("PointLight")
		light.Color = GOLD_FACE
		light.Range = 7
		light.Brightness = 1.2
		light.Parent = parts[1]
	end
	return parts, offsets
end

local moving: { BasePart }, places: { CFrame } = {}, {}
local function move(coin: Coin, to: CFrame)
	for index, part in coin.parts do
		table.insert(moving, part)
		table.insert(places, to * coin.offsets[index])
	end
end

-- Numbers and bursts. A fixed set, reused, so a big sweep can't flood a phone.
type Popup = {
	part: Part,
	gui: BillboardGui,
	label: TextLabel,
	stroke: UIStroke,
	scale: UIScale,
	spray: ParticleEmitter,
}
local popups: { Popup } = {}
for _ = 1, 18 do
	local part = marker()
	local spray = sparkle:Clone()
	spray.Enabled = false
	spray.Drag = 5
	spray.Lifetime = NumberRange.new(0.25, 0.5)
	spray.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 60)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = rgb(60, 28, 8)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	table.insert(popups, {
		part = part,
		gui = gui,
		label = label,
		stroke = stroke,
		scale = scale,
		spray = spray,
	})
end
local nextPopup = 0

local function celebrate(coin: Coin)
	nextPopup = nextPopup % #popups + 1
	local popup, golden = popups[nextPopup], coin.golden
	popup.part.Position = coin.rest.Position + Vector3.new(0, 0.6, 0)
	popup.label.Text = if golden then `GOLDEN! +{coin.value}` else `+{coin.value}`
	popup.label.TextSize = if golden then 36 else 26
	popup.label.TextColor3 = if golden then rgb(255, 214, 64) else rgb(255, 244, 205)
	popup.label.TextTransparency = 0
	popup.stroke.Transparency = 0
	popup.gui.StudsOffsetWorldSpace = Vector3.new(math.random() - 0.5, 0, 0)
	popup.gui.Enabled = true
	popup.scale.Scale = 0.3

	local seconds = if golden then 1.3 else 0.7
	local out = Enum.EasingDirection.Out
	local grow = TweenInfo.new(0.22, Enum.EasingStyle.Back, out)
	local rise = TweenInfo.new(seconds, Enum.EasingStyle.Quad, out)
	local fade =
		TweenInfo.new(seconds * 0.45, Enum.EasingStyle.Linear, out, 0, false, seconds * 0.55)
	local height = Vector3.new(0, if golden then 4 else 2.6, 0)
	TweenService:Create(popup.scale, grow, { Scale = 1 }):Play()
	TweenService:Create(popup.gui, rise, { StudsOffsetWorldSpace = height }):Play()
	TweenService:Create(popup.label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(popup.stroke, fade, { Transparency = 1 }):Play()

	popup.spray.Size = NumberSequence.new(if golden then 0.7 else 0.32, 0)
	popup.spray.Speed = if golden then NumberRange.new(10, 24) else NumberRange.new(6, 13)
	popup.spray:Emit(if golden then 45 else 8)
end

-- The circle on the floor that shows how far you reach.
local anchor = marker()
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

local function level(key: string): number
	return tonumber(player:GetAttribute(key)) or 1
end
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

-- The machine can't be heard on the floors underneath.
local hum = Sounds.hum(Machine.body)
local HUM_VOLUME = hum.Volume
local function below(): boolean
	return workspace.CurrentCamera.CFrame.Position.Y < 0
end

drop.OnClientEvent:Connect(function(list: { Info }, returned: boolean)
	local repairing = player:GetAttribute("RepairStarted") :: number?
	if repairing and workspace:GetServerTimeNow() < repairing + Balance.rideSeconds - 1 then
		return -- shaken out just before the repair
	end
	local now = os.clock()
	if not returned then
		local strength = ((level("coins") - 1) / 4 + (level("speed") - 1) / 3) / 2
		Machine.shake(Balance.rattleSeconds, strength)
		if not below() then
			Sounds.play("rattle", 0.95 + math.random() * 0.1, 0.6 + 0.5 * strength)
		end
		if #list > 0 and not below() then
			local landing = Balance.rattleSeconds + Balance.coinFlightSeconds * 0.8
			task.delay(landing, Sounds.play, "clink", 1.25 + math.random() * 0.2, 1)
		end
	end
	for index, info in list do
		-- A heap that grew, or a coin the server gave back, replaces what is there.
		local there = coins[info.id]
		if there and (there.phase == "wait" or there.phase == "out") then
			there.value = info.value
			continue
		elseif there then
			for _, part in there.parts do
				part:Destroy()
			end
		end
		local parts, offsets = build(level("value"), info.golden, info.drops)
		local turn = CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local coin: Coin = {
			value = info.value,
			golden = info.golden,
			parts = parts,
			offsets = offsets,
			rest = CFrame.new(info.x, 0.02, info.z) * turn,
			phase = if returned then "floor" else "wait",
			since = now + Balance.rattleSeconds + (index - 1) * 0.16 / #list,
			from = MOUTH + Vector3.new((math.random() - 0.5) * 3, 0, 0),
			side = Vector3.zero,
		}
		coins[info.id] = coin
		-- Waiting coins stay under the floor until the machine kicks.
		move(coin, if returned then coin.rest else CFrame.new(0, -20, 0))
		for _, part in parts do
			part.Parent = folder
		end
	end
end)

player:GetAttributeChangedSignal("RepairStarted"):Connect(function()
	for _, coin in coins do
		for _, part in coin.parts do
			part:Destroy()
		end
	end
	table.clear(coins)
end)

local function addTrail(coin: Coin)
	local part = coin.parts[1]
	local size = Vector3.new(0, if coin.golden then 0.6 else 0.28, 0)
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
	hum.Volume = if below() then 0 else HUM_VOLUME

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
		if coin.phase == "out" and t < flight then
			local k = t / flight
			local at = coin.from:Lerp(coin.rest.Position, k)
			local height = 3.2 + (coin.rest.Position - coin.from).Magnitude * 0.12
			at += Vector3.new(0, 4 * height * k * (1 - k), 0)
			move(coin, CFrame.new(at) * coin.rest.Rotation * CFrame.Angles((1 - k) * 14, 0, 0))
		elseif coin.phase == "out" then
			local k = math.min((t - flight) / BOUNCE, 1)
			move(coin, coin.rest + Vector3.new(0, 3 * k * (1 - k), 0))
			if k == 1 then
				coin.phase = "floor"
			end
		end

		local landed = coin.phase == "floor" or (coin.phase == "out" and t >= flight)
		if root and landed then
			local x, z = coin.rest.X - root.Position.X, coin.rest.Z - root.Position.Z
			if x * x + z * z <= shownReach * shownReach then
				table.insert(taken, id)
				coin.phase, coin.since, t = "taken", now, 0
				coin.side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6
				addTrail(coin)
				celebrate(coin)
			end
		end

		if coin.phase == "taken" then
			local top = coin.rest.Position + Vector3.new(0, if coin.golden then 3 else 1.8, 0)
			local spin = coin.rest.Rotation * CFrame.Angles(t * 22, 0, 0)
			if t < POP then
				local k = 1 - (1 - t / POP) ^ 2
				move(coin, CFrame.new(coin.rest.Position:Lerp(top, k)) * spin)
			elseif t < POP + FLY and root then
				local k = (t - POP) / FLY
				local at = top:Lerp(root.Position, k * k) + coin.side * math.sin(k * math.pi)
				move(coin, CFrame.new(at) * spin)
			else
				for _, part in coin.parts do
					part:Destroy()
				end
				coins[id] = nil
				Sounds.coin(coin.golden)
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
