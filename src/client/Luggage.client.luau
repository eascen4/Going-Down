-- The lost luggage on the player's device: cases sliding in, the wrench, the hits, the bursts and the
-- keys. The server decides what is hit and what it pays; this only shows it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorThree = require(Storage.Shared:WaitForChild("FloorThree"))
local rig = require(script.Parent:WaitForChild("Rig"))
local Belongings = require(script.Parent:WaitForChild("Belongings"))
local Popups = require(script.Parent:WaitForChild("Popups"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local arrived = Storage:WaitForChild("LuggageArrived") :: RemoteEvent
local swung = Storage:WaitForChild("LuggageSwing") :: RemoteEvent
local models = Storage:WaitForChild("Luggage")
local player = Players.LocalPlayer
local rules = Balance.floorThree

local rgb = Color3.fromRGB
local FLOOR = rules.room.bottom
local GLOW = rgb(255, 178, 84)

local function here(): boolean
	return player:GetAttribute("Floor") == 3 and not player:GetAttribute("InScene")
end
local function rootNow(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end

-- Health bars -------------------------------------------------------------------------------------
-- One appears over a case at its first hit, and fades when you leave the case alone.
type Bar = {
	spot: Attachment,
	board: BillboardGui,
	gui: CanvasGroup,
	fill: Frame,
	lost: Frame,
	share: number,
	quiet: number,
}
local function strip(parent: Instance, color: Color3): Frame
	local item = Instance.new("Frame")
	item.Size = UDim2.fromScale(1, 1)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.Parent = parent
	return item
end
local function newBar(model: Model, wide: number): Bar
	local at, size = model:GetBoundingBox()
	local half = (
		math.abs(at.RightVector.Y) * size.X
		+ math.abs(at.UpVector.Y) * size.Y
		+ math.abs(at.LookVector.Y) * size.Z
	) / 2
	local spot = Instance.new("Attachment")
	spot.Parent = workspace.Terrain
	spot.WorldPosition = at.Position + Vector3.new(0, half + 0.8, 0)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(wide, 0.22 + 0.05 * wide)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Parent = spot
	local gui = Instance.new("CanvasGroup")
	gui.Size = UDim2.fromScale(1, 1)
	gui.BackgroundColor3 = rgb(84, 72, 60)
	gui.BorderSizePixel = 0
	gui.Parent = board
	local edge = Instance.new("UIPadding")
	local gap = UDim.new(0.16, 0)
	edge.PaddingTop, edge.PaddingBottom = gap, gap
	edge.PaddingLeft, edge.PaddingRight = UDim.new(0.02, 0), UDim.new(0.02, 0)
	edge.Parent = gui
	-- What the last hit took stays pale for a moment before it drains.
	local lost = strip(gui, rgb(255, 240, 208))
	local fill = strip(gui, rgb(232, 158, 58))
	return { spot = spot, board = board, gui = gui, fill = fill, lost = lost, share = 1, quiet = 0 }
end
local function drain(bar: Bar, left: number, dt: number)
	bar.quiet += dt
	bar.board.Enabled = not player:GetAttribute("InScene")
	bar.fill.Size = UDim2.fromScale(left, 1)
	if bar.quiet > 0.15 then
		bar.share += (left - bar.share) * math.min(1, dt * 12)
	end
	bar.lost.Size = UDim2.fromScale(bar.share, 1)
	bar.gui.GroupTransparency = math.clamp((bar.quiet - 3) / 0.5, 0, 1)
end

-- The cases --------------------------------------------------------------------------------------
type Bag = {
	model: Model,
	look: string,
	kind: string,
	-- Big suitcases are the ordinary ones, enlarged.
	size: number,
	rest: CFrame,
	since: number,
	sliding: boolean,
	-- 0 when whole, 1 when about to burst.
	hurt: number,
	-- Seconds since the last hit, and which way it knocked the case.
	hit: number,
	lean: Vector3,
	settled: CFrame,
	-- The gap that opens and glows as it gives way.
	seam: BasePart?,
	seamSize: Vector3,
	seamColor: Color3,
	seamMaterial: Enum.Material,
	locked: boolean,
	bar: Bar?,
}
local bags: { [number]: Bag } = {}
local folder = Instance.new("Folder")
folder.Name = "Luggage"
folder.Parent = workspace

local top = Vector3.new(rules.chuteTop.x, rules.chuteTop.y, rules.chuteTop.z)
local foot = Vector3.new(rules.chuteEnd.x, rules.chuteEnd.y, rules.chuteEnd.z)

local function gild(model: Model)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and (part.Name == "Body" or part.Name == "Corner") then
			part.Color = rgb(236, 176, 62)
			part.Material = Enum.Material.Foil
		end
	end
	local body = model:FindFirstChild("Body") :: BasePart
	Popups.sparkle:Clone().Parent = body
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 208, 110)
	light.Range = 9
	light.Brightness = 1.6
	light.Parent = body
end

arrived.OnClientEvent:Connect(function(list: { FloorThree.Case })
	for _, case in list do
		local model = models:WaitForChild(case.look):Clone() :: Model
		if case.kind == "golden" then
			gild(model)
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				-- You can walk through luggage, except the heavy trunk.
				part.CanCollide = part.CanCollide and case.kind == "trunk"
				part.CanQuery = false
			end
		end
		local size = if case.kind == "big" then rules.bigSize else 1
		local rest = CFrame.new(case.x, FLOOR, case.z) * CFrame.Angles(0, case.turn, 0)
		if case.lying then
			rest *= CFrame.new(0, 0.7 * size, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(
				0,
				-1.1 * size,
				0
			)
		end
		local seam: BasePart? = nil
		for _, name in { "Seam", "Rim", "Frame", "Clasp", "Band" } do
			seam = seam or model:FindFirstChild(name) :: BasePart?
		end
		local sliding = case.landsIn > 0
		bags[case.id] = {
			model = model,
			look = case.look,
			kind = case.kind,
			size = size,
			rest = rest,
			-- The later ones of a drop wait their turn behind the flaps.
			since = os.clock() + case.landsIn - rules.slideSeconds,
			sliding = sliding,
			hurt = 1 - case.left / case.tough,
			hit = 9,
			lean = Vector3.zero,
			settled = CFrame.new(),
			seam = seam,
			seamSize = if seam then seam.Size else Vector3.zero,
			seamColor = if seam then seam.Color else Color3.new(),
			seamMaterial = if seam then seam.Material else Enum.Material.Leather,
			locked = true,
			bar = nil,
		}
		model:ScaleTo(size)
		model:PivotTo(if sliding then CFrame.new(top) else rest)
		model.Parent = folder
	end
end)

local FALL = 0.42 -- the share of the slide spent on the chute
local function slide(bag: Bag, now: number)
	local k = math.clamp((now - bag.since) / rules.slideSeconds, 0, 1)
	local at: Vector3
	if k < FALL then
		local down = k / FALL
		at = top:Lerp(foot, down * down)
	else
		-- Off the end of the chute and across the floor, slowing down.
		local along = 1 - (1 - (k - FALL) / (1 - FALL)) ^ 2.4
		at = foot:Lerp(bag.rest.Position, along)
	end
	if k == 1 then
		bag.sliding = false
		bag.model:PivotTo(bag.rest)
		if here() then
			Sounds.play(
				"land",
				0.9 + math.random() * 0.25,
				if bag.kind == "trunk" then 1.8 else 0.7 * bag.size
			)
		end
		return
	end
	local slope = math.clamp(1 - (k - FALL * 0.8) / 0.12, 0, 1) * 0.5
	local spin = CFrame.Angles(0, (1 - k) ^ 2 * 7, slope)
	bag.model:PivotTo(CFrame.new(at) * spin * bag.rest.Rotation)
end

local HOP = 0.34
local function react(bag: Bag)
	local k = math.min(bag.hit / HOP, 1)
	local heavy = bag.kind == "trunk"
	local jump = 4 * k * (1 - k) * (if heavy then 0.12 else 1.1)
	local shake = math.sin(bag.hit * 55) * (1 - k) * (if heavy then 0.05 else 0.12)
	local lean = bag.lean * math.sin(k * math.pi) * (if heavy then 0.04 else 0.4)
	-- It swells at the hit and stays a little fatter each time.
	local swell = 1 + bag.hurt * (if heavy then 0.05 else 0.13) + 0.14 * (1 - k) ^ 2
	if heavy then
		swell = 1 + bag.hurt * 0.05 + 0.02 * (1 - k) ^ 2
	end
	bag.model:ScaleTo(bag.size * swell)
	bag.model:PivotTo(
		CFrame.new(bag.rest.Position + Vector3.new(0, jump, 0))
			* CFrame.Angles(lean.Z + shake, 0, -lean.X + shake)
			* bag.settled
			* bag.rest.Rotation
	)
end

-- The deeper the damage, the wider the lid gapes, with the light of the keys inside.
local function gape(bag: Bag)
	local seam = bag.seam
	if not seam then
		return
	end
	local glow = bag.hurt ^ 1.5
	local scale = bag.model:GetScale()
	seam.Size = bag.seamSize * scale + Vector3.new(0.03, 0.34 * glow, 0.03)
	seam.Color = bag.seamColor:Lerp(GLOW, math.min(glow * 1.6, 1))
	seam.Material = if glow > 0.12 then Enum.Material.Neon else bag.seamMaterial
end

-- Keys flying to the player ------------------------------------------------------------------------
type Key = {
	parts: { BasePart },
	offsets: { CFrame },
	at: Vector3,
	speed: Vector3,
	age: number,
	wait: number,
	from: Vector3?,
	spin: number,
}
local keys: { Key } = {}
local lastJingle = 0
local function throwKeys(at: Vector3, amount: number)
	-- A fixed number at most, however much they are worth.
	local count = math.min(amount, if amount >= 70 then 16 else 8, 40 - #keys)
	for index = 1, count do
		local parts, offsets = Belongings.key()
		local angle = math.random() * math.pi * 2
		local out = 4 + math.random() * 6
		table.insert(keys, {
			parts = parts,
			offsets = offsets,
			at = at + Vector3.new(0, 1, 0),
			speed = Vector3.new(
				math.cos(angle) * out,
				14 + math.random() * 6,
				math.sin(angle) * out
			),
			age = 0,
			wait = 0.38 + index * 0.03,
			from = nil,
			spin = math.random() * 6,
		})
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}
local function flyKeys(dt: number, root: BasePart?)
	for index = #keys, 1, -1 do
		local key = keys[index]
		key.age += dt
		local size = 1
		if key.age < key.wait then
			key.speed -= Vector3.new(0, 38 * dt, 0)
			key.at += key.speed * dt
			key.at = Vector3.new(key.at.X, math.max(key.at.Y, FLOOR + 0.4), key.at.Z)
		else
			local from = key.from or key.at
			key.from = from
			local k = math.min((key.age - key.wait) / 0.26, 1)
			key.at = if root then from:Lerp(root.Position, k * k) else from
			size = 1 - 0.5 * k
			if k == 1 then
				for _, part in key.parts do
					part:Destroy()
				end
				keys[index] = keys[#keys]
				keys[#keys] = nil
				local now = os.clock()
				if now - lastJingle > 0.07 then
					lastJingle = now
					Sounds.play("keys", 1.05 + math.random() * 0.3, 0.8)
				end
				continue
			end
		end
		key.spin += dt * 13
		local cf = CFrame.new(key.at) * CFrame.Angles(key.spin * 0.6, key.spin, 0)
		for number, part in key.parts do
			table.insert(moving, part)
			local offset = key.offsets[number]
			table.insert(places, cf * CFrame.new(offset.Position * size) * offset.Rotation)
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
end

-- The hanging lamp, which swings when a trunk bursts -----------------------------------------------
local lamp =
	workspace:WaitForChild("FloorThree"):WaitForChild("Lights"):WaitForChild("HangingLamp") :: Model
local lampRest = lamp:GetPivot()
local lampSwing, lampAge = 0, 0
local function swingLamp(dt: number)
	if lampSwing == 0 then
		return
	end
	lampAge += dt
	local angle = lampSwing * math.exp(-lampAge * 0.55) * math.sin(lampAge * 3.4)
	if lampAge > 9 then
		lampSwing, angle = 0, 0
	end
	lamp:PivotTo(lampRest * CFrame.Angles(angle * 0.6, 0, angle))
end

-- The circle on the floor --------------------------------------------------------------------------
local anchor = Instance.new("Part")
anchor.Size = Vector3.one * 0.1
anchor.Transparency = 1
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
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
local fill, edge, wave = circle(0.93), circle(0.45), circle(1)
local circleSize, pulse, waveAge = rules.circle, 0, 9
-- The circle flashes when an upgrade is bought.
for _, upgrade in rules.upgrades do
	player:GetAttributeChangedSignal(upgrade.key):Connect(function()
		pulse = if (tonumber(player:GetAttribute(upgrade.key)) or 1) > 1 then 1 else 0
	end)
end

-- The wrench, held in the right hand ----------------------------------------------------------------
local STEEL, GRIP = rgb(176, 184, 186), rgb(150, 44, 38)
local wrench: { BasePart }, wrenchAt: { CFrame } = {}, {}
local function wrenchPart(size: Vector3, at: CFrame, color: Color3, round: boolean?)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = if round then Enum.PartType.Cylinder else Enum.PartType.Block
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	table.insert(wrench, part)
	table.insert(wrenchAt, at)
end
-- It points along -Z from the hand, with its flat side up so the jaws show from above.
wrenchPart(Vector3.new(0.46, 0.4, 1.6), CFrame.new(0, 0, -0.1), GRIP)
wrenchPart(Vector3.new(0.36, 0.32, 1.7), CFrame.new(0, 0, -1.6), STEEL)
wrenchPart(Vector3.new(1.3, 0.44, 0.7), CFrame.new(0, 0, -2.7), STEEL)
wrenchPart(Vector3.new(0.44, 0.44, 0.8), CFrame.new(0.43, 0, -3.4), STEEL)
wrenchPart(Vector3.new(0.4, 0.44, 0.65), CFrame.new(-0.45, 0, -3.3), STEEL)
wrenchPart(Vector3.new(0.5, 0.36, 0.36), CFrame.new(-0.3, 0, -2.2), rgb(212, 158, 76), true)

local heldBy: Model? = nil
local function hold(character: Model?)
	if character == heldBy then
		return
	end
	heldBy = character
	for _, part in wrench do
		part.Parent = if character then folder else nil
	end
end

local swingAge, twist, twistGoal = 9, 0, 0
local actor: Model? = nil
local bend: ((string, number, number, number, number?) -> ())? = nil
local function ease(a: number, b: number, t: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
RunService.PreSimulation:Connect(function(dt)
	local character = player.Character
	if not character or not here() or not rootNow() then
		return
	end
	if actor ~= character then
		actor, bend = character, rig(character)
	end
	swingAge += dt
	twist += (twistGoal - twist) * math.min(1, dt * 16)
	local pose = bend
	if not pose then
		return
	end
	local up = ease(0, rules.windUp * 0.55, swingAge)
	local down = ease(rules.windUp * 0.6, rules.windUp, swingAge) ^ 2
	local rest = ease(rules.windUp + 0.12, rules.windUp + 0.34, swingAge)
	local busy = up * (1 - rest)
	-- Between swings the wrench is carried low, in front.
	local arm = 24 + 146 * up - 128 * down - 18 * rest
	pose("RightShoulder", arm, 0, 0, 0.55 + 0.45 * busy)
	pose("RightElbow", 34 + 26 * up - 46 * down + 20 * rest, 0, 0, 0.55 + 0.45 * busy)
	pose("RightWrist", 10 * up - 48 * down + 38 * rest, 0, 0)
	if busy > 0.01 then
		pose("LeftShoulder", 30 + 60 * up - 62 * down, 0, -14, busy)
		pose("LeftElbow", 40, 0, 0, busy)
		pose("Waist", 12 * up - 34 * down, twist, 0, busy)
	end
end)

-- Hits --------------------------------------------------------------------------------------------
local function strike(hits: { FloorThree.Hit })
	local root = rootNow()
	local from = if root then root.Position else Vector3.zero
	local bursts, trunkBurst = 0, false
	for _, hit in hits do
		bursts += if hit.keys and bags[hit.id] then 1 else 0
	end
	waveAge = 0
	local ordinary, big, trunk = false, false, false
	for _, hit in hits do
		local bag = bags[hit.id]
		if not bag then
			continue
		end
		local away = bag.rest.Position - from
		away = Vector3.new(away.X, 0, away.Z)
		bag.lean = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		bag.hurt = 1 - hit.left / hit.tough
		bag.hit = 0
		bag.sliding = false
		local bar = bag.bar
			or newBar(bag.model, if hit.kind == "trunk" then 5.5 else 2.4 * bag.size)
		bag.bar = bar
		bar.quiet = 0
		if hit.kind == "trunk" then
			trunk = true
		else
			ordinary = true
			big = big or hit.kind == "big"
			-- Each hit leaves it a little more crooked.
			bag.settled = CFrame.Angles(
				(math.random() - 0.5) * 0.16 * bag.hurt,
				0,
				(math.random() - 0.5) * 0.16 * bag.hurt
			)
		end
		if bag.locked and bag.hurt >= 0.55 then
			-- The lock gives up first.
			bag.locked = false
			local lock = bag.model:FindFirstChild(if hit.kind == "trunk" then "Padlock" else "Lock")
			if lock and lock:IsA("BasePart") then
				Belongings.fling(lock, -bag.lean)
				Sounds.play("clink", 0.7, 0.8)
			end
		end
		local pay = hit.keys
		if pay then
			bags[hit.id] = nil
			bar.spot:Destroy()
			local seam = bag.seam
			if seam then
				seam.Color, seam.Material = bag.seamColor, bag.seamMaterial
			end
			local at = Vector3.new(bag.rest.X, FLOOR + 1, bag.rest.Z)
			trunkBurst = trunkBurst or hit.kind == "trunk"
			throwKeys(at, pay)
			Belongings.spill(bag.look, at, bursts, bag.size)
			Belongings.shatter(bag.model, bursts)
			local golden = hit.kind == "golden"
			Popups.show(
				at + Vector3.new(0, 1.6, 0),
				if golden then `GOLDEN! +{pay}` else `+{pay}`,
				golden or hit.kind == "trunk"
			)
		end
	end
	if ordinary then
		Sounds.play("thump", (if big then 0.55 else 0.72) + math.random() * 0.16, 1)
	end
	if trunk then
		Sounds.play("jam", 0.75 + math.random() * 0.1, 0.45)
		Sounds.play("keys", 0.7, 0.35) -- something rattles inside
	end
	if bursts > 0 then
		-- The locks snap, then the cloth.
		Sounds.play("press", 1.5 + math.random() * 0.2, 0.7)
		Sounds.play("rip", 0.85 + math.random() * 0.25, 1)
	end
	if trunkBurst then
		Sounds.play("crack", 0.8, 1)
		Sounds.play("bell", 0.75, 0.5)
		lampSwing, lampAge = math.rad(17), 0
	end
end

swung.OnClientEvent:Connect(function(hits: { FloorThree.Hit })
	local root = rootNow()
	swingAge = 0
	-- Turn the body toward the nearest case in the swing.
	local nearest = math.huge
	for _, hit in hits do
		local bag = bags[hit.id]
		if bag and root then
			local away = root.CFrame:PointToObjectSpace(bag.rest.Position)
			if away.Magnitude < nearest then
				nearest = away.Magnitude
				twistGoal = math.clamp(math.deg(math.atan2(-away.X, -away.Z)), -65, 65)
			end
		end
	end
	task.delay(rules.windUp, strike, hits)
end)

RunService.PreRender:Connect(function(dt)
	local root = if here() then rootNow() else nil
	hold(if root then player.Character else nil)
	local character = player.Character
	local hand = character
		and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if root and hand and hand:IsA("BasePart") then
		local palm = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.2, 0)
		for index, part in wrench do
			part.CFrame = palm * wrenchAt[index]
		end
	end

	pulse = math.max(0, pulse - dt * 1.2)
	waveAge += dt
	fill.Visible, edge.Visible = root ~= nil, root ~= nil
	wave.Visible = root ~= nil and waveAge < 0.3
	if root then
		anchor.CFrame = CFrame.new(root.Position.X, FLOOR + 0.1, root.Position.Z)
		fill.Radius, edge.Radius = circleSize, circleSize
		fill.Transparency = 0.93 - 0.35 * pulse
		edge.InnerRadius = circleSize - 0.1 - 0.35 * pulse
		-- The shock of the blow runs out to the edge, so you see what it reaches.
		local k = math.min(waveAge / 0.3, 1)
		wave.Radius = math.max(circleSize * k, 0.7)
		wave.InnerRadius = math.max(wave.Radius - 0.6, 0)
		wave.Transparency = 0.35 + 0.65 * k
	end

	local now = os.clock()
	for _, bag in bags do
		if bag.bar then
			drain(bag.bar, 1 - bag.hurt, dt)
		end
		if bag.sliding then
			slide(bag, now)
		elseif bag.hit < HOP then
			bag.hit += dt
			react(bag)
			gape(bag)
		end
	end
	flyKeys(dt, root)
	Belongings.step(dt)
	swingLamp(dt)
end)
