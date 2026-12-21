-- Floor two on the player's device: the dark, the handles and the body turning them, and the
-- bulbs flying to their sockets. The server decides what is found; this only shows it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local rig = require(script.Parent:WaitForChild("Rig"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local found = Storage:WaitForChild("BulbFound") :: RemoteEvent
local player = Players.LocalPlayer
local rules = Balance.floorTwo

local rgb = Color3.fromRGB
local room = workspace:WaitForChild("FloorTwo")
local machine = room:WaitForChild("Generator")

local function rootNow(): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid.RootPart, humanoid
	end
	return nil, nil
end

-- The sockets ---------------------------------------------------------------------------------
type Socket = { bulb: BasePart, light: Light, full: number, color: Color3, lit: boolean }
local sockets: { [string]: Socket } = {}
for _, bulb in rules.bulbs do
	local name = string.upper(string.sub(bulb.key, 1, 1)) .. string.sub(bulb.key, 2)
	local part = room:WaitForChild("Sockets"):WaitForChild(name):WaitForChild("Bulb") :: BasePart
	local light = part:WaitForChild("PointLight") :: PointLight
	sockets[bulb.key] = {
		bulb = part,
		light = light,
		full = light.Brightness,
		color = part:GetAttribute("LitColor") :: Color3,
		lit = false,
	}
end
local DARK_GLASS = rgb(28, 40, 38)
local SPENT = rgb(150, 138, 118)

local function setSocket(socket: Socket, power: number)
	socket.light.Enabled = power > 0
	socket.light.Brightness = socket.full * power
	socket.bulb.Material = if power > 0 then Enum.Material.Neon else Enum.Material.Glass
	socket.bulb.Color = if power > 0 then socket.color else DARK_GLASS
end

local function lightUp(key: string)
	local socket = sockets[key]
	Sounds.play("press", 0.8, 0.8)
	for _, power in { 1.6, 0, 0.7, 0, 1.4 } do
		setSocket(socket, power)
		task.wait(0.05 + math.random() * 0.05)
	end
	setSocket(socket, 1)
	Sounds.play("bell", if key == "window" then 0.8 else 1.1, 0.6)
end

-- What comes out of the machine -----------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "FoundBulbs"
folder.Parent = workspace
local TOP = Vector3.new(rules.zone.x, rules.zone.y + 3, rules.zone.z)

-- A rarer bulb is bigger and flashes brighter. Several at once share one label per kind.
-- An amount of 0 is one more than you can have: dim, with no bonus.
local function show(rank: number, amount: number, new: boolean): (BasePart, BillboardGui)
	local bulb = rules.bulbs[rank]
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * ((if new then 1 else 0.6) + 0.08 * rank)
	part.Color = if amount > 0 then sockets[bulb.key].color else SPENT
	part.Material = if amount > 0 then Enum.Material.Neon else Enum.Material.Glass
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Position = TOP
	part.Parent = folder
	local flash = Instance.new("PointLight")
	flash.Color = part.Color
	flash.Range = 8 + 4 * rank
	flash.Brightness = if amount > 0 then 0.6 + 0.7 * rank else 0
	flash.Parent = part
	TweenService:Create(flash, TweenInfo.new(0.3 + 0.12 * rank), { Brightness = 0 }):Play()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(320, 84)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.9, 0)
	gui.LightInfluence = 0
	gui.Parent = part
	local function line(text: string, y: number, size: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(0, y)
		label.Size = UDim2.new(1, 0, 0, size + 8)
		label.Font = Enum.Font.GothamBlack
		label.TextSize = size
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = rgb(30, 20, 12)
		stroke.Parent = label
	end
	local coins, luck = math.round(amount * bulb.value * 100), math.round(amount * bulb.luck * 100)
	line(
		(if new then `NEW! {bulb.name}` else bulb.name)
			.. (if amount > 1 then `  x{amount}` else ""),
		0,
		if new then 30 else 22,
		sockets[bulb.key].color
	)
	line(
		if amount > 0 then `+{coins}% coins   +{luck}% luck` else "MAX",
		if new then 40 else 32,
		18,
		rgb(255, 244, 205)
	)
	return part, gui
end

local function over(seconds: number, change: (number) -> ())
	local started = os.clock()
	repeat
		local k = math.min((os.clock() - started) / seconds, 1)
		change(k)
		RunService.PreRender:Wait()
	until k >= 1
end

local pace = rules.upgrades[1]
local function findSeconds(): number
	return pace.values[tonumber(player:GetAttribute(pace.key)) or 1]
end

local sinceFind, wait = 0, rules.firstFindSeconds
local function fly(rank: number, amount: number, side: number, lift: number)
	local key = rules.bulbs[rank].key
	local new = not sockets[key].lit
	sockets[key].lit = true
	local part, gui = show(rank, amount, new)
	-- Deeper for rarer bulbs, with a bell under the rarest.
	Sounds.play(
		"clink",
		(if new then 1.1 else 1.6) - 0.13 * rank,
		if new then 1.4 elseif amount > 0 then 0.8 else 0.35
	)
	if rank >= 4 and amount > 0 then
		Sounds.play("bell", 0.95 - 0.08 * rank, 0.5)
	end
	over(0.35, function(k)
		local rise = 1 - (1 - k) ^ 2
		part.Position = TOP + Vector3.new(side * rise, (1.8 + lift) * rise, 0)
	end)
	if new then
		task.wait(0.7)
		local from, to = part.Position, sockets[key].bulb.Position
		over(0.75, function(k)
			local eased = TweenService:GetValue(k, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			part.Position = from:Lerp(to, eased) + Vector3.new(0, 3 * eased * (1 - eased), 0)
		end)
		part.Transparency = 1
		task.spawn(lightUp, key)
		task.wait(0.8)
	else
		task.wait(0.45)
		local size = part.Size
		over(0.25, function(k)
			part.Size = size * (1 - k)
		end)
	end
	gui:Destroy()
	part:Destroy()
end

local function restoreSockets()
	if player:GetAttribute("Repaired") then
		for key, socket in sockets do
			if ((player:GetAttribute("bulb_" .. key) :: number?) or 0) > 0 then
				socket.lit = true
				setSocket(socket, 1)
			end
		end
	end
end
player:GetAttributeChangedSignal("Repaired"):Connect(restoreSockets)
restoreSockets()

found.OnClientEvent:Connect(function(keys: { string }, extras: { string })
	sinceFind, wait = 0, findSeconds()
	local amounts, kinds = {} :: { [number]: number }, 0
	for rank, bulb in rules.bulbs do
		for _, key in keys do
			amounts[rank] = if key == bulb.key then (amounts[rank] or 0) + 1 else amounts[rank]
		end
		if table.find(extras, bulb.key) then
			amounts[rank] = amounts[rank] or 0
		end
		kinds += if amounts[rank] then 1 else 0
	end
	-- They burst out side by side, every other one higher, so the labels stay apart.
	local place = 0
	for rank = 1, #rules.bulbs do
		local amount = amounts[rank]
		if amount then
			local side = if kinds == 1
				then (math.random() - 0.5) * 2.5
				else (place - (kinds - 1) / 2) * 4.2
			task.spawn(fly, rank, amount, side, if place % 2 == 1 then 1.1 else 0)
			place += 1
		end
	end
end)

-- The handles -----------------------------------------------------------------------------------
-- Where the body stands from a handle's arm: back from it, and left so the right hand is in line.
local STAND, LEFT = 1.95, 1.1
type Handle = { model: Model, grip: BasePart, rest: CFrame, stand: Vector3 }
local handles: { Handle } = {}
for _, name in { "CrankFront", "CrankBack", "CrankLeft", "CrankRight" } do
	local model = machine:WaitForChild(name) :: Model
	local rest = model:GetPivot()
	table.insert(handles, {
		model = model,
		grip = model:WaitForChild("Grip") :: BasePart,
		rest = rest,
		stand = rest.Position - rest.LookVector * STAND - rest.RightVector * LEFT,
	})
end
local needle = machine:WaitForChild("GaugeNeedle") :: BasePart
local needleRest = needle.CFrame
local marks: { BasePart } = {}
for _, mark in room:WaitForChild("CrankZone"):GetChildren() do
	table.insert(marks, mark :: BasePart)
end
local MARK, MARK_LIT = rgb(140, 104, 52), rgb(255, 208, 120)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Where the player pushes the stick or keys, so they can always walk off.
local walk = game:GetService("StarterPlayer")
	:WaitForChild("PlayerModule")
	:WaitForChild("InputContexts")
	:WaitForChild("CharacterContext")
	:WaitForChild("MoveAction") :: InputAction
local function steering(): boolean
	local push = walk:GetState()
	return typeof(push) == "Vector2" and push.Magnitude > 0.05
end

local inZone = false
local stillFor = 0
local nearest: Handle? = nil
-- After the controls have set the walk direction for this frame.
RunService:BindToRenderStep("CrankWalk", Enum.RenderPriority.Input.Value + 1, function(dt)
	local root, humanoid = rootNow()
	inZone = root ~= nil
		and humanoid ~= nil
		and player:GetAttribute("Floor") == 2
		and not player:GetAttribute("InScene")
		and FloorTwo.inZone(rules, root.Position.X, root.Position.Y, root.Position.Z)
	stillFor = if inZone and not steering() then stillFor + dt else 0
	if not root or not humanoid or stillFor < 0.15 then
		nearest = nil
		return
	end
	if not nearest then
		local best = math.huge
		for _, handle in handles do
			local away = flat(handle.stand - root.Position).Magnitude
			if away < best then
				nearest, best = handle, away
			end
		end
	end
	local target = nearest :: Handle
	local gap = flat(target.stand - root.Position)
	-- Step up to the handle, but don't push against the machine forever.
	if gap.Magnitude > 0.25 and stillFor < 1.6 then
		humanoid:Move(gap.Unit * math.clamp(gap.Magnitude / 1.6, 0.25, 1), false)
	end
end)

-- The body ----------------------------------------------------------------------------------------
local actor: Model? = nil
local bend: ((string, number, number, number, number?) -> ())? = nil
local reach: IKControl? = nil
local turned, speed, grip = 0, 0, 0

-- Keeps the right hand on the handle while it goes round.
local function holdWith(character: Model): IKControl?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso, hand =
		character:FindFirstChild("UpperTorso"), character:FindFirstChild("RightHand")
	if not humanoid or not torso or not hand then
		return nil
	end
	local control = Instance.new("IKControl")
	control.Name = "CrankHand"
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = torso
	control.EndEffector = hand:FindFirstChild("RightGripAttachment") or hand
	control.SmoothTime = 0
	control.Weight = 0
	control.Parent = humanoid
	return control
end

RunService.PreSimulation:Connect(function(dt)
	local character = player.Character
	local root = rootNow()
	local target = nearest
	local close = target ~= nil
		and root ~= nil
		and flat(target.stand - root.Position).Magnitude < 1.4
	grip = math.clamp(grip + (if close then dt else -dt) * 5, 0, 1)
	if reach then
		reach.Weight = grip
		if target then
			reach.Target = target.grip
		end
	end
	if not character or not root or grip == 0 then
		return
	end
	if target and close then
		-- Face the machine.
		local look = CFrame.lookAt(root.Position, root.Position + flat(target.rest.LookVector))
		root.CFrame = root.CFrame:Lerp(look, math.min(1, dt * 10))
	end
	if actor ~= character then
		actor, bend, reach = character, rig(character), holdWith(character)
	end
	if bend then
		-- The other hand steadies the body, and the head follows the work.
		local up = math.cos(turned)
		bend("LeftShoulder", 34 + 6 * up, 0, -10, grip)
		bend("LeftElbow", 38, 0, 0, grip)
		bend("Neck", -6 + 5 * up, 0, 0, grip)
	end
end)

-- Every frame: the handles, the needle, the marked line, the sound and the dark -------------------
local motor: AudioPlayer? = nil
local lastTurn = 0
local bright = Lighting.Ambient
local DARK = rgb(38, 45, 48)
local depth, glow = 0, 0
RunService.PreRender:Connect(function(dt)
	speed += ((if inZone then 1 else 0) - speed) * math.min(1, dt * (if inZone then 3 else 1.6))
	if speed > 0.01 then
		-- A faster crank turns faster.
		turned += speed * dt * 6.2 * math.sqrt(pace.values[1] / findSeconds())
		for _, handle in handles do
			handle.model:PivotTo(handle.rest * CFrame.Angles(0, 0, -turned))
		end
		local turn = math.floor(turned / math.pi)
		if turn ~= lastTurn then
			lastTurn = turn
			Sounds.play("press", 0.5 + 0.1 * (turn % 2), 0.18 * speed)
		end
	end
	if inZone then
		sinceFind = math.min(sinceFind + dt, wait)
	end
	needle.CFrame = needleRest
		* CFrame.Angles(0, 0, math.rad(65 - 130 * sinceFind / wait))
		* CFrame.new(0, 0.13, 0)

	local voice = motor
	if inZone and not voice then
		voice = Sounds.motor()
		motor = voice
	end
	if voice then
		voice.Volume = 0.3 * speed
		voice.PlaybackSpeed = 0.3 + 0.16 * speed * math.sqrt(pace.values[1] / findSeconds())
	end

	local lit = math.clamp(glow + (if inZone then dt else -dt) * 4, 0, 1)
	if lit ~= glow then
		glow = lit
		for _, mark in marks do
			mark.Color = MARK:Lerp(MARK_LIT, lit)
		end
	end

	-- Floor two is darker than the others. It fades, so a view that jumps between cars doesn't.
	local down = workspace.CurrentCamera.CFrame.Position.Y < -20
	local goal = math.clamp(depth + (if down then dt else -dt) * 1.2, 0, 1)
	if goal ~= depth then
		depth = goal
		Lighting.Ambient = bright:Lerp(DARK, depth)
	end
end)
