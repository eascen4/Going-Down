-- The background music of the floors, and the button that turns all music off. Tune decides what plays
-- when; this plays it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Balance"))
local Tune = require(Shared:WaitForChild("Tune"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local rules = Balance.music

-- The button ------------------------------------------------------------------------------------
-- A note beside the coin total. Its own screen, because the fight hides the total but not this.
local gui = Kit.screen("Music", 0, Enum.ScreenInsets.DeviceSafeInsets)
local button = Instance.new("TextButton")
button.Name = "Music"
button.Text = ""
button.AnchorPoint = Vector2.new(1, 0)
button.Size = UDim2.fromOffset(44, 44)
button.BackgroundColor3 = Color3.fromRGB(24, 22, 20)
button.BackgroundTransparency = 0.25
button.Parent = gui
Kit.round(button, UDim.new(0, 10))
local scale = Instance.new("UIScale")
scale.Parent = button
local function fit()
	-- The same sizes as the totals in Hud.
	local screen = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(screen.X, screen.Y) / 600, 1, 1.5)
	button.Position = UDim2.new(1, -16 - 146 * scale.Scale, 0, 4)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- Two notes under a beam, and a line through them when the music is off.
local note: { Frame } = {}
local function piece(x: number, y: number, w: number, h: number): Frame
	local item = Kit.box(button, Kit.CREAM, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h))
	table.insert(note, item)
	return item
end
Kit.round(piece(9, 27, 10, 8), UDim.new(0.5, 0))
Kit.round(piece(24, 25, 10, 8), UDim.new(0.5, 0))
piece(16, 12, 3, 19)
piece(31, 10, 3, 19)
piece(16, 10, 18, 5)
local line =
	Kit.box(button, Color3.fromRGB(201, 74, 58), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(38, 4))
line.AnchorPoint = Vector2.new(0.5, 0.5)
line.Rotation = -45
Kit.round(line, UDim.new(0.5, 0))

local off = false
local function show(seconds: number)
	line.Visible = off
	for _, item in note do
		item.BackgroundTransparency = if off then 0.55 else 0
	end
	Sounds.music(not off, seconds)
end
show(0)
-- The saved choice can arrive after this starts. Once the player has pressed, theirs counts.
local pressed = false
local function saved()
	if not pressed then
		off = player:GetAttribute("MusicOff") == true
		show(0)
	end
end
player:GetAttributeChangedSignal("MusicOff"):Connect(saved)
saved()
local tell = Storage:WaitForChild("MusicOff") :: RemoteEvent
button.Activated:Connect(function()
	pressed = true
	off = not off
	show(0.5)
	Sounds.play("press", if off then 1.1 else 1.3, 0.35)
	tell:FireServer(off)
end)

-- The music -------------------------------------------------------------------------------------
-- The Night Guard's floor and the lobby have no piece here: he brings his own music.
local tune = Tune.new(rules, math.random)
type Voices = { piece: AudioPlayer, ghost: AudioPlayer? }
local function voicesOf(floor: number): Voices
	return {
		piece = Sounds.voice(`floor-{floor}`),
		ghost = if floor == rules.ghostFloor then Sounds.voice("floor-ghost") else nil,
	}
end

-- After the gate scene the floor stays silent until the player has left it.
local silent: number? = nil
player:GetAttributeChangedSignal("GatePaid"):Connect(function()
	-- A new run takes the attribute away again.
	if player:GetAttribute("GatePaid") then
		silent = player:GetAttribute("Floor") :: number?
	end
end)

local near: { floor: number, voices: Voices }? = nil
local sounding: { floor: number, voices: Voices }? = nil
RunService.PreRender:Connect(function()
	local here = player:GetAttribute("Floor") :: number?
	-- In the Night Guard's scenes the button steps aside; in the fight it is there.
	button.Visible = here ~= Balance.restart.floor
		or workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable
	if here ~= silent then
		silent = nil
	end
	if here and rules.floors[here] and (not near or near.floor ~= here) then
		near = { floor = here, voices = voicesOf(here) }
	end
	local ready = near ~= nil and near.floor == here
	if ready and near then
		for _, voice in near.voices :: any do
			ready = ready and voice.IsReady
		end
	end
	local plays = ready
		and silent == nil
		and player:GetAttribute("Loading") == false
		and player:GetAttribute("InScene") == false
	local start = tune:step(os.clock(), {
		floor = if plays then here else nil,
		left = here ~= tune.floor,
		ghost = player:GetAttribute("Sweeper") == true,
		rolling = player:GetAttribute("Rolling") == true,
	})

	if sounding and sounding.floor ~= tune.floor then
		for _, voice in sounding.voices :: any do
			voice:Stop()
		end
		sounding = nil
	end
	if start and near then
		sounding = near
		-- Both at once and from the same place, so the ghost's answers fit the piece.
		for _, voice in near.voices :: any do
			voice.Looping = true
			voice.Volume = 0
			voice.TimePosition = start
			voice:Play()
		end
	end
	if sounding then
		local loud = rules.volume * tune.level
		sounding.voices.piece.Volume = loud
		if sounding.voices.ghost then
			sounding.voices.ghost.Volume = loud * tune.answer
		end
	end
end)
