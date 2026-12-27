-- The sweeper's body: a pale copy of the player's own avatar, bent over a broom.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Clips = require(script.Parent:WaitForChild("Clips"))
local Skeleton = require(script.Parent:WaitForChild("Skeleton"))
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local PALE = rgb(206, 222, 232)
-- How see-through it is when it is fully there.
local CLEAR = 0.42
-- Seconds from one movement into the next.
local BLEND = 0.35
-- Whoever stands still for longer than this leans on the broom.
local PAUSE = 0.3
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
	-- Stands and leans on its broom.
	leaning: boolean,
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
	local broomParts: { [string]: Part } = { handle = handle, block = block, bristles = bristles }
	for _, part in broomParts do
		part.Parent = model
		table.insert(body, part)
	end

	local sweep, pour = Clips.get("GhostSweep"), Clips.get("GhostPour")
	local lean, walk = Clips.get("GhostLean"), Clips.get("GhostWalk")
	local skeleton = Skeleton.new(model)
	-- The broom's head and handle, from the middle of the root part, in what it does now. A new
	-- movement takes them over from the last one, like the joints.
	local now, age = walk, 0
	local broom: { [string]: CFrame } = {}
	local broomFrom: { [string]: CFrame } = {}
	local walked, stroked, stood = 0, 0, 0
	local connections: { RBXScriptConnection } = {}

	local ghost: Ghost
	-- After the sigh it keeps breathing on its broom, for as long as there is nothing to sweep.
	local function leanFrame(seconds: number): number
		local last = lean.frames - 1
		local frame = seconds * lean.fps
		if frame <= last then
			return frame
		end
		local back = last - lean.marks.sigh
		return last - back * 0.5 * (1 - math.cos((frame - last) / back * math.pi * 0.6))
	end
	-- Points along the handle, for a hand to hold.
	local function onHandle(palm: CFrame?): Skeleton.Reach?
		if not palm then
			return nil
		end
		local at = root.CFrame * broom.handle
		local along = math.clamp((palm.Position - at.Position):Dot(at.LookVector), -2.6, 2.6)
		return { at = at.Position + at.LookVector * along, amount = 1 }
	end
	local function pose(dt: number)
		local steps, strokes = math.floor(walked), math.floor(stroked)
		walked += ghost.speed * dt / STEP
		stroked += dt / STROKE
		if math.floor(walked) > steps and ghost.onStep then
			ghost.onStep()
		end
		if math.floor(stroked) > strokes and ghost.sweeping > 0.5 and ghost.onStroke then
			ghost.onStroke()
		end
		root.CFrame = ghost.at * CFrame.new(0, height, 0)

		stood = if ghost.speed > 0 then 0 else stood + dt
		local fresh = next(broom) == nil
		if fresh and stood > 0 then
			-- It is there all at once, already at rest.
			now, age, stood = lean, lean.marks.sigh / lean.fps, PAUSE + dt
		end
		local clip = if ghost.sweeping > 0.5
			then (if ghost.speed > 0 then sweep else pour)
			elseif ghost.leaning or stood > PAUSE then lean
			else walk
		age += dt
		if clip ~= now then
			-- Sweeping on the spot goes on with the same stroke.
			local same = (clip == pour or clip == sweep) and (now == pour or now == sweep)
			now, age = clip, 0
			if not same then
				broomFrom = table.clone(broom)
			end
		end
		local frame = if clip == lean
			then leanFrame(age)
			elseif clip == walk then ghost.speed / 5 * age * walk.fps / skeleton.size
			else stroked % 1 * clip.frames
		local loop = clip ~= lean
		local shape = Clips.pose(clip, frame, loop)
		if ghost.upright > 0 or ghost.look ~= 0 then
			-- Its face shows.
			shape = table.clone(shape)
			local straight = CFrame.Angles(math.rad(4), 0, 0)
			local turn = CFrame.Angles(0, math.rad(ghost.look), 0)
			shape.Waist = shape.Waist:Lerp(straight, ghost.upright)
			shape.Neck = turn * shape.Neck:Lerp(CFrame.new(), ghost.upright)
		end
		local k = math.min(age / BLEND, 1)
		k = k * k * (3 - 2 * k)
		for name in broomParts do
			local at = Clips.prop(clip, name, frame, loop)
			-- Its head stays on the floor, however tall the body is.
			at = at.Rotation
				+ at.Position * skeleton.size
				+ Vector3.new(0, 3.006 * skeleton.size - height, 0)
			local before = broomFrom[name]
			broom[name] = if before and k < 1 then before:Lerp(at, k) else at
		end
		local right = onHandle(skeleton.palm("Right"))
		local left = if clip == walk then nil else onHandle(skeleton.palm("Left"))
		skeleton.show(dt, {
			key = if clip == pour then sweep else clip,
			blend = if fresh then 0 else BLEND,
			pose = shape,
			lower = 1,
			upper = 1,
			right = right,
			left = left,
		})
	end

	local function draw()
		for name, part in broomParts do
			part.CFrame = root.CFrame * (broom[name] or CFrame.new(0, -50, 0))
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
		leaning = false,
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
				table.clear(broom)
				table.clear(broomFrom)
				stood = 0
				skeleton.drop()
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
