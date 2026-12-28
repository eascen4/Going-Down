-- The body while you pay: it steps up to the elevator's call button or the gate's lock and keeps a hand
-- on it for as long as you hold. The server measures the hold; this only shows it.
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local BodyMoves = require(Storage.Shared:WaitForChild("BodyMoves"))
local Bodies = require(script.Parent:WaitForChild("Bodies"))
local Clips = require(script.Parent:WaitForChild("Clips"))
local player = Players.LocalPlayer
local HOLD = Balance.repair.hold

-- `target` is what the hand touches, and `from` where that is seen from the body, facing it.
type Spot = { clip: Clips.Clip, target: Vector3, from: Vector3, turn: CFrame }
local button, lock = Clips.get("PayButton"), Clips.get("PayLock")
local function call(floor: string): Spot
	local part = workspace:WaitForChild(floor):WaitForChild("Elevator"):WaitForChild("CallButton")
	return {
		clip = button,
		target = (part :: BasePart).Position - Vector3.new(0, 0, 0.1),
		from = Vector3.new(0.75, 1.394, -1.9),
		turn = CFrame.Angles(0, math.pi, 0),
	}
end
local gate = workspace:WaitForChild("FloorThree"):WaitForChild("Cage"):WaitForChild("Gate")
local spots: { [string]: Spot } = {
	FloorOne = call("FloorOne"),
	FloorTwo = call("FloorTwo"),
	FloorFour = call("FloorFour"),
	Gate = {
		clip = lock,
		target = (gate:WaitForChild("Keyhole") :: BasePart).Position,
		from = Vector3.new(0.62, 1.82, -1.72),
		turn = CFrame.identity,
	},
}
-- A bigger body stands a little further off.
local function standOf(spot: Spot, size: number): Vector3
	return spot.target + spot.turn * (Vector3.new(-spot.from.X, 0, -spot.from.Z) * size)
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

type Payment = { spot: Spot, began: number, arrived: number?, released: number?, blocked: boolean }
local payments: { [Player]: Payment } = {}
local function begin(whose: Player, name: string)
	local spot = spots[name]
	if spot then
		payments[whose] =
			{ spot = spot, began = os.clock(), arrived = nil, released = nil, blocked = false }
	end
end
local function letGo(whose: Player)
	local payment = payments[whose]
	if payment then
		payment.released = payment.released or os.clock() - payment.began
	end
end
Bodies.hear("pay", begin)
Bodies.hear("letGo", letGo)
Players.PlayerRemoving:Connect(function(whose)
	payments[whose] = nil
end)

local function named(prompt: ProximityPrompt): string?
	if prompt.Name == "Unlock" then
		return "Gate"
	elseif prompt.Name == "Repair" then
		local floor = prompt:FindFirstAncestor("FloorOne")
			or prompt:FindFirstAncestor("FloorTwo")
			or prompt:FindFirstAncestor("FloorFour")
		return floor and floor.Name
	end
	return nil
end

-- Whether the way to the spot is free, for a body as wide as this one.
local function open(root: BasePart, to: Vector3): boolean
	local way = flat(to - root.Position)
	if way.Magnitude < 0.3 then
		return true
	end
	local ignore = RaycastParams.new()
	ignore.FilterDescendantsInstances = { root.Parent :: Instance }
	ignore.FilterType = Enum.RaycastFilterType.Exclude
	ignore.RespectCanCollide = true
	local at = root.CFrame.Rotation + root.Position
	return workspace:Blockcast(at, root.Size * Vector3.new(0.8, 0.9, 0.8), way, ignore) == nil
end

Prompts.PromptButtonHoldBegan:Connect(function(prompt, whose)
	local name = named(prompt)
	local who = Bodies.of(player)
	if whose == player and name and who then
		begin(player, name)
		local payment = payments[player]
		payment.blocked = not open(who.root, standOf(payment.spot, who.skeleton.size))
	end
end)
Prompts.PromptButtonHoldEnded:Connect(function(prompt, whose)
	if whose == player and named(prompt) then
		letGo(player)
	end
end)

-- Walks up to the spot, like the player would, unless they steer themselves.
local walk = game:GetService("StarterPlayer")
	:WaitForChild("PlayerModule")
	:WaitForChild("InputContexts")
	:WaitForChild("CharacterContext")
	:WaitForChild("MoveAction") :: InputAction
RunService:BindToRenderStep("PayWalk", Enum.RenderPriority.Input.Value + 1, function()
	local payment, who = payments[player], Bodies.of(player)
	if
		not payment
		or not who
		or payment.blocked
		or payment.arrived
		or payment.released
		or player:GetAttribute("InScene")
	then
		return
	end
	local push = walk:GetState()
	if
		(typeof(push) == "Vector2" and push.Magnitude > 0.05)
		or os.clock() - payment.began > HOLD * 0.7
	then
		payment.blocked = true
		return
	end
	local gap = flat(standOf(payment.spot, who.skeleton.size) - who.root.Position)
	who.humanoid:Move(gap.Unit * math.clamp(gap.Magnitude / 1.6, 0.3, 1), false)
end)

local NEAR = 0.35
Bodies.add("pay", 10, function(who, dt)
	local payment = payments[who.player]
	if not payment then
		return nil
	end
	local spot, size = payment.spot, who.skeleton.size
	local now = os.clock() - payment.began
	local gap = flat(standOf(spot, size) - who.root.Position).Magnitude
	if now > 3 or (payment.arrived and gap > 1.2) then
		payments[who.player] = nil
		return nil
	end
	local still = who.speed < 9
	if not payment.arrived and gap < (if who.own then NEAR else 0.9) and still then
		payment.arrived = now
	end
	if who.own and not payment.blocked and gap < 1.5 and not payment.released then
		-- Face it.
		local look = spot.turn + who.root.Position
		who.root.CFrame = who.root.CFrame:Lerp(look, math.min(1, dt * 14))
	end
	local marks = spot.clip.marks
	local frame = BodyMoves.payFrame(now, payment.arrived, payment.released, HOLD, marks.held)
	if not frame or frame >= spot.clip.frames - 1 then
		return nil
	end
	-- The hand is on it from the frame `touch` until `free`.
	local touch = math.clamp((frame - marks.touch + 4) / 4, 0, 1)
		* math.clamp((marks.free - frame) / 5, 0, 1)
	return {
		key = "pay",
		pose = Clips.pose(spot.clip, frame, false),
		lower = 1,
		upper = 1,
		right = { at = spot.target, amount = touch },
	}
end)
