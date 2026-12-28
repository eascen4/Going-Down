-- A tiny scene for whoever talks: the camera goes to them, and their line is written at the bottom of
-- the screen. A click, a tap or a button finishes the line, and then leaves it.
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Stage = require(script.Parent:WaitForChild("Stage"))
local camera = workspace.CurrentCamera
local T = Balance.talk
local rgb = Color3.fromRGB

local TalkScene = {}

-- Returns when the line is over. `eyes` is where they look from, straight ahead. `speak` hears how far
-- the line is: true while it is being written.
function TalkScene.play(name: string, line: string, eyes: CFrame, speak: (boolean) -> ())
	local gui = Kit.screen("TalkLine", 30, Enum.ScreenInsets.None)
	local shade =
		Kit.box(gui, Color3.new(1, 1, 1), UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4))
	Kit.shade(shade, rgb(13, 9, 8), rgb(13, 9, 8));
	(shade:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 0.15),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	local function write(text: string, y: number, height: number, most: number, color: Color3)
		local label = Kit.write(gui, text, most, color)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position, label.Size = UDim2.fromScale(0.5, y), UDim2.fromScale(0.86, height)
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = most
		limit.Parent = label
		return label
	end
	write(name, 0.8, 0.055, 32, rgb(255, 185, 154))
	local said = write(line, 0.875, 0.085, 52, rgb(255, 246, 226))
	said.MaxVisibleGraphemes = 0

	-- Anywhere on the screen, so it needs no button of its own.
	local press = Instance.new("TextButton")
	press.BackgroundTransparency, press.Text = 1, ""
	press.Size = UDim2.fromScale(1, 1)
	press.Parent = gui
	local pressed = false
	press.Activated:Connect(function()
		pressed = true
	end)
	local context = Instance.new("InputContext")
	context.Name = "TalkContext"
	Kit.action(context, "FinishLine", { Enum.KeyCode.ButtonA, Enum.KeyCode.Space }, function()
		pressed = true
	end)
	context.Parent = Storage

	-- A little beside them, so they don't stare straight down the lens.
	local place = eyes * CFrame.new(1.1, 0.1, -6.4)
	local to = CFrame.lookAt(place.Position, eyes.Position - Vector3.new(0, 0.7, 0))
	local from, wide, started = camera.CFrame, camera.FieldOfView, os.clock()
	local leave = Stage.enter(function()
		local k = math.clamp((os.clock() - started) / T.reach, 0, 1)
		k = k * k * (3 - 2 * k)
		camera.CFrame = from:Lerp(to, k)
		camera.FieldOfView = wide + (48 - wide) * k
	end)
	task.wait(T.reach)
	speak(true)
	local letters = utf8.len(line) or #line
	local written = os.clock()
	pressed = false
	repeat
		RunService.PreRender:Wait()
		said.MaxVisibleGraphemes = math.floor((os.clock() - written) / T.letter)
	until said.MaxVisibleGraphemes >= letters or pressed
	said.MaxVisibleGraphemes = -1
	speak(false)
	pressed = false
	local full = os.clock()
	repeat
		RunService.PreRender:Wait()
	until pressed or os.clock() - full >= T.stay
	context:Destroy()
	gui:Destroy()
	leave(0.35)
end

return TalkScene
