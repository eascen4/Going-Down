-- The restocker in his corner of the lobby, from the first win on. Walking up to him opens his window; when
-- he has something new to say, an exclamation mark shows over his head and he says it first.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Boosts = require(script.Parent:WaitForChild("Boosts"))
local GuardDouble = require(script.Parent:WaitForChild("GuardDouble"))
local ScenePieces = require(script.Parent:WaitForChild("ScenePieces"))
local ShopWindow = require(script.Parent:WaitForChild("ShopWindow"))
local TalkScene = require(script.Parent:WaitForChild("TalkScene"))
local Token = require(script.Parent:WaitForChild("Token"))
local player = Players.LocalPlayer
local rules = Balance.restocker
local WHO, NAME = "restocker", "Restocker"
-- One sheet with his eight icons, made by restocker/window/icons.py in the assets folder.
local ICONS, CELL = "rbxassetid://140063900203289", 256

while ((player:GetAttribute("Run") :: number?) or 0) == 0 do
	player:GetAttributeChangedSignal("Run"):Wait()
end

-- Him ---------------------------------------------------------------------------------------------
local FLOOR = Balance.lobby.arrive.y - 3
local spot = Vector3.new(rules.at.x, FLOOR, rules.at.z)
-- He faces whoever comes from the elevator.
local facing = CFrame.lookAt(spot, Vector3.new(0, FLOOR, 6))
local folder = Instance.new("Folder")
folder.Name = "RestockerCorner"
folder.Parent = workspace
local source = Storage:WaitForChild("Restocker") :: Model
local him = GuardDouble.new(source, folder) :: GuardDouble.Double
him.model.Name = NAME
him.root.CFrame = facing + Vector3.new(0, him.ground, 0)
local head = him.model:WaitForChild("Head") :: BasePart
-- You can't walk through him.
local solid = Instance.new("Part")
solid.Name = "Solid"
solid.Size = Vector3.new(3.4, 6, 2.6)
solid.CFrame = facing + Vector3.new(0, 3, 0)
solid.Anchored, solid.Transparency, solid.CanQuery = true, 1, false
solid.Parent = folder
-- A warm lamp of his own, so he can be seen from the elevator.
local lamp = ScenePieces.lamp(
	folder,
	(facing * CFrame.new(1.5, 11, -5)).Position,
	Color3.fromRGB(255, 206, 150),
	24,
	spot + Vector3.new(0, 3, 0),
	62
)
lamp.Brightness = 1.5

local face = him.model:FindFirstChildWhichIsA("FaceControls", true)
if face then
	face.LeftLipCornerPuller, face.RightLipCornerPuller = 1, 1
	face.LeftInnerBrowRaiser, face.RightInnerBrowRaiser = 0.5, 0.5
