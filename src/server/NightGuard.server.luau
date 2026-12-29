-- The Night Guard's fight, for every player whose Floor says they are with him.
-- For testing in Studio: with the attribute TestBoss on Workspace, Play starts here (TestCoins skips the
-- opening). With TestGrab too, a fight starts just before he takes the punch clock, and with TestEnding
-- it is won at once.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage.Shared.Balance)
local NightGuard = require(Storage.Shared.NightGuard)
local Victory = require(script.Parent.Victory)
local rules = Balance.nightGuard
local function testing(name: string): boolean
	return RunService:IsStudio() and workspace:GetAttribute(name) == true
end

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = Storage
	return event
end
local phaseBegan = remote("GuardPhase")
local caught = remote("GuardCaught")
local skip = remote("GuardSkip")

local CENTER = Vector3.new(rules.center.x, rules.center.y, rules.center.z)
local START = CFrame.new(CENTER + Vector3.new(0, 3.2, rules.arena * 0.85))

-- Pieces of broken pillars land on the floor and touch nothing else.
PhysicsService:RegisterCollisionGroup("GuardFloor")
PhysicsService:RegisterCollisionGroup("GuardDebris")
PhysicsService:CollisionGroupSetCollidable("GuardDebris", "Default", false)
PhysicsService:CollisionGroupSetCollidable("GuardDebris", "GuardDebris", false)

