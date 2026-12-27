-- The sweeper in the gate's film: a pale copy of the player's own avatar with its broom. Ghost.luau
-- has the one that works on the floor afterwards.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Film = require(script.Parent:WaitForChild("Film"))
local FilmBody = require(script.Parent:WaitForChild("FilmBody"))
local Shot = require(Storage:WaitForChild("Shared"):WaitForChild("Shot"))
local player = Players.LocalPlayer
local PALE = Color3.fromRGB(206, 222, 232)

export type FilmGhost = {
	-- Moves its body; belongs before the physics of a frame.
	pose: (row: Shot.Row) -> (),
	-- Moves its broom, and shows as much of it as the film does.
	draw: (row: Shot.Row) -> (),
	destroy: () -> (),
}

local FilmGhost = {}

-- How firmly a hand holds the broom in the film: fully with the palm on its handle.
local function grip(row: Shot.Row, side: string): number
	local at = Film.place(row, "broomHandle")
		:PointToObjectSpace(FilmBody.palm(row, "ghost", side).Position)
	local along = at - Vector3.new(0, math.clamp(at.Y, 0, 3.9), 0)
	return math.clamp((0.95 - along.Magnitude) / 0.4, 0, 1)
end

-- Waits until the avatar is there to be copied.
function FilmGhost.new(ground: number): FilmGhost
	while not player.Character or not player:HasAppearanceLoaded() do
		task.wait(0.1)
	end
	local character = player.Character :: Model
	character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")
	character.Archivable = true
	local model = character:Clone()
	model.Name = "FilmGhost"
	local seen: { any } = {}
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
				table.insert(seen, item)
			end
		elseif item:IsA("Decal") then
			table.insert(seen, item)
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false

	local props = Storage:WaitForChild("SceneProps")
	local head = props:WaitForChild("BroomHead"):Clone() :: Model
	local handle = props:WaitForChild("BroomHandle"):Clone() :: Model
	for _, broom in { head, handle } do
		for _, item in broom:GetDescendants() do
			if item:IsA("BasePart") then
				item.CastShadow = false
				table.insert(seen, item)
			end
		end
		broom.Parent = model
	end
	local pallor = Instance.new("Highlight")
	pallor.FillColor = PALE
	pallor.OutlineTransparency = 1
	pallor.DepthMode = Enum.HighlightDepthMode.Occluded
	pallor.Parent = model
	local body = FilmBody.of(model)

	return {
		pose = function(row)
			if model.Parent then
				local grips = { left = grip(row, "Left"), right = grip(row, "Right") }
				body.pose(row, "ghost", { ground = ground, grips = grips })
			end
		end,
		draw = function(row)
			model.Parent = if row.ghostSeen[1] == 1 then workspace else nil
			head:PivotTo(Film.place(row, "broomHead"))
			handle:PivotTo(Film.place(row, "broomHandle"))
			for _, item in seen do
				item.Transparency = row.ghostClear[1]
			end
			pallor.FillTransparency = 1 - row.ghostPallor[1]
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return FilmGhost