end
local speaking = false
local look = 0
local function rootNow(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end
RunService.PreSimulation:Connect(function(dt)
	if player:GetAttribute("Floor") ~= 0 then
		return
	end
	-- Both arms hold the crate; his head follows the player.
	for side = -1, 1, 2 do
		local name = if side == -1 then "Left" else "Right"
		him.bend(name .. "Shoulder", 32, 0, side * 4)
		him.bend(name .. "Elbow", 58, 0, 0)
	end
	local root = rootNow()
	local wish = 0
	if root and not speaking then
		local at = him.root.CFrame:PointToObjectSpace(root.Position)
		if at.Z < 0 and at.Magnitude < 30 then
			wish = math.clamp(math.deg(math.atan2(-at.X, -at.Z)), -50, 50)
		end
	end
	look += (wish - look) * math.min(1, dt * 5)
	him.bend("Neck", 0, look, 0)
	if face then
		face.JawDrop = if speaking then 0.45 * math.abs(math.sin(os.clock() * 11)) else 0
	end
end)

-- Something new to say.
local mark = Instance.new("BillboardGui")
mark.Name = "News"
mark.Adornee = head
mark.Size = UDim2.new(1.5, 26, 2.6, 44)
mark.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
mark.LightInfluence = 0
mark.ResetOnSpawn = false
local bang = Instance.new("TextLabel")
bang.BackgroundTransparency = 1
bang.Size = UDim2.fromScale(1, 1)
bang.Font = Enum.Font.GothamBlack
bang.Text, bang.TextScaled = "!", true
bang.TextColor3 = Color3.fromRGB(255, 208, 74)
bang.Parent = mark
local edge = Instance.new("UIStroke")
edge.Color, edge.Thickness = Color3.fromRGB(26, 16, 12), 5
edge.Parent = bang
mark.Parent = player:WaitForChild("PlayerGui")
local function news(): string?
	return player:GetAttribute("says_" .. WHO) :: string?
end

-- His window ----------------------------------------------------------------------------------------
-- Closed by hand, it stays closed until the player has walked away and comes back.
local dismissed = false
-- His cap and hair are in place once he has been moved for the first time.
RunService.PostSimulation:Wait()
local ask = Storage:WaitForChild("BuyPerk") :: RemoteEvent
local window = ShopWindow.new({
	name = NAME,
	money = "Tokens",
	coin = Token.draw,
	face = function(frame)
		local view = Instance.new("ViewportFrame")
		view.BackgroundTransparency = 1
		view.Size = UDim2.fromScale(1, 1)
		view.Ambient, view.LightColor = Color3.fromRGB(190, 180, 170), Color3.fromRGB(255, 240, 220)
		view.LightDirection = facing:VectorToWorldSpace(Vector3.new(0.4, -0.6, 1))
		local copy = him.model:Clone()
		copy.Parent = view
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		local at = CFrame.new(head.Position) * facing.Rotation
		camera.CFrame =
			CFrame.lookAt(at * Vector3.new(0.5, 0.25, -4.1), at * Vector3.new(0, 0.15, 0))
		camera.Parent = view
		view.CurrentCamera = camera
		view.Parent = frame
	end,
	icon = function(frame, index)
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromScale(1, 1)
		picture.Image = ICONS
		picture.ImageRectSize = Vector2.new(CELL, CELL)
		picture.ImageRectOffset = Vector2.new((index - 1) % 4 * CELL, (index - 1) // 4 * CELL)
		picture.Parent = frame
	end,
	items = rules.items,
	levelOf = Boosts.level,
	buy = function(key, level)
		ask:FireServer(key, level)
	end,
	closed = function()
		dismissed = true
	end,
})

local heard = Storage:WaitForChild("Heard") :: RemoteEvent
RunService.PreRender:Connect(function()
	local here = player:GetAttribute("Floor") == 0
	local free = here and not player:GetAttribute("InScene")
	mark.Enabled = free and news() ~= nil
	mark.StudsOffsetWorldSpace = Vector3.new(0, 3.4 + 0.18 * math.abs(math.sin(os.clock() * 3)), 0)
	local root = rootNow()
	local gap = if root then (root.Position - spot) * Vector3.new(1, 0, 1) else Vector3.zero
	local away = if root and here then gap.Magnitude else math.huge
	if away > rules.far then
		dismissed = false
		window.close()
		return
	end
	if not free then
		window.close()
	elseif away <= rules.near and not dismissed and not window.isOpen() then
		local line = news()
		if line then
			speaking = false
			player:SetAttribute("OpenMenu", nil)
			-- Set at once, so the next frame doesn't start it again.
			player:SetAttribute("InScene", true)
			task.spawn(function()
				local eyes = facing + (head.Position - spot)
				TalkScene.play(NAME, line, eyes, function(on)
					speaking = on
				end)
				heard:FireServer(WHO)
				window.open()
			end)
			-- Heard here already; the server follows.
			player:SetAttribute("says_" .. WHO, nil)
		else
			window.open()
		end
	end
end)
