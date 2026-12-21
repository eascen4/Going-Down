-- The sweeper's body: a pale copy of the player's own avatar, bent over a broom.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local rig = require(script.Parent:WaitForChild("Rig"))
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local PALE = rgb(206, 222, 232)
-- How see-through it is when it is fully there.
local CLEAR = 0.42
-- Seconds for one stroke of the broom, forward and back, and studs for one step.
local STROKE, STEP = 2.2, 2.5

export type Ghost = {
	model: Model,
	-- Where its feet are, and which way it faces.
	at: CFrame,
	-- Studs a second.
	speed: number,
	-- 1 while it sweeps, 0 while it carries the broom.
	sweeping: number,
	-- 1 with its head up and its face showing, 0 bent over the broom.
	upright: number,
	-- Which way the head turns, in degrees to its left.
	look: number,
	-- 1 is fully there, 0 is gone.
	presence: number,
	onStep: (() -> ())?,
	onStroke: (() -> ())?,
	-- Shows it in the world, or takes it out.
	show: (boolean) -> (),
	destroy: () -> (),
}

local function broomPart(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	return part
end

local Ghost = {}

function Ghost.new(): Ghost
	while not player.Character or not player:HasAppearanceLoaded() do
		task.wait(0.1)
	end
	local character = player.Character :: Model
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	character.Archivable = true
	local model = character:Clone()
	model.Name = "Sweeper"
	local body: { any } = {}
	for _, item in model:GetDescendants() do
		if
			item:IsA("LuaSourceContainer")
			or item:IsA("Tool")
			or item:IsA("ForceField")
			or item:IsA("BillboardGui")
			or item:IsA("ParticleEmitter")
			or item:IsA("Light")
		then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.CastShadow = false
			item.Anchored = item.Name == "HumanoidRootPart"
			if item.Transparency < 0.99 then
				table.insert(body, item)
			end
		elseif item:IsA("Decal") then
			table.insert(body, item)
		end
	end
	local copy = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	copy.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	copy.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	copy.EvaluateStateMachine = false
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local height = root.Size.Y / 2
		+ (if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight)

	local pallor = Instance.new("Highlight")
	pallor.FillColor = PALE
	pallor.OutlineTransparency = 1
	pallor.DepthMode = Enum.HighlightDepthMode.Occluded
	pallor.Parent = model

	local handle = broomPart(Vector3.new(0.16, 0.16, 5.4), rgb(150, 146, 136), Enum.Material.Wood)
	local block = broomPart(Vector3.new(2.3, 0.32, 0.42), rgb(120, 116, 108), Enum.Material.Wood)
	local bristles =
		broomPart(Vector3.new(2.2, 0.5, 0.34), rgb(170, 160, 132), Enum.Material.Fabric)
	for _, part in { handle, block, bristles } do
		part.Parent = model
		table.insert(body, part)
	end

	local bend = rig(model)
	local walked, stroked, held = 0, 0, 0
	local connections: { RBXScriptConnection } = {}

	local ghost: Ghost
	local function pose(dt: number)
		held += (ghost.sweeping - held) * math.min(1, dt * 4)
		local steps, strokes = math.floor(walked), math.floor(stroked)
		walked += ghost.speed * dt / STEP
		stroked += dt / STROKE
		if math.floor(walked) > steps and ghost.onStep then
			ghost.onStep()
		end
		if math.floor(stroked) > strokes and held > 0.5 and ghost.onStroke then
			ghost.onStroke()
		end
		local moving = math.min(ghost.speed / 3, 1)
		local swing = math.sin(walked * math.pi) * moving
		local push = math.sin(stroked * 2 * math.pi) * held
		root.CFrame = ghost.at * CFrame.new(0, height - 0.12 - 0.1 * math.abs(swing), 0)

		bend("LeftHip", 8 + 25 * swing, 0, 0)
		bend("RightHip", 8 - 25 * swing, 0, 0)
		bend("LeftKnee", -14 - 18 * math.max(-swing, 0), 0, 0)
		bend("RightKnee", -14 - 18 * math.max(swing, 0), 0, 0)
		bend("LeftAnkle", 5, 0, 0)
		bend("RightAnkle", 5, 0, 0)
		local bow = 1 - ghost.upright
		bend("Waist", -16 * bow - 6 * push, 5 * push, 0)
		bend("Neck", 2 - 18 * bow - 3 * math.sin(walked * math.pi * 2) * moving, ghost.look, 0)
		bend("RightShoulder", 42 + 16 * push, 0, -6)
		bend("RightElbow", 42 - 18 * push, 0, 0)
		bend("LeftShoulder", 56 + 16 * push, -24, 8)
		bend("LeftElbow", 58 - 18 * push, 0, 0)
	end

	local function draw()
		local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
		if hand and hand:IsA("BasePart") then
			local palm = (hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.25, 0)).Position
			local push = math.sin(stroked * 2 * math.pi) * held
			-- The head of the broom stays on the floor in front; the handle runs through the hand.
			local head = (ghost.at * CFrame.new(0.2, 0.55, -2.1 - 0.75 * push)).Position
			handle.CFrame = CFrame.lookAt(head, palm) * CFrame.new(0, 0, -2.7)
			local flat = ghost.at.Rotation + head
			block.CFrame = flat
			bristles.CFrame = flat * CFrame.new(0, -0.32, 0)
		end
		-- Head up, it is solid and less pale: see-through hair would cover its face.
		local clear = 1 - (1 - CLEAR * (1 - ghost.upright)) * ghost.presence
		for _, item in body do
			item.Transparency = clear
		end
		pallor.FillTransparency = 1 - (0.55 - 0.25 * ghost.upright) * ghost.presence
	end

	ghost = {
		model = model,
		at = CFrame.identity,
		speed = 0,
		sweeping = 0,
		upright = 0,
		look = 0,
		presence = 1,
		onStep = nil :: (() -> ())?,
		onStroke = nil :: (() -> ())?,
		show = function(shown: boolean)
			if shown == (model.Parent ~= nil) then
				return
			end
			if shown then
				model.Parent = workspace
				table.insert(connections, RunService.PreSimulation:Connect(pose))
				table.insert(connections, RunService.PreRender:Connect(draw))
			else
				for _, connection in connections do
					connection:Disconnect()
				end
				table.clear(connections)
				model.Parent = nil
			end
		end,
		destroy = function()
			ghost.show(false)
			model:Destroy()
		end,
	}
	return ghost
end

return Ghost
