local player = game:GetService("Players").LocalPlayer
local storage = game:GetService("ReplicatedStorage")
local rules = require(storage:WaitForChild("Shared"):WaitForChild("Balance"))
local buy = storage:WaitForChild("BuyUpgrade") :: RemoteEvent
local gui = Instance.new("ScreenGui")
gui.Name = "LobbyHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local cream = Color3.fromRGB(255, 239, 202)
local green = Color3.fromRGB(23, 46, 39)
local brass = Color3.fromRGB(230, 184, 107)
local function style(label: TextLabel | TextButton)
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = cream
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = brass
	border.Transparency = 0.5
	border.Parent = label
end

local status = Instance.new("TextLabel")
status.Position = UDim2.fromOffset(12, 12)
status.Size = UDim2.fromOffset(224, 36)
status.BackgroundColor3 = green
style(status)
status.TextSize = 16
status.Parent = gui

local function upgrade(key: string, title: string, cost: number, index: number)
	local button = Instance.new("TextButton")
	local function layout()
		local size = gui.AbsoluteSize
		if size.Y < 500 and size.X >= 560 then
			button.Size = UDim2.fromOffset(154, 42)
			button.Position = UDim2.new(0.5, index * 160 - 157, 1, -52)
		else
			button.Size = UDim2.fromOffset(176, 38)
			button.Position = UDim2.fromOffset(12, 54 + index * 44)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	style(button)
	button.TextSize = 15
	button.Parent = gui
	button.Activated:Connect(function()
		buy:FireServer(key)
	end)
	return function(cash: number, active: boolean)
		local owned = player:GetAttribute(key) == true
		button.Visible = active
		button.Interactable = not owned and cash >= cost
		button.Text = title .. (if owned then " · Owned" else ` · ${cost}`)
		button.BackgroundColor3 = if button.Interactable then brass else green
		button.TextColor3 = if button.Interactable then green else cream
	end
end

local speed = upgrade("speed", "Faster drops", rules.speedCost, 0)
local quantity = upgrade("quantity", "More coins", rules.quantityCost, 1)
local function refresh()
	local cash = tonumber(player:GetAttribute("Cash")) or 0
	local arrived = player:GetAttribute("Floor") == 2
	local riding = player:GetAttribute("Riding") == true
	local destination = if arrived
		then "Floor 2"
		elseif riding then "Going down"
		else `Floor 2 · ${rules.elevatorCost}`
	status.Text = `Cash ${cash}    |    {destination}`
	speed(cash, not arrived and not riding)
	quantity(cash, not arrived and not riding)
end
player.AttributeChanged:Connect(refresh)
refresh()
