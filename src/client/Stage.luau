-- Clears the screen for a small scene and gives it back afterwards: menus and totals step aside, the
-- player stands still and out of the picture, and the camera is the scene's.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local FilmBody = require(script.Parent:WaitForChild("FilmBody"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Stage = {}

-- These stay: the scene's own, and what covers everything. The Night Guard's screen puts itself and the
-- light of his arena away once the player has left him.
local KEPT = {
	RideCurtain = true,
	TalkLine = true,
	TravelDoors = true,
	Playtest = true,
	NightGuard = true,
}
local PITCH, CAR_BACK = math.rad(26), 29.2

-- Runs `draw` every frame, after the camera scripts, until the scene is left. Leaving eases back to where
-- the camera was, or with `behind` to a view over the player's shoulder.
function Stage.enter(draw: () -> ()): (seconds: number, behind: boolean?) -> ()
	local hidden: { ScreenGui } = {}
	local bodyNow = FilmBody.follow(player)
	local from, view = camera.CFrame, camera.FieldOfView
	player:SetAttribute("InScene", true)
	camera.CameraType = Enum.CameraType.Scriptable
	local function hold()
		for _, screen in player.PlayerGui:GetChildren() do
			local ours = KEPT[screen.Name] or string.sub(screen.Name, 1, 7) == "Loading"
			if screen:IsA("ScreenGui") and screen.Enabled and not ours then
				screen.Enabled = false
				table.insert(hidden, screen)
			end
		end
		local body = bodyNow()
		if body then
			body.root.Anchored = true
			body.show("none")
		end
	end
	RunService:BindToRenderStep("Stage", Enum.RenderPriority.Camera.Value + 1, function()
		camera.CameraType = Enum.CameraType.Scriptable
		hold()
		draw()
	end)
	return function(seconds, behind)
		RunService:UnbindFromRenderStep("Stage")
		-- Someone who started over during the scene may still be waiting for the new body.
		local body = bodyNow()
		while not body do
			RunService.PreRender:Wait()
			body = bodyNow()
		end
		local to = from
		if body then
			body.show("all")
			if behind then
				view = 70 -- it may have begun in the middle of another scene
				-- Straight behind them, but no further back than the wall of the elevator.
				local target = body.root.Position + Vector3.new(0, 1.5, 0)
				local angle = CFrame.fromOrientation(-PITCH, 0, 0)
				local back = math.clamp((CAR_BACK - target.Z) / math.cos(PITCH), 1, 12)
				to = CFrame.new(target - angle.LookVector * back) * angle
			end
		end
		local started, first, wide = os.clock(), camera.CFrame, camera.FieldOfView
		while os.clock() - started < seconds do
			local k = (os.clock() - started) / seconds
			k = k * k * (3 - 2 * k)
			camera.CFrame = first:Lerp(to, k)
			camera.FieldOfView = wide + (view - wide) * k
			RunService.PreRender:Wait()
		end
		camera.CFrame, camera.FieldOfView = to, view
		body = bodyNow()
		if body then
			body.root.Anchored = false
			-- A new body doesn't get the camera by itself while a scene has it.
			camera.CameraSubject = body.character:FindFirstChildOfClass("Humanoid")
		end
		for _, screen in hidden do
			screen.Enabled = true
		end
		camera.CameraType = Enum.CameraType.Custom
		player:SetAttribute("InScene", false)
	end
end

return Stage
