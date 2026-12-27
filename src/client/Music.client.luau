-- The background music of the floors, and the button that turns all music off. Tune decides what plays
-- when; this plays it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local rules = require(Shared:WaitForChild("Balance")).music
local Tune = require(Shared:WaitForChild("Tune"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
-- The Night Guard's fight has its own music.
local fighting = workspace:GetAttribute("TestBoss") == true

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

if fighting then
	RunService.PreRender:Connect(function()
		button.Visible = workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable
	end)
	return
end

-- The music -------------------------------------------------------------------------------------
local tune = Tune.new(rules, math.random)
-- Floor three's tone is floor one's.
local TONES = { "tone-1", "tone-2", "tone-1", "tone-4" }
type Voices = { tone: AudioPlayer, phrase: AudioPlayer, answer: AudioPlayer? }
local function voicesOf(floor: number): Voices
	local phrases = `phrases-{floor}`
	return {
		tone = Sounds.voice(TONES[floor]),
		phrase = Sounds.voice(phrases),
		answer = if floor == rules.answer.floor then Sounds.voice(phrases, 2) else nil,
	}
end
local function start(voice: AudioPlayer, clip: Tune.Clip)
	voice:Stop()
	voice.PlaybackRegion = NumberRange.new(clip.at, clip.at + clip.seconds)
	voice.TimePosition = clip.at
	voice:Play()
end

-- After the gate scene the floor stays silent until the player has left it.
local silent: number? = nil
player:GetAttributeChangedSignal("GatePaid"):Connect(function()
	silent = player:GetAttribute("Floor") :: number?
end)

local near: { floor: number, voices: Voices }? = nil
local sounding: { floor: number, voices: Voices }? = nil
RunService.PreRender:Connect(function()
	local here = player:GetAttribute("Floor") :: number?
	if here ~= silent then
		silent = nil
	end
	if here and rules.floors[here] and (not near or near.floor ~= here) then
		near = { floor = here, voices = voicesOf(here) }
	end
	local ready = near ~= nil and near.voices.tone.IsReady and near.voices.phrase.IsReady
	local plays = ready
		and silent == nil
		and player:GetAttribute("Loading") == false
		and player:GetAttribute("InScene") == false
	local news = tune:step(os.clock(), {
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
	if tune.floor and not sounding and near then
		sounding = near
		near.voices.tone.Looping = true
		near.voices.tone.TimePosition = 0
		near.voices.tone.Volume = 0
		near.voices.tone:Play()
	end
	if not sounding then
		return
	end
	local voices = sounding.voices
	local loud = rules.volume * tune.level
	voices.tone.Volume = loud
	voices.phrase.Volume = loud
	if voices.answer then
		voices.answer.Volume = loud * rules.answer.level
	end
	if news.phrase then
		start(voices.phrase, Tune.clip(rules, sounding.floor, news.phrase))
	end
	if news.answer and voices.answer then
		start(voices.answer, Tune.clip(rules, sounding.floor, news.answer))
	end
end)
