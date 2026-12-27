-- The gate on floor three opening, as it was filmed. The player walks into the luggage hall, the lights
-- die one stretch after another, and the sweeper is there. It walks past them and takes the elevator.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Balance"))
local Moves = require(Shared:WaitForChild("Moves"))
local Shot = require(Shared:WaitForChild("Shot"))
local Cars = require(script.Parent:WaitForChild("Cars"))
local doorMoves = require(script.Parent:WaitForChild("moves"):WaitForChild("ElevatorDoors"))
local Film = require(script.Parent:WaitForChild("Film"))
local FilmBody = require(script.Parent:WaitForChild("FilmBody"))
local FilmGhost = require(script.Parent:WaitForChild("FilmGhost"))
local ScenePieces = require(script.Parent:WaitForChild("ScenePieces"))
local film = require(script.Parent:WaitForChild("shots"):WaitForChild("Gate"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local T = Balance.gate
local M: { [string]: number } = film.marks
local FLOOR = Balance.floorThree.room.bottom
local BACK = Balance.floorThree.room.back
local rgb = Color3.fromRGB

local room = workspace:WaitForChild("FloorThree")
local cage = room:WaitForChild("Cage")
local gate = cage:WaitForChild("Gate") :: Model
local behind = cage:WaitForChild("Behind")
local lamp = behind:WaitForChild("FarLamp") :: BasePart
local lampLight = lamp:WaitForChild("PointLight") :: PointLight
local car = Cars.get(room)
-- Before any scene dims it.
local ambient = Lighting.Ambient

local function above(x: number, up: number, z: number): Vector3
	return Vector3.new(x, FLOOR + up, z)
end
-- From 0 to 1 over some seconds, slow at both ends.
local function smooth(from: number, seconds: number, t: number): number
	local k = math.clamp((t - from) / seconds, 0, 1)
	return k * k * (3 - 2 * k)
end

local function killLamp()
	lamp.Material = Enum.Material.SmoothPlastic
	lamp.Color = rgb(30, 32, 34)
	lampLight.Enabled = false
end

-- It opens away from the room, on the hinges at its left. The bolt slides into the lock for that.
local hinge = CFrame.new(-3.2, FLOOR, BACK)
local gateRest = hinge:ToObjectSpace(gate:GetPivot())
local bolt = gate:WaitForChild("Bolt") :: BasePart
local boltRest = gate:GetPivot():ToObjectSpace(bolt.CFrame)
local THROW = 0.75
local function swing(degrees: number, drawn: number)
	gate:PivotTo(hinge * CFrame.Angles(0, math.rad(degrees), 0) * gateRest)
	bolt.CFrame = gate:GetPivot() * CFrame.new(-THROW * drawn, 0, 0) * boltRest
end

-- Whether floor four is open: the server sends the car back some seconds after the scene.
local comeBack = false
local function checkCar()
	comeBack = ((player:GetAttribute("Highest") :: number?) or 1) >= 4
end
player:GetAttributeChangedSignal("Highest"):Connect(checkCar)
checkCar()

-- The car's return: the doors' recorded motion backwards, and the needle settling one floor lower.
local leaves = { Moves.read(doorMoves.left, 1), Moves.read(doorMoves.right, 1) }
local needle = Moves.read(doorMoves.needle, 1)
local SETTLED = needle[#needle][1]
local function openDoors()
	local frames = math.max(#leaves[1], #leaves[2]) - 1
	local seconds = math.max(frames, #needle - 1) / doorMoves.fps
	local opened = os.clock()
	repeat
		RunService.PreRender:Wait()
		local frame = (os.clock() - opened) * doorMoves.fps
		Cars.setDoors(
			car,
			Moves.at(leaves[1], frames - frame)[1],
			Moves.at(leaves[2], frames - frame)[1]
		)
		Cars.setNeedle(car, Moves.at(needle, frame)[1])
	until os.clock() - opened >= seconds
	Cars.setDoors(car, 0)
	Cars.setNeedle(car, SETTLED)
end

-- Lights --------------------------------------------------------------------------------------------
type Lit = { light: Light, full: number }
local function litIn(parent: Instance): { Lit }
	local list = {}
	for _, item in parent:GetDescendants() do
		if item:IsA("Light") then
			table.insert(list, { light = item, full = item.Brightness })
		end
	end
	return list
end
local function setLights(list: { Lit }, power: number)
	for _, item in list do
		item.light.Brightness = item.full * power
	end
end
-- The scene's own lamps, by the film's names. The film counts each from 0 to 1 at its brightest.
local function sceneLamps(parent: Instance): { [string]: { Lit } }
	local groups: { [string]: { Lit } } = {}
	local function add(
		name: string,
		full: number,
		at: Vector3,
		color: string,
		range: number,
		to: Vector3?,
		angle: number?
	)
		local light = ScenePieces.lamp(parent, at, Color3.fromHex(color), range, to, angle)
		groups[name] = groups[name] or {}
		table.insert(groups[name], { light = light, full = full })
	end
	local stretches = {
		{ full = 4.6 * 2.2, places = { -94.8, -86.8 } },
		{ full = 4.6 * 2.2, places = { -78.8, -70.8 } },
		{ full = 4.8 * 1.8, places = { -62.8 } },
		{ full = 3.8, places = { -54.8, -46.8 } },
	}
	for index, stretch in stretches do
		for _, z in stretch.places do
			local at, to = above(0, 13.6, z), above(0, 0, z)
			add(`pool{index}`, stretch.full, at, "8fb4bd", 22, to, 84)
		end
	end
	add("one", 2.6, above(1.5, 9.6, -47.9), "9dc0c8", 15, above(0.2, 3.4, -52.3), 88)
	add("close", 1.3, above(4.6, 7.2, -30.2), "ffd6a0", 10)
	add("face", 2.1, above(2.5, 7.5, -41), "a5c4cb", 15)
	add("mesh", 1.8, above(-2.4, 5.2, -28.6), "ffcf98", 13)
	for _, x in { -7.5, -14, -21 } do
		add("slit", 6, above(x, 13.4, -46.8), "a9cdd6", 24, above(x, 0, -46.8), 100)
	end
	add("rim", 5, above(-5.5, 9.5, -46.8), "bfe0e8", 16, above(0, 3.5, -46.8), 80)
	add("car", 1.3, above(0.6, 7.6, 22.6), "ffd9a8", 9)
	add("edge", 2.2, above(1.2, 7.6, -45.6), "b4d0d8", 13)
	return groups
end

-- Where the room differs from the film's: the player pushes the gate left of the lock, so they stand
-- further left as well until they walk on. The hands reach the new mesh from behind, and the last view
-- looks through one of its openings.
local function aside(t: number): Vector3
	if t < film.cuts[1] / film.fps or t >= film.cuts[2] / film.fps then
		return Vector3.zero
	end
	return Vector3.new(-0.8 * (1 - smooth(4.7, 1.5, t)), 0, 0)
end
local BEHIND = Vector3.new(0, 0, -0.18)
local LAST_VIEW = Vector3.new(0.1, -0.33, 0)
-- The views close to the player's face: through the gate, over their shoulder, and as it passes.
local function close(t: number): boolean
	local frame, cuts = t * film.fps, film.cuts
	return (frame >= cuts[1] and frame < cuts[2]) or (frame >= cuts[4] and frame < cuts[6])
end

-- When each hand holds on: to the key, then to the mesh as it pushes, and later from the other side.
local function grips(t: number): FilmBody.Grips
	if t < film.cuts[1] / film.fps then
		return { left = 0, right = 1 }
	elseif t < M.shuts then
		return { left = 0, right = 1 - smooth(4.62, 0.58, t) }
	end
	return {
		left = smooth(M.mesh - 0.22, 0.3, t),
		right = smooth(M.mesh - 0.3, 0.3, t) * (1 - smooth(33.1, 0.8, t)),
	}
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
	-- The loose luggage steps aside for the scene.
	local luggage = workspace:FindFirstChild("Luggage")
	if luggage then
		luggage.Parent = nil
	end

	local set = Instance.new("Folder")
	set.Name = "GateScene"
	set.Parent = workspace
	-- What each group of lamps in the film is here: the hall from its far end to the player, the room,
	-- and the scene's own.
	local lamps = sceneLamps(set)
	local face = lamps.face[1].light.Parent :: BasePart
	lamps.lamp = { { light = lampLight, full = lampLight.Brightness } }
	lamps.room = litIn(room:WaitForChild("Lights"))
	lamps.hall2, lamps.hall3, lamps.hall4 = {}, {}, {}
	for _, item in litIn(behind) do
		local z = (item.light.Parent :: BasePart).Position.Z
		if item.light ~= lampLight then
			table.insert(
				if z < -68 then lamps.hall2 elseif z < -54 then lamps.hall3 else lamps.hall4,
				item
			)
		end
	end
	local shine, glass = lamp.Color, rgb(30, 32, 34)
	local ambientBefore = Lighting.Ambient

	local key = Storage:WaitForChild("SceneProps"):WaitForChild("Key"):Clone() :: Model
	local at = Film.load(film)
	local bodyNow = FilmBody.follow(player)
	local ghost: FilmGhost.FilmGhost? = nil
	local over = false
	-- Its avatar may still be loading, and the scene doesn't wait for that.
	task.spawn(function()
		local made = FilmGhost.new(FLOOR)
		if over then
			made.destroy()
		else
			ghost = made
		end
	end)

	local posing = RunService.PreSimulation:Connect(function()
		local t = elapsed()
		local row = at(t)
		local body = bodyNow()
		if body then
			body.pose(row, "body", {
				ground = FLOOR,
				grips = grips(t),
				offset = aside(t),
				nudge = if t >= M.shuts then { left = BEHIND, right = BEHIND } else nil,
			})
		end
		if ghost then
			ghost.pose(row)
		end
	end)

	local fov, rise = camera.FieldOfView, 0
	camera.CameraType = Enum.CameraType.Scriptable
	local view = RunService.PreRender:Connect(function()
		local t = elapsed()
		local row = at(t)
		local size = camera.ViewportSize
		local place = Film.place(row, "camera")
		if t >= film.cuts[#film.cuts] / film.fps then
			place += LAST_VIEW
		elseif close(t) then
			local body = bodyNow()
			rise = if body then body.rise else rise
			place += Vector3.new(0, rise, 0)
		end
		camera.CFrame = place
		camera.FieldOfView = Shot.wide(row.view[1], size.X, size.Y)
		camera.Focus = place * CFrame.new(0, 0, -15)

		if ghost then
			ghost.draw(row)
		end
		if row.keySeen[1] == 1 then
			key:PivotTo(Film.place(row, "key"))
			key.Parent = set
		else
			key.Parent = nil
		end
		local shut = smooth(M.slams, 0.08, t)
		swing(row.gate[1], smooth(M.clunk - 0.08, 0.12, t) - shut)
		Cars.setDoors(car, row.doors[1])

		face.Position =
			Vector3.new(row.faceLightAt[1], FLOOR + row.faceLightAt[2], row.faceLightAt[3])
		for name, group in lamps do
			setLights(group, row[`light.{name}`][1])
		end
		Cars.setPower(car, row["light.elevator"][1])
		-- The far lamp's glass goes with its light.
		lamp.Color = glass:Lerp(shine, row["light.lamp"][1])
		Lighting.Ambient = Color3.new():Lerp(ambient, row["light.ambient"][1])
		dark.BackgroundTransparency = 1 - row.black[1]
	end)

	-- Today's sounds, where one fits. The rest stays silent until the final ones are made.
	local drone = Sounds.loop("drone")
	local buzz = Sounds.motor()
	buzz.PlaybackSpeed = 0.8
	local beats: { Shot.Beat } = {}
	local function sound(moment: number, name: string, pitch: number, loudness: number)
		table.insert(beats, {
			at = moment,
			act = function()
				Sounds.play(name, pitch, loudness)
			end,
		})
	end
	sound(M.keyIn, "lock", 1, 1)
	sound(M.clunk, "unlock", 0.85, 1)
	sound(M.clunk + 0.02, "jam", 0.7, 0.6)
	sound(M.gives, "creak", 0.55, 1.2)
	sound(M.stop, "gate", 0.7, 0.6)
	table.insert(beats, { at = M.lampDies, act = killLamp })
	sound(M.lampDies, "out", 0.6, 0.45)
	for index, moment in { M.dark1, M.dark2, M.dark3, M.dark4 } do
		sound(moment, "out", 0.62 - 0.04 * index, 0.45 + 0.2 * index)
	end
	sound(M.there, "press", 1.4, 0.2)
	sound(M.there2, "press", 1.4, 0.25)
	sound(M.flinch, "breath", 1.1, 0.7)
	sound(25, "breath", 0.8, 1)
	sound(M.shuts, "creak", 0.75, 1.2)
	sound(M.slams, "gate", 0.85, 1.2)
	sound(M.mesh, "rattle", 0.8, 0.8)
	sound(M.doors - 0.05, "bell", 1, 0.8)
	sound(M.doors, "doors", 0.9, 1)
	sound(M.doorsShut, "jam", 0.6, 0.5)
	for _, moment in film.lists.playerSteps do
		sound(
			moment,
			"step",
			0.95 + math.random() * 0.1,
			if moment > 26 and moment < 28 then 0.9 else 0.55
		)
	end
	-- Both get smaller as it walks away.
	local function near(moment: number): number
		return 1 - 0.7 * smooth(M.slams, 4.3, moment)
	end
	for _, moment in film.lists.ghostSteps do
		sound(moment, "step", 0.62 + math.random() * 0.06, 0.8 * near(moment))
	end
	for _, moment in film.lists.strokes do
		sound(moment, "broom", 0.6, 1.3 * near(moment))
	end

	local step = Shot.beats(beats)
	repeat
		local t = elapsed()
		step(t)
		local hush = if t < M.silence then 1 else 0
		drone.Volume = 0.3 * smooth(M.firstStep, 5, t) * hush
			+ 0.4 * smooth(M.light, 1, t) * (1 - smooth(M.slams, M.looksUp - M.slams, t))
		buzz.Volume = if t < M.lampDies then 0.16 * smooth(M.backGlance, 1.5, t) else 0
		RunService.PreRender:Wait()
	until elapsed() >= film.frames / film.fps

	-- In the dark everything goes back, except the lamp.
	over = true
	view:Disconnect()
	posing:Disconnect()
	drone:Stop()
	buzz:Destroy()
	if ghost then
		ghost.destroy()
	end
	dark.BackgroundTransparency = 0
	swing(0, 0)
	-- It took the elevator. The doors stay shut until the car comes back.
	Cars.reset(car)
	Cars.setDoors(car, if comeBack then 0 else 1)
	for name, group in lamps do
		if name ~= "lamp" then
			setLights(group, 1)
		end
	end
	set:Destroy()
	key:Destroy()
	Lighting.Ambient = ambientBefore
	if luggage then
		luggage.Parent = workspace
	end
	local stand = Vector3.new(T.stand.x, T.stand.y, T.stand.z)
	local body = bodyNow()
	if body then
		body.root.CFrame = CFrame.lookAt(stand, stand - Vector3.zAxis)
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
	openDoors()
end

-- The key is in the first view: without this it only appears once it has loaded.
task.spawn(function()
	ContentProvider:PreloadAsync({ Storage:WaitForChild("SceneProps") })
end)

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
	Cars.setNeedle(car, SETTLED)
end