local arena = Instance.new("Folder")
arena.Name = "NightGuardArena"
local function disc(name: string, radius: number, top: number, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(4, radius * 2, radius * 2)
	part.CFrame = CFrame.new(CENTER + Vector3.new(0, top - 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.Slate
	part.CollisionGroup = "GuardFloor"
	part.Parent = arena
	return part
end
-- The floor is a stone clock face: a round middle and twelve sectors, two kinds in turn, each with its
-- pivot in the middle of the arena. A hidden disc under it is what everyone stands on.
disc("Floor", rules.arena + 1.5, 0, Color3.new()).Transparency = 1
local stone = Storage:WaitForChild("ArenaFloor")
local function lay(name: string, turn: number)
	local piece = stone:WaitForChild(name):Clone() :: MeshPart
	piece:PivotTo(CFrame.new(CENTER) * CFrame.Angles(0, turn, 0))
	piece.Parent = arena
end
lay("Middle", 0)
for hour = 1, 12 do
	lay(if hour % 2 == 0 then "SectorA" else "SectorB", hour * math.pi / 6)
end
disc("Outside", 200, -0.5, Color3.fromRGB(44, 52, 58))
-- Low enough to catch the wood and brass on the sides of the pillars.
for turn = 0, 3 do
	local lamp = Instance.new("Attachment")
	lamp.Name = "GuardLamp" -- the player's device puts these out in a scene
	lamp.WorldPosition = CENTER
		+ CFrame.Angles(0, turn * math.pi / 2 + 0.7, 0):VectorToWorldSpace(Vector3.new(33, 16, 0))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(130, 188, 234)
	light.Range = 60
	light.Brightness = 0.05
	light.Parent = lamp
	lamp.Parent = workspace.Terrain
end
-- Black all around, until there is something to see out there.
for turn = 0, 4 do
	local wall = Instance.new("Part")
	wall.Name = "Dark"
	wall.Size = Vector3.new(420, 420, 2)
	wall.CFrame = CFrame.new(CENTER + Vector3.new(0, 100, 0))
		* (if turn == 4
			then CFrame.Angles(math.pi / 2, 0, 0)
			else CFrame.Angles(0, turn * math.pi / 2, 0))
		* CFrame.new(0, 0, -198)
	wall.Anchored = true
	wall.Color = Color3.new()
	wall.Material = Enum.Material.SmoothPlastic
	wall.CastShadow = false
	wall.Parent = arena
end
local SIDES = 32
for index = 1, SIDES do
	local wall = Instance.new("Part")
	wall.Name = "Edge"
	wall.Size = Vector3.new(2 * rules.arena * math.tan(math.pi / SIDES) + 1, 80, 2)
	wall.CFrame = CFrame.new(CENTER)
		* CFrame.Angles(0, index * 2 * math.pi / SIDES, 0)
		* CFrame.new(0, 40, rules.arena + 1.6)
	wall.Anchored = true
	wall.Transparency = 1
	wall.CanQuery = false -- the camera sees through it
	wall.Parent = arena
end
arena.Parent = workspace

type Entry = {
	fight: typeof(NightGuard.new(rules, math.random)),
	root: BasePart?,
	-- Seconds since the fight ended.
	over: number,
	tried: boolean,
	-- The win is paid. The fight never starts again; what comes next is the lobby.
	paid: boolean,
}
local entries: { [Player]: Entry } = {}

local function show(player: Player, entry: Entry)
	local started = workspace:GetServerTimeNow() - entry.fight.elapsed
	phaseBegan:FireClient(player, entry.fight.phase, started)
end
local function publish(player: Player, fight: typeof(NightGuard.new(rules, math.random)))
	player:SetAttribute("GuardHearts", fight.hearts)
	player:SetAttribute("GuardProgress", fight.progress)
	player:SetAttribute("GuardWorking", fight.working)
end
local function start(player: Player, entry: Entry, root: BasePart)
	entry.root, entry.over = root, 0
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = START
	entry.fight:restart()
	if testing("TestGrab") and not entry.tried then
		entry.fight.stage, entry.fight.progress = 2, rules.marks[2] - 0.04
		entry.fight:skip()
	elseif testing("TestEnding") and not entry.tried then
		entry.fight:win()
	end
	entry.tried = true
	publish(player, entry.fight)
	show(player, entry)
end

local function finish(player: Player)
	entries[player] = nil
	Victory.over(player)
end

RunService.Heartbeat:Connect(function(dt)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Floor") ~= Balance.restart.floor then
			entries[player] = nil -- whoever leaves starts over next time
			continue
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
		-- Main holds the player still while their device loads and behind the doors.
		if not root or root.Anchored then
			continue
		end
		local entry: Entry = entries[player]
			or {
				fight = NightGuard.new(rules, math.random),
				root = nil :: BasePart?,
				over = 0,
				tried = false,
				paid = false,
			}
		entries[player] = entry
		local at = root.Position - CENTER
		if entry.paid and entry.root ~= root then
			-- Keep the paid ending and clock running across character resets.
			entry.root = root
			root.CFrame = if entry.fight.phase.kind == "back"
				then CFrame.new(CENTER + Vector3.new(0, 3.2, -9))
				else START
		elseif not entry.paid and (entry.root ~= root or at.Magnitude > 150) then
			start(player, entry, root)
			continue
		end
		local fight = entry.fight
		local news = fight:advance(dt, { x = at.X, z = at.Z })
		if news.caught then
			caught:FireClient(player)
		end
		publish(player, fight)
		if fight:takeWin() then
			entry.paid = Victory.beaten(player)
		end
		if news.changed then
			show(player, entry)
		end
		local kind = fight.phase.kind
		if kind == "back" then
			if fight.elapsed >= rules.back.seconds then
				finish(player)
			end
		elseif kind == "lost" or kind == "won" then
			entry.over += dt
			if entry.over >= (if kind == "lost" then rules.lostSeconds else rules.wonSeconds) then
				if entry.paid then
					fight:turnBack()
					show(player, entry)
				else
					start(player, entry, root)
				end
			end
		end
	end
end)
skip.OnServerEvent:Connect(function(player)
	local entry = entries[player]
	local fight = entry and entry.fight
	local wins = tonumber(player:GetAttribute("Run")) or 0
	if not entry or not fight or not NightGuard.canSkip(fight.phase.kind, wins) then
		return
	end
	-- A dead body may still be here until respawn. Leave also holds it until arrival.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		player:GetAttribute("Floor") ~= Balance.restart.floor
		or not humanoid
		or humanoid.Health <= 0
		or not entry.root
		or humanoid.RootPart ~= entry.root
		or entry.root.Anchored
	then
		return
	end
	if fight.phase.kind == "back" then
		finish(player)
	elseif fight.phase.kind == "won" then
		-- Skipping before the clock strikes counts as well.
		fight:turnBack()
		entry.paid = entry.paid or (fight:takeWin() and Victory.beaten(player))
		if entry.paid then
			show(player, entry)
		elseif entry.root then
			start(player, entry, entry.root)
		end
	elseif fight:skip() then
		show(player, entry)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	entries[player] = nil
end)
