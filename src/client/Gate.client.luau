-- The gate on floor three opening. The player walks into the luggage hall, the lights die one stretch
-- after another, and the sweeper is there. It walks past them and takes the elevator.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Belongings = require(script.Parent:WaitForChild("Belongings"))
local Ghost = require(script.Parent:WaitForChild("Ghost"))
local rig = require(script.Parent:WaitForChild("Rig"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local T = Balance.gate
local FLOOR = Balance.floorThree.room.bottom
local BACK = Balance.floorThree.room.back
-- The scene was staged with the gate at -24. Everything around it moves with the gate.
local MOVED = BACK + 24
local rgb = Color3.fromRGB

local room = workspace:WaitForChild("FloorThree")
local cage = room:WaitForChild("Cage")
local gate = cage:WaitForChild("Gate") :: Model
local behind = cage:WaitForChild("Behind")
local lamp = behind:WaitForChild("FarLamp") :: BasePart
local lampLight = lamp:WaitForChild("PointLight") :: PointLight

local function above(x: number, up: number, z: number): Vector3
	return Vector3.new(x, FLOOR + up, z + MOVED)
end
-- The same, for the elevator, which stays where it is.
local function atCar(x: number, up: number, z: number): Vector3
	return Vector3.new(x, FLOOR + up, z)
end
-- From 0 to 1 over some seconds, slow at both ends.
local function smooth(from: number, seconds: number, t: number): number
	local k = math.clamp((t - from) / seconds, 0, 1)
	return k * k * (3 - 2 * k)
end
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function killLamp()
	lamp.Material = Enum.Material.SmoothPlastic
	lamp.Color = rgb(30, 32, 34)
	lampLight.Enabled = false
end

-- It opens away from the room, on the hinges at its left.
local hinge = CFrame.new(-3.2, FLOOR, BACK)
local gateRest = hinge:ToObjectSpace(gate:GetPivot())
local function swing(open: number)
	gate:PivotTo(hinge * CFrame.Angles(0, math.rad(102) * open, 0) * gateRest)
end

-- The dial over the elevator's doors. Its needle rests on the lowest floor the car can reach.
local dial = room:WaitForChild("Elevator")
local needle = dial:WaitForChild("DialArrow") :: BasePart
local hub = CFrame.new((dial:WaitForChild("DialHub") :: BasePart).Position)
local needleRest = hub:ToObjectSpace(needle.CFrame)
local function setNeedle(lower: number)
	needle.CFrame = hub * CFrame.Angles(0, 0, math.rad(22.8) * lower) * needleRest
end

-- Whether floor four is open: the server sends the car back some seconds after the scene.
local comeBack = false
local function checkCar()
	comeBack = ((player:GetAttribute("Highest") :: number?) or 1) >= 4
end
player:GetAttributeChangedSignal("Highest"):Connect(checkCar)
checkCar()

-- Where things happen -------------------------------------------------------------------------------
local START, AISLE, DEEP = -19.5, -37, -42
local BESIDE = above(2, 0, -42.6)
local KEYHOLE = above(2.35, 4.95, -23.42)

-- The views, in order. Each moves a little, so none of them is a photo.
type View = { from: number, fov: number, zoom: number?, at: (t: number) -> CFrame }
local views: { View } = {
	{
		from = 0,
		fov = 34,
		at = function(t)
			local k = smooth(0, T.door, t)
			return CFrame.lookAt(
				above(mix(6, 5.6, k), mix(6, 5.8, k), mix(-20.8, -21.3, k)),
				above(2.2, 4.85, -22.7)
			)
		end,
	},
	{
		from = T.door,
		fov = 55,
		at = function(t)
			local k = smooth(T.door, T.side - T.door, t)
			return CFrame.lookAt(above(2.6, 4.2, mix(-11.5, -13, k)), above(-0.4, 4.3, -34))
		end,
	},
	{
		from = T.side,
		fov = 48,
		at = function(t)
			local k = smooth(T.side, T.facing - T.side, t)
			return CFrame.lookAt(above(mix(14, 11, k), 4.8, AISLE), above(-8, 3.9, AISLE))
		end,
	},
	{
		from = T.facing,
		fov = 42,
		at = function(t)
			local k = smooth(T.facing, T.dark - T.facing, t)
			return CFrame.lookAt(above(0.8, 2.6, mix(-63, -59, k)), above(0, 4.2, -30))
		end,
	},
	{
		-- Over the player's shoulder, down the rows. It holds until after the light comes back.
		from = T.dark,
		fov = 44,
		at = function(t)
			local k = smooth(T.dark, T.there - T.dark, t)
			return CFrame.lookAt(above(1.1, 5.1, mix(-34.6, -36, k)), above(0.3, 4.5, -60))
		end,
	},
	{
		from = T.passes,
		fov = 52,
		at = function(t)
			local k = smooth(T.passes, T.leaves - T.passes, t)
			return CFrame.lookAt(above(2.4, mix(10, 9.4, k), -53), above(-0.2, 2.6, -36))
		end,
	},
	{
		-- What the player sees through the mesh.
		from = T.leaves,
		fov = 40,
		zoom = 14.5,
		at = function(t)
			local k = smooth(T.leaves, T.black - T.leaves, t)
			return CFrame.lookAt(
				above(0, 6.4, mix(-34, -32.4, k)),
				atCar(0.1, mix(4.6, 3.6, k), 20)
			)
		end,
	},
}
local function viewAt(t: number): View
	local now = views[1]
	for _, view in views do
		if t >= view.from then
			now = view
		end
	end
	return now
end

-- The sweeper: beside the player, past them, and into the elevator, where it turns around.
local BOARD = T.ding
local function walker(t: number): (CFrame, number)
	if t < T.passes then
		return CFrame.lookAt(BESIDE, BESIDE + Vector3.zAxis), 0
	elseif t < T.leaves then
		local place = BESIDE:Lerp(above(0.6, 0, -24), (t - T.passes) * 5.6 / 18.8)
		return CFrame.lookAt(place, place + Vector3.zAxis), 5.6
	end
	local z = math.min(25.5, 25.5 - (BOARD - t) * T.pace)
	local turn = smooth(BOARD, 0.8, t)
	return CFrame.new(atCar(0.2, 0, z)) * CFrame.Angles(0, math.pi * (1 - turn), 0),
		if t < BOARD then T.pace else 0
end

-- The player's own body, moved by the scene ----------------------------------------------------------
local function placeAt(t: number): number
	if t < T.side then
		return mix(START, AISLE, math.clamp((t - T.walks) / (T.arrives - T.walks), 0, 1))
	elseif t < T.facing then
		return mix(START, AISLE, math.clamp((t - T.walks) / (T.arrives - T.walks), 0, 1))
	end
	return mix(AISLE, DEEP, smooth(T.facing + 0.1, 1.7, t))
end

-- Lights --------------------------------------------------------------------------------------------
type Lit = { light: Light, full: number, on: boolean }
local function litIn(parent: Instance): { Lit }
	local list = {}
	for _, item in parent:GetDescendants() do
		if item:IsA("Light") then
			table.insert(list, { light = item, full = item.Brightness, on = item.Enabled })
		end
	end
	return list
end
local function setLights(list: { Lit }, power: number)
	for _, item in list do
		item.light.Enabled = item.on and power > 0
		item.light.Brightness = item.full * power
	end
end
-- One pool of cold light over the aisle, only for the scene.
local function pool(folder: Folder, z: number, brightness: number, range: number): PointLight
	local part = Instance.new("Part")
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Position = above(0, 12.6, z)
	part.Parent = folder
	local light = Instance.new("PointLight")
	light.Color = rgb(143, 180, 189)
	light.Brightness = brightness
	light.Range = range
	light.Parent = part
	return light
end

local function play(started: number)
	player:SetAttribute("InScene", true)
	local hidden: { ScreenGui } = {}
	for _, screen in player:WaitForChild("PlayerGui"):GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GateDark"
	gui.DisplayOrder = 40
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	local dark = Instance.new("Frame")
	dark.Size = UDim2.fromScale(1, 1)
	dark.BackgroundColor3 = Color3.new()
	dark.BorderSizePixel = 0
	dark.BackgroundTransparency = 1
	dark.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local function elapsed(): number
		return workspace:GetServerTimeNow() - started
	end
	local function at(seconds: number)
		while elapsed() < seconds do
			RunService.PreRender:Wait()
		end
	end

	-- The loose luggage steps aside for the scene.
	local luggage = workspace:FindFirstChild("Luggage")
	if luggage then
		luggage.Parent = nil
	end

	local set = Instance.new("Folder")
	set.Name = "GateScene"
	set.Parent = workspace
	-- The stretches of the hall, from the far end to the player, and the room behind them.
	local fills = {}
	for _, item in litIn(behind) do
		if item.light ~= lampLight then
			table.insert(fills, item)
		end
	end
	local pools = {
		pool(set, -80, 1.6, 20),
		pool(set, -67, 1.5, 19),
		pool(set, -55, 1.3, 18),
		pool(set, -42, 0.9, 17),
	}
	local stretchEnds = { -73, -61, -48, 0 }
	local warm = litIn(room:WaitForChild("Lights"))
	local car = room:WaitForChild("Elevator")
	for _, item in litIn(car) do
		table.insert(warm, item)
	end
	local close = pool(set, -20.6, 0.9, 7)
	close.Color = rgb(255, 214, 160)
	if close.Parent and close.Parent:IsA("BasePart") then
		close.Parent.Position = above(4.2, 6.6, -20.6)
	end

	local doors: { { model: Model, open: CFrame, side: number } } = {}
	local sides: { [string]: number } = { DoorLeft = 1, DoorRight = -1 }
	for name, side in sides do
		local model = car:WaitForChild(name) :: Model
		table.insert(doors, { model = model, open = model:GetPivot(), side = side })
	end
	local function setDoors(shut: number)
		for _, door in doors do
			door.model:PivotTo(door.open + Vector3.new(3.25 * door.side * shut, 0, 0))
		end
	end

	-- One old key, big enough to read on a phone.
	local KEY = 0.95
	local keyParts, keyOffsets = Belongings.key()
	for index, part in keyParts do
		part.Size *= KEY
		part.Material = if index == 2 then Enum.Material.SmoothPlastic else Enum.Material.Metal
		part.Color = if index == 2 then rgb(44, 26, 10) else rgb(214, 160, 72)
		local offset = keyOffsets[index]
		keyOffsets[index] = CFrame.new(offset.Position * KEY) * offset.Rotation
	end

	-- Posing the player -----------------------------------------------------------------------------
	local actor: Model? = nil
	local bend: ((string, number, number, number, number?) -> ())? = nil
	local height, walked, lastZ, pace, yaw = 3, 0, START, 0, 0
	local function bodyNow(): (Model?, BasePart?)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			if actor ~= character then
				actor, bend = character, rig(character)
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					local classic = humanoid.RigType == Enum.HumanoidRigType.R6
					height = root.Size.Y / 2 + (if classic then 2 else humanoid.HipHeight)
				end
			end
			return character, root
		end
		return nil, nil
	end
	local figure = Ghost.new()

	local posing = RunService.PreSimulation:Connect(function(dt)
		local _, root = bodyNow()
		local pose = bend
		if not root or not pose then
			return
		end
		local t = elapsed()
		if t < T.door then
			-- The arm held out straight, turning with the key.
			pose("RightShoulder", 88, 0, 0)
			pose("RightElbow", 4, 0, 0)
			pose("RightWrist", 0, -80 * smooth(T.keyTurns, 0.6, t), 0)
			return
		end
		local z = placeAt(t)
		local before = math.floor(walked)
		walked += math.abs(z - lastZ) / 2.5
		pace += (math.abs(z - lastZ) / math.max(dt, 0.001) - pace) * math.min(1, dt * 10)
		lastZ = z
		if math.floor(walked) > before then
			Sounds.play("step", 0.95 + math.random() * 0.1, 0.55)
		end
		local moving = math.min(pace / 4, 1)
		local stride = math.sin(walked * math.pi) * moving
		-- Looks one way, then the other, and later into the dark.
		local look = 48 * smooth(T.arrives + 0.1, 0.5, t) - 96 * smooth(T.arrives + 0.8, 0.6, t)
		look += 48 * smooth(T.facing, 0.4, t)
		look += 16 * math.sin((t - T.dark) * 1.7) * smooth(T.dark, 1, t) * (1 - smooth(
			T.silence,
			0.3,
			t
		))
		-- The shock: everything pulls in and back at once, then slowly lets go.
		local shock = smooth(T.flinch, 0.14, t) * (1 - 0.85 * smooth(T.flinch + 0.6, 1.4, t))
		local shiver = shock * math.sin(t * 46) * 1.2
		pose("LeftHip", 24 * stride + 6 * shock, 0, -4 * shock)
		pose("RightHip", -24 * stride - 14 * shock, 0, 0)
		pose("LeftKnee", -5 - 22 * math.max(-stride, 0) - 12 * shock, 0, 0)
		pose("RightKnee", -5 - 22 * math.max(stride, 0) - 10 * shock, 0, 0)
		pose("Waist", -2 + 13 * shock, look * 0.3, 7 * shock + shiver)
		pose("Neck", -3 * moving - 6 * shock, look * 0.7 - 42 * shock, shiver)
		pose("LeftShoulder", -20 * stride + 16 * shock, 0, -4 - 10 * shock)
		pose("RightShoulder", 20 * stride + 22 * shock, 0, 4 + 5 * shock)
		pose("LeftElbow", 12 + 46 * shock, 0, 0)
		pose("RightElbow", 12 + 58 * shock, 0, 0)
	end)

	figure.onStep = function()
		local t = elapsed()
		local near = if t < T.leaves then 1 else 0.75 - 0.4 * smooth(T.leaves, 5, t)
		Sounds.play("step", 0.62 + math.random() * 0.06, near)
	end

	local fov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local flicker = 0
	local view = RunService.PreRender:Connect(function(dt)
		local t = elapsed()
		local now = viewAt(t)
		camera.CFrame = now.at(t)
		-- The last view creeps closer to the elevator.
		camera.FieldOfView = mix(now.fov, now.zoom or now.fov, smooth(now.from + 0.8, 5, t))
		camera.Focus = camera.CFrame * CFrame.new(0, 0, -15)

		local place, speed = walker(t)
		figure.at, figure.speed = place, speed
		figure.upright = 1 - smooth(T.passes + 0.4, 1, t) + smooth(BOARD, 0.8, t)
		figure.look = 0
		figure.show(t >= T.there and t < T.black + 0.3)

		local character, root = bodyNow()
		if character and root then
			if t < T.door then
				-- The hand decides where the body goes: it has to be on the key.
				local grip = KEYHOLE + Vector3.new(0, 0, 0.74 + 1 * (1 - smooth(T.keyIn, 0.75, t)))
				local hand = character:FindFirstChild("RightHand")
					or character:FindFirstChild("Right Arm")
				if hand and hand:IsA("BasePart") then
					local palm = hand.CFrame * Vector3.new(0, -hand.Size.Y * 0.45, 0)
					local offset = root.Position - palm
					root.CFrame = CFrame.new(grip + offset + Vector3.new(0, 0, 0.2))
				end
				local turn = CFrame.Angles(0, 0, -math.rad(85) * smooth(T.keyTurns, 0.6, t))
				local key = CFrame.new(grip) * turn * CFrame.Angles(0, math.pi / 2, 0)
				for index, part in keyParts do
					part.CFrame = key * keyOffsets[index]
				end
			else
				-- Turns to follow it, a little late.
				local aim = 0
				if t >= T.flinch then
					local to = place.Position - above(-0.6, 0, DEEP)
					local full = math.atan2(-to.X, -to.Z)
					aim = if full > 0 then full - 2 * math.pi else full
					aim *= 0.35 + 0.65 * smooth(T.passes, 0.8, t)
				end
				yaw += (aim - yaw) * math.min(1, dt * 5)
				local back = smooth(T.flinch, 0.22, t)
				local x = -0.75 * smooth(T.facing, 1.7, t) - 0.7 * back
				root.CFrame = CFrame.new(above(x, height, placeAt(t) + 0.35 * back))
					* CFrame.Angles(0, yaw, 0)
			end
		end

		swing(smooth(T.opens, T.opensSeconds, t) - smooth(T.shuts, T.shutsSeconds, t))
		setDoors(smooth(T.doors, T.doorsSeconds, t))

		-- The hall goes out stretch by stretch. Then one light, unsure of itself, over the two of them.
		for index, light in pools do
			light.Enabled = t < T.stretches[index]
		end
		for _, item in fills do
			local part = item.light.Parent :: BasePart
			local stretch = #stretchEnds
			for index = #stretchEnds, 1, -1 do
				if part.Position.Z < stretchEnds[index] + MOVED then
					stretch = index
				end
			end
			item.light.Enabled = t < T.stretches[stretch] or t >= T.leaves
		end
		setLights(warm, if t < T.silence or t >= T.passes then 1 else 0)
		if t >= T.there then
			flicker = if t < T.there + 0.08 or (t > T.there + 0.2 and t < T.there + 0.26)
				then 0.5
				elseif t < T.there + 0.4 then 0
				else 1 - 0.12 * math.max(0, math.sin(t * 31) * math.sin(t * 7))
			pools[4].Enabled = flicker > 0
			pools[4].Brightness = 2.2 * flicker
			-- In front of its face, then back over the aisle.
			local source = pools[4].Parent
			if source and source:IsA("BasePart") then
				source.Position = if t < T.passes then above(1.6, 8, -38.6) else above(0, 12.6, -42)
			end
		end
		close.Enabled = t < T.door
		dark.BackgroundTransparency = if t >= T.black
			then 1 - smooth(T.black, 0.35, t)
			elseif t >= T.silence and t < T.there then 0
			else 1
		if t >= T.there and flicker == 0 then
			dark.BackgroundTransparency = 0
		end
	end)

	local drone = Sounds.loop("drone")
	local buzz = Sounds.motor()
	buzz.PlaybackSpeed = 0.8
	local mood = RunService.PreRender:Connect(function()
		local t = elapsed()
		local hush = if t < T.silence then 1 else 0
		drone.Volume = 0.3 * smooth(T.walks, 5, t) * hush
			+ 0.55 * smooth(T.there, 0.5, t) * (1 - smooth(T.leaves, 5, t))
		buzz.Volume = if t < T.lampDies then 0.16 * smooth(T.dark - 1.5, 1.5, t) else 0
	end)

	at(T.keyIn)
	Sounds.play("lock", 1, 1)
	at(T.keyTurns)
	Sounds.play("unlock", 0.85, 1)
	at(T.keyTurns + 0.6)
	Sounds.play("jam", 0.7, 0.6)
	at(T.door)
	for _, part in keyParts do
		part:Destroy()
	end
	at(T.opens)
	Sounds.play("creak", 0.55, 1.2)

	-- Its steps, far off and then closer, with the broom dragging behind.
	at(T.steps)
	task.spawn(function()
		local count = 0
		while elapsed() < T.silence - 0.1 do
			local near = smooth(T.steps, T.silence - T.steps, elapsed())
			Sounds.play("step", 0.6 + math.random() * 0.05, 0.25 + 1.15 * near)
			if count % 2 == 1 then
				Sounds.play("broom", 0.6, 0.3 + 1.1 * near)
			end
			count += 1
			task.wait(0.62)
		end
	end)
	at(T.lampDies)
	for _ = 1, 2 do
		lampLight.Enabled = false
		task.wait(0.06)
		lampLight.Enabled = true
		task.wait(0.09)
	end
	killLamp()
	Sounds.play("out", 0.6, 0.45)
	for index, moment in T.stretches do
		at(moment)
		Sounds.play("out", 0.62 - 0.04 * index, 0.45 + 0.2 * index)
	end
	at(T.there)
	Sounds.play("press", 1.4, 0.3)
	at(T.there + 0.4)
	Sounds.play("breath", 0.8, 1)
	at(T.flinch)
	Sounds.play("step", 1.1, 0.8)
	at(T.passes)
	Sounds.play("chill", 0.8, 0.8)
	at(T.shuts + T.shutsSeconds * 0.8)
	Sounds.play("gate", 0.85, 1)
	at(T.ding)
	Sounds.play("bell", 1, 0.8)
	at(T.doors)
	Sounds.play("doors", 0.9, 1)
	at(T.doors + T.doorsSeconds)
	Sounds.play("jam", 0.6, 0.5)
	at(T.black + 0.45)

	-- In the dark everything goes back, except the lamp.
	view:Disconnect()
	posing:Disconnect()
	mood:Disconnect()
	drone:Stop()
	buzz:Destroy()
	figure.destroy()
	swing(0)
	-- It took the elevator. The doors stay shut until the car comes back.
	setDoors(if comeBack then 0 else 1)
	setLights(fills, 1)
	setLights(warm, 1)
	set:Destroy()
	if luggage then
		luggage.Parent = workspace
	end
	local stand = Vector3.new(T.stand.x, T.stand.y, T.stand.z)
	local _, root = bodyNow()
	if root then
		root.CFrame = CFrame.lookAt(stand, stand - Vector3.zAxis)
	end
	camera.FieldOfView = fov
	camera.CFrame = CFrame.lookAt(stand + Vector3.new(0, 5, 11), stand + Vector3.new(0, 0.5, -6))
	camera.Focus = CFrame.new(stand)
	camera.CameraType = Enum.CameraType.Custom
	local lift = T.seconds - 0.4
	while elapsed() < T.seconds do
		dark.BackgroundTransparency = smooth(lift, 0.4, elapsed())
		RunService.PreRender:Wait()
	end
	gui:Destroy()
	for _, screen in hidden do
		screen.Enabled = true
	end
	player:SetAttribute("InScene", false)

	-- A few seconds in the dark, then a bell, and the car is back: empty, its needle one floor lower.
	while not comeBack do
		RunService.PreRender:Wait()
	end
	Sounds.play("bell")
	task.wait(0.7)
	Sounds.play("doors", 0.9, 0.8)
	local opened = os.clock()
	repeat
		local k = smooth(0, 1.6, os.clock() - opened)
		setDoors(1 - k)
		setNeedle(k)
		RunService.PreRender:Wait()
	until k >= 1
end

-- Once it has left, the lamp stays out.
local function returned()
	if player:GetAttribute("Sweeper") and not player:GetAttribute("GatePaid") then
		killLamp()
	end
end
player:GetAttributeChangedSignal("Sweeper"):Connect(returned)
returned()
player:GetAttributeChangedSignal("GatePaid"):Connect(function()
	play(player:GetAttribute("GatePaid") :: number)
end)
-- Whoever has been through this finds the needle where it stopped.
if comeBack then
	setNeedle(1)
end
