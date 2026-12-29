-- The playtest panel: jump to a moment, or write down what felt wrong. Only in Studio; P opens it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
if not RunService:IsStudio() then
	return
end
local Moments = require(Storage:WaitForChild("Shared"):WaitForChild("Moments"))
local jump = Storage:WaitForChild("PlaytestJump") :: RemoteEvent
local note = Storage:WaitForChild("PlaytestNote") :: RemoteEvent
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local DARK, BUTTON, CREAM, DIM =
	rgb(24, 22, 20), rgb(58, 50, 42), rgb(255, 240, 208), rgb(170, 158, 136)
local WIDTH, ROW, GAP = 380, 38, 8

local gui = Instance.new("ScreenGui")
gui.Name = "Playtest" -- the opening leaves this one on screen during scenes
gui.ResetOnSpawn = false
gui.DisplayOrder = 2000 -- above the loading screen
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.BackgroundColor3 = DARK
panel.BackgroundTransparency = 0.08
panel.Active = true
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local function place(item: GuiObject, x: number, y: number, width: number, height: number)
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(width, height)
	item.BorderSizePixel = 0
	item.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = item
end
local function line(words: string, y: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.Text = words
	label.TextColor3 = DIM
	label.TextSize = 15
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	place(label, 16, y, WIDTH - 32, 22)
	return label
end
local function button(words: string, x: number, y: number, width: number): TextButton
	local item = Instance.new("TextButton")
	item.BackgroundColor3 = BUTTON
	item.Font = Enum.Font.GothamMedium
	item.Text = words
	item.TextColor3 = CREAM
	item.TextSize = 16
	place(item, x, y, width, ROW)
	return item
end

local jumps = workspace:GetAttribute("PlaytestJumps") == true
line(
	if jumps
		then "Jump to (Play restarts)"
		else "To jump, start with the Playtest button in Plugins",
	12
)
local half = (WIDTH - 32 - GAP) / 2
for index, moment in Moments.list do
	local column, row = (index - 1) % 2, (index - 1) // 2
	local item = button(moment.name, 16 + column * (half + GAP), 40 + row * (ROW + GAP), half)
	item.Name = moment.key
	item.AutoButtonColor = jumps
	item.TextTransparency = if jumps then 0 else 0.6
	if jumps then
		item.Activated:Connect(function()
			item.Text = "Restarting..."
			jump:FireServer(moment.key)
		end)
	end
end

local below = 40 + math.ceil(#Moments.list / 2) * (ROW + GAP) + 8
local status = line("What felt wrong?", below)
local box = Instance.new("TextBox")
box.Name = "Note"
box.BackgroundColor3 = BUTTON
box.ClearTextOnFocus = false
box.Font = Enum.Font.Gotham
box.MultiLine = true
box.PlaceholderColor3 = DIM
box.PlaceholderText = "Type here"
box.Text = ""
box.TextColor3 = CREAM
box.TextSize = 16
box.TextWrapped = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
place(box, 16, below + 28, WIDTH - 32, 84)
local padding = Instance.new("UIPadding")
padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
padding.Parent = box
local save = button("Save note", 16, below + 120, half)
save.Name = "Save"
local close = button("Close (P)", 16 + half + GAP, below + 120, half)
close.Name = "Close"
local height = below + 120 + ROW + 16
panel.Size = UDim2.fromOffset(WIDTH, height)

local function fit()
	local screen = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(screen.X / (WIDTH + 20), screen.Y / (height + 20)), 0.4, 1.3)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local sending: string? = nil
save.Activated:Connect(function()
	if sending then
		return
	end
	if #box.Text > Moments.noteBytes then
		status.Text = `Not saved. Split into {Moments.noteBytes}-byte notes.`
	elseif Moments.note(box.Text) then
		sending = box.Text
		status.Text = "Saving…"
		note:FireServer(box.Text, player:GetAttribute("InScene") == true)
	end
end)
note.OnClientEvent:Connect(function(saved: boolean)
	if not saved then
		status.Text = "Not saved. Check the note."
	elseif box.Text == sending then
		box.Text = ""
		status.Text = "Saved. Anything else?"
	else
		status.Text = "Previous note saved. New edits unsaved."
	end
	sending = nil
end)

local function toggle()
	gui.Enabled = not gui.Enabled
	-- The opening frees the mouse while this is set.
	player:SetAttribute("PlaytestOpen", gui.Enabled)
	if not gui.Enabled then
		box:ReleaseFocus()
		status.Text = "What felt wrong?"
	end
end
close.Activated:Connect(toggle)

local context = Instance.new("InputContext")
context.Name = "PlaytestContext"
local action = Instance.new("InputAction")
action.Name = "TogglePlaytest"
action.Type = Enum.InputActionType.Bool
local binding = Instance.new("InputBinding")
binding.KeyCode = Enum.KeyCode.P
binding.Parent = action
action.Parent = context
action.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then
		toggle()
	end
end)
context.Parent = Storage
