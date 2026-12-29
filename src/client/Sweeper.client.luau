-- The sweeper at work on floor one: the figure, the pile it pushes, the coins dropping through the
-- grate, and the pipe they rattle down on floor two. The server decides everything it does.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Rules = require(Storage.Shared:WaitForChild("Sweeper"))
local Format = require(script.Parent:WaitForChild("Format"))
local Ghost = require(script.Parent:WaitForChild("Ghost"))
local Popups = require(script.Parent:WaitForChild("Popups"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local sweep = Storage:WaitForChild("Sweep") :: RemoteEvent
local take = Storage:WaitForChild("TakePile") :: RemoteEvent
local player = Players.LocalPlayer
local rules = Balance.sweeper
local GRATE = Vector3.new(rules.grate.x, 0, rules.grate.z)

type News = {
	leg: Rules.Leg?,
	gathered: { number },
	poured: number,
	taken: number,
	drops: number,
	x: number,
	z: number,
}

local rgb = Color3.fromRGB
local function floorNow(): number
	return tonumber(player:GetAttribute("Floor")) or 1
end
local function rootNow(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end
-- Fades with distance from the view.
local function loudness(at: Vector3): number
	local away = (workspace.CurrentCamera.CFrame.Position - at).Magnitude
	return math.clamp(1.15 - away / 45, 0.1, 1)
end

-- The pile ----------------------------------------------------------------------------------------
-- A fixed set of coins; more of them show as it grows.
local MOST = 26
local AWAY = CFrame.new(0, -10, 0)
local folder = Instance.new("Folder")
folder.Name = "SweptPile"
folder.Parent = workspace
type Disc = { part: Part, side: Vector3, turn: CFrame }
local discs: { Disc } = {}
for index = 1, MOST do
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.26, 1.35, 1.35)
	part.Color = if index % 3 == 0 then rgb(222, 158, 44) else rgb(255, 205, 70)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.CFrame = AWAY
	part.Parent = folder
	local angle, out = index * 2.4, 0.4 * math.sqrt(index - 1)
	table.insert(discs, {
		part = part,
		side = Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out),
		turn = CFrame.Angles(0, angle, 0)
			* CFrame.Angles(0, 0, math.pi / 2 + math.sin(index * 5) * 0.4),
	})
end

local function shown(drops: number): number
	return if drops == 0 then 0 else math.clamp(math.ceil(drops * MOST / rules.load), 1, MOST)
end
-- Highest in the middle.
local function inPile(at: Vector3, index: number, count: number): CFrame
	local disc = discs[index]
	local up = 0.14 + math.max(math.sqrt(count) - math.sqrt(index), 0) * 0.34
	return CFrame.new(at + disc.side + Vector3.new(0, up, 0)) * disc.turn
end

-- What the server says ----------------------------------------------------------------------------
local leg: Rules.Leg? = nil
local legStarted, drops, pileHere = 0, 0, Vector3.zero
-- Coins leaving the pile, down the grate or into the player's hands.
local leaving: { how: "pour" | "take", count: number, since: number, from: Vector3 }? = nil

local pipe = workspace:WaitForChild("FloorTwo"):WaitForChild("CoinPipe") :: Model
local pipeRest = pipe:GetPivot()
local PIPE_SHAKE = 0.3
local pipeShake = PIPE_SHAKE
local function byThePipe(): boolean
	return floorNow() == 2 and not player:GetAttribute("InScene")
end
-- Coins knocking their way down to the box.
local function rattlePipe()
	local loud = 0.75 * loudness(pipeRest.Position)
	for index, wait in { 0, 0.13, 0.36, 0.52, 0.8, 0.94 } do
		task.delay(wait, function()
			if byThePipe() then
				Sounds.onFloor(2, "clink", 1.1 - index * 0.07 + math.random() * 0.1, loud)
				pipeShake = 0
			end
		end)
	end
	task.delay(1.15, function()
		if byThePipe() then
			Sounds.onFloor(2, "thump", 1.5, 0.35 * loud)
		end
	end)
end

sweep.OnClientEvent:Connect(function(news: News)
	local here = floorNow() == 1
	local count = shown(drops)
	drops = news.drops
	if news.leg then
		leg, legStarted = news.leg, os.clock()
	end
	if news.poured > 0 then
		leaving = { how = "pour", count = count, since = os.clock(), from = GRATE }
		if here then
			Popups.show(GRATE + Vector3.new(0, 1.5, 0), `+{Format.number(news.poured)}`, false)
			for index = 0, 3 do
				local loud = 0.9 * loudness(GRATE)
				task.delay(index * 0.24, Sounds.onFloor, 1, "clink", 1.2 - index * 0.12, loud)
			end
		elseif floorNow() == 2 then
			task.delay(0.6, rattlePipe)
		end
	elseif news.taken > 0 then
		leaving = { how = "take", count = count, since = os.clock(), from = pileHere }
		Popups.show(pileHere + Vector3.new(0, 1.2, 0), `+{Format.number(news.taken)}`, true)
		for index = 0, 5 do
			task.delay(0.15 + index * 0.06, Sounds.coin, false)
		end
	end
end)

-- Drawing -----------------------------------------------------------------------------------------
local moving: { BasePart }, places: { CFrame } = {}, {}
local function drawPile(root: BasePart?)
	local out = leaving
	local gone = if out then out.count else 0
	if out then
		local t = os.clock() - out.since
		for index = 1, out.count do
			local wait = (index - 1) / out.count * (if out.how == "pour" then 0.9 else 0.3)
			local k = math.clamp((t - wait) / 0.32, 0, 1)
			local from = inPile(out.from, index, out.count)
			local to = from
			if out.how == "pour" then
				-- In through the bars, then down.
				local into = from.Position:Lerp(GRATE + discs[index].side * 0.9, math.min(k * 2, 1))
				local fall = math.max(k - 0.4, 0) ^ 2 * 8
				to = CFrame.new(into - Vector3.new(0, fall, 0)) * from.Rotation
			elseif root then
				local arc = Vector3.new(0, 3 * math.sin(k * math.pi), 0)
				to = CFrame.new(from.Position:Lerp(root.Position, k * k) + arc)
					* from.Rotation
					* CFrame.Angles(k * 9, 0, 0)
			end
			table.insert(moving, discs[index].part)
			table.insert(places, if k == 1 then AWAY else to)
		end
		if t > 1.3 then
			leaving = nil
		end
	end
	local count = if gone > 0 then 0 else shown(drops)
	for index = gone + 1, MOST do
		table.insert(moving, discs[index].part)
		table.insert(places, if index <= count then inPile(pileHere, index, count) else AWAY)
	end
	workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moving)
	table.clear(places)
