-- The staff board beside floor four's elevator: five slots, one for each different badge. When the last
-- one is filled the elevator can be repaired.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local SLOTS = Balance.restart.badges
local rgb = Color3.fromRGB

-- The board, on the end wall to the left of the call button as you face the elevator.
local WALL = CFrame.new(11.9, -113.6, 19.9)
local folder = Instance.new("Folder")
folder.Name = "StaffSign"
local function part(size: Vector3, at: Vector3, color: Color3, material: Enum.Material): Part
	local item = Instance.new("Part")
	item.Size = size
	item.CFrame = WALL * CFrame.new(at)
	item.Color = color
	item.Material = material
	item.Anchored = true
	item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
	item.Parent = folder
	return item
end
local WOOD = Enum.Material.Wood
part(Vector3.new(5.4, 7.6, 0.3), Vector3.new(0, 0, -0.15), rgb(61, 36, 23), WOOD)
local panel = part(Vector3.new(5, 7.2, 0.1), Vector3.new(0, 0, -0.32), Kit.WOOD, WOOD)
local bar = part(Vector3.new(3.6, 0.16, 0.16), Vector3.new(0, 4.4, -0.95), rgb(168, 108, 52), WOOD)
bar.Material = Enum.Material.Neon
for _, x in { -1.25, 1.25 } do
	local arm = Vector3.new(x, 4.4, -0.5)
	part(Vector3.new(0.08, 0.08, 0.9), arm, Kit.BRASS, Enum.Material.Metal)
end
local glow = Instance.new("SurfaceLight")
glow.Face, glow.Angle, glow.Range = Enum.NormalId.Bottom, 120, 9
glow.Color, glow.Brightness = rgb(255, 184, 107), 1.2
glow.Parent = bar
folder.Parent = workspace

local gui = Instance.new("SurfaceGui")
gui.Name = "StaffSign"
gui.ResetOnSpawn = false
gui.Adornee = panel
gui.Face = Enum.NormalId.Front
gui.LightInfluence = 0.08
gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
gui.CanvasSize = Vector2.new(600, 864)
local back = Kit.box(gui, rgb(24, 20, 18), UDim2.new(), UDim2.fromScale(1, 1))
local border = Kit.box(back, Kit.WOOD, UDim2.fromOffset(12, 12), UDim2.new(1, -24, 1, -24))
border.BackgroundTransparency = 1
Kit.outline(border, Kit.BRASS, 4)
local heading = Kit.write(back, "STAFF ONLY", 74, Kit.CREAM)
heading.Font = Enum.Font.Antique
heading.Position, heading.Size = UDim2.fromOffset(0, 36), UDim2.new(1, 0, 0, 90)
Kit.box(back, Kit.BRASS, UDim2.fromOffset(40, 138), UDim2.new(1, -80, 0, 3))

local slots: { Frame } = {}
for index = 1, SLOTS do
	local place = UDim2.fromOffset(58, 170 + (index - 1) * 132)
	local slot = Kit.box(back, rgb(9, 8, 7), place, UDim2.fromOffset(484, 104))
	slot.ClipsDescendants = true
	slots[index] = slot
	-- Its rim is outside, so a plate slides in behind it.
	local rim = Kit.box(back, Kit.INK, place, slot.Size)
	rim.BackgroundTransparency = 1
	Kit.outline(rim, rgb(94, 70, 40), 4)
end
gui.Parent = player:WaitForChild("PlayerGui")

-- A brass nameplate. A new one slides in from the side.
local function fill(slot: Frame, name: string, new: boolean)
	local plate = Kit.box(slot, Kit.BRASS, UDim2.new(), UDim2.fromScale(1, 1))
	local card = Kit.box(plate, Kit.CREAM, UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -18))
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Antique
	label.Text = string.upper(name)
	label.TextColor3 = rgb(38, 26, 16)
	label.TextScaled = true
	label.Position, label.Size = UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.76)
	label.Parent = card
	local most = Instance.new("UITextSizeConstraint")
	most.MaxTextSize = 56
	most.Parent = label
	if new then
		plate.Position = UDim2.fromScale(1.05, 0)
		local info = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		TweenService:Create(plate, info, { Position = UDim2.new() }):Play()
	end
end

-- With every slot filled the elevator can be repaired. The server makes the prompt.
local call = workspace:WaitForChild("FloorFour"):WaitForChild("Elevator"):WaitForChild("CallButton")
local prompt = call:WaitForChild("Repair") :: ProximityPrompt
local enough = false
local function offer()
	prompt.Enabled = enough
		and not player:GetAttribute("DeepRepairStarted")
		and ((player:GetAttribute("Highest") :: number?) or 1) < Balance.restart.floor
		and not player:GetAttribute("InScene")
end
for _, name in { "DeepRepairStarted", "Highest", "InScene" } do
	player:GetAttributeChangedSignal(name):Connect(offer)
end
offer()

local shown: { [string]: boolean } = {}
local filled = 0
local function refresh(new: boolean)
	for _, badge in Balance.floorFour.badges do
		if filled < SLOTS and not shown[badge.key] and BadgeBook.count(badge.key) > 0 then
			shown[badge.key] = true
			filled += 1
			fill(slots[filled], badge.name, new)
			if new then
				Sounds.onFloor(4, "press", 0.8, 0.5)
			end
			if filled == SLOTS then
				-- A moment after the last plate has slid in.
				task.delay(if new then 0.8 else 0, function()
					enough = true
					offer()
					if new then
						Sounds.ready(4)
					end
				end)
			end
		end
	end
end
-- What a returning player already has is simply there.
while player:GetAttribute("Floor") == nil do
	player.AttributeChanged:Wait()
end
refresh(false)
BadgeBook.changed:Connect(function()
	refresh(true)
end)
