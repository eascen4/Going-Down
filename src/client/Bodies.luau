-- Every player's body, on this device: which recorded movement each one does now. Scripts add a driver
-- for what they know about; the first one, by rank, that has something to show for a player gets the
-- whole body. The device moves the others' bodies too: joints that a script turns don't travel.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Skeleton = require(script.Parent:WaitForChild("Skeleton"))
local localPlayer = Players.LocalPlayer

local Bodies = {}

export type Who = {
	player: Player,
	-- Whether it is this device's own player.
	own: boolean,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	skeleton: Skeleton.Skeleton,
	floor: number,
	-- Studs a second over the floor, and whether the feet are on it.
	speed: number,
	grounded: boolean,
	-- The name of the movement it is doing.
	doing: string?,
}
export type Driver = (who: Who, dt: number) -> Skeleton.Shape?

type Ranked = { name: string, rank: number, run: Driver }
local drivers: { Ranked } = {}
local bodies: { [Player]: Who } = {}

-- Lower ranks go first.
function Bodies.add(name: string, rank: number, run: Driver)
	table.insert(drivers, { name = name, rank = rank, run = run })
	table.sort(drivers, function(a: Ranked, b: Ranked)
		return a.rank < b.rank
	end)
end

function Bodies.of(player: Player): Who?
	return bodies[player]
end

-- What another player did, as the server tells it.
local heard: { [string]: (player: Player, ...any) -> () } = {}
function Bodies.hear(what: string, run: (player: Player, ...any) -> ())
	heard[what] = run
end
local news = game:GetService("ReplicatedStorage"):WaitForChild("BodyMove") :: RemoteEvent
news.OnClientEvent:Connect(function(player: Player?, what: string, ...: any)
	if player and heard[what] then
		heard[what](player, ...)
	end
end)

-- Further away than this, or on another floor, nobody sees a movement.
local FAR, FLOOR = 150, 25

local function meet(player: Player): Who?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root or not character:IsDescendantOf(workspace) then
		return nil
	end
	local who = bodies[player]
	if not who or who.character ~= character or who.root ~= root then
		local fresh: Who = {
			player = player,
			own = player == localPlayer,
			character = character,
			humanoid = humanoid,
			root = root,
			skeleton = Skeleton.new(character),
			floor = 0,
			speed = 0,
			grounded = true,
			doing = nil,
		}
		bodies[player] = fresh
		return fresh
	end
	return who
end

local function step(who: Who, dt: number)
	local root = who.root
	who.doing = nil
	-- A scene poses the body itself. It cuts in, so there is nothing to ease out of.
	if who.humanoid.Health <= 0 or (who.own and localPlayer:GetAttribute("InScene")) then
		who.skeleton.drop()
		return
	end
	local away = root.Position - workspace.CurrentCamera.CFrame.Position
	if not who.own and (away.Magnitude > FAR or math.abs(away.Y) > FLOOR) then
		who.skeleton.drop()
		return
	end
	local speed = root.AssemblyLinearVelocity
	who.floor = tonumber(who.player:GetAttribute("Floor")) or 0
	who.speed = Vector3.new(speed.X, 0, speed.Z).Magnitude
	who.grounded = math.abs(speed.Y) < 4
	local shape: Skeleton.Shape? = nil
	-- Held still by a ride or the doors, nobody works.
	if not root.Anchored then
		for _, driver in drivers do
			shape = driver.run(who, dt)
			if shape then
				who.doing = driver.name
				break
			end
		end
	end
	who.skeleton.show(dt, shape)
end

-- After Roblox's own animations, before the bodies move.
RunService.PreSimulation:Connect(function(dt)
	for _, player in Players:GetPlayers() do
		local who = meet(player)
		if who then
			step(who, dt)
		else
			bodies[player] = nil
		end
	end
end)
Players.PlayerRemoving:Connect(function(player)
	bodies[player] = nil
end)

return Bodies