end

local facing = CFrame.identity
local function follow(figure: Ghost.Ghost, now: Rules.Leg, dt: number)
	local k = if now.seconds > 0
		then math.clamp((os.clock() - legStarted) / now.seconds, 0, 1)
		else 1
	local from, to = Vector3.new(now.x, 0, now.z), Vector3.new(now.toX, 0, now.toZ)
	local at = from:Lerp(to, k)
	local gap = GRATE - at
	local busy = now.mode == "push" or now.mode == "pour"
	figure.speed = if k < 1 then (to - from).Magnitude / math.max(now.seconds, 0.01) else 0
	figure.sweeping = if busy then 1 else 0
	figure.leaning = now.mode == "rest"
	-- Pushing, it faces the grate; walking, where it goes.
	local ahead = if busy then gap else to - from
	if ahead.Magnitude > 0.05 then
		facing = facing:Lerp(CFrame.lookAt(Vector3.zero, ahead), math.min(1, dt * 4))
	end
	figure.at = facing.Rotation + at
	local reach = math.min(rules.ahead, gap.Magnitude)
	pileHere = at + (if gap.Magnitude > 0.01 then gap.Unit * reach else Vector3.zero)
end

local ghost: Ghost.Ghost? = nil
local building = false
local function build()
	local made = Ghost.new()
	made.onStroke = function()
		if floorNow() == 1 and not player:GetAttribute("InScene") then
			Sounds.onFloor(1, "broom", 0.7 + math.random() * 0.1, loudness(made.at.Position))
		end
	end
	ghost = made
end

local askedAt = 0
RunService.PreRender:Connect(function(dt)
	if pipeShake < PIPE_SHAKE then
		pipeShake = math.min(pipeShake + dt, PIPE_SHAKE)
		local size = 0.05 * (1 - pipeShake / PIPE_SHAKE)
		local way = Vector3.new(math.sin(pipeShake * 90), 0, math.cos(pipeShake * 70))
		pipe:PivotTo(pipeRest + way * size)
	end
	local now, figure = leg, ghost
	if not now then
		return
	elseif not figure then
		if not building then
			building = true
			task.spawn(build)
		end
		return
	end
	local here = floorNow() == 1
	figure.show(here)
	folder.Parent = if here then workspace else nil
	if not here then
		return
	end
	follow(figure, now, dt)
	local root = rootNow()
	drawPile(root)
	-- Walking through the pile takes it.
	if root and now.mode == "push" and drops > 0 and not player:GetAttribute("InScene") then
		local gap = root.Position - pileHere
		local close = gap.X ^ 2 + gap.Z ^ 2 <= rules.grab ^ 2
		if close and os.clock() - askedAt > 0.5 then
			askedAt = os.clock()
			take:FireServer()
		end
	end
end)
