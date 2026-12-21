-- Tilt the first view down a little, so the machine shows above the player's head.
-- The camera scripts keep whatever direction the camera has, so setting it once is enough.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PITCH = math.rad(26)
local player = Players.LocalPlayer

local function tilt(character: Model)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local camera = workspace.CurrentCamera
	-- Roblox points the camera behind the character on its first frames; wait for that.
	repeat
		RunService.PreRender:Wait()
	until camera.CameraSubject == character:FindFirstChildOfClass("Humanoid")
	for _ = 1, 3 do
		RunService.PreRender:Wait()
	end
	local _, yaw = root.CFrame:ToOrientation()
	camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(-PITCH, yaw, 0)
	-- The loading screen waits for this before it lets the lamps settle.
	player:SetAttribute("FirstViewReady", true)
end

player.CharacterAdded:Connect(tilt)
if player.Character then
	tilt(player.Character)
end
