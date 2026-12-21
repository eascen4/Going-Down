-- All sounds. They come from the Creator Store, free to use on Roblox: Pro Sound Effects (PSE)
-- and Daily Sounds (DS).
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer

type Clip = { asset: number, volume: number, voices: number, seconds: number? }
local clips: { [string]: Clip } = {
	coin = { asset = 130378474223829, volume = 0.17, voices = 6 }, -- DS Coin Pickup
	clink = { asset = 9125445715, volume = 0.16, voices = 2 }, -- PSE Coins Drop 3 Inch Medallions 11
	rattle = { asset = 9116797024, volume = 0.4, voices = 2, seconds = 0.8 }, -- PSE Metal Rattle Thick Shake 2
	press = { asset = 9120103801, volume = 0.6, voices = 1 }, -- PSE Toggle Switch Metal Industrial 32
	deny = { asset = 91501650514390, volume = 0.12, voices = 1 }, -- DS Error Buzz
	bell = { asset = 9114132512, volume = 0.7, voices = 1 }, -- PSE Door Chime 10
}
local HUM = 9112823813 -- PSE Light Bulb Buzz 2

local folder = Instance.new("Folder")
folder.Name = "GameSounds"
folder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = folder

local function wire(from: Instance, to: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = from
	link.TargetInstance = to
	link.Parent = from
end

local voices: { [string]: { AudioPlayer } } = {}
local nextVoice: { [string]: number } = {}
for name, clip in clips do
	voices[name] = {}
	nextVoice[name] = 0
	for _ = 1, clip.voices do
		local voice = Instance.new("AudioPlayer")
		voice.Name = name
		voice.Asset = `rbxassetid://{clip.asset}`
		voice.Parent = folder
		wire(voice, output)
		table.insert(voices[name], voice)
	end
end

local Sounds = {}

function Sounds.play(name: string, pitch: number?, loudness: number?)
	if player:GetAttribute("Loading") then
		return -- nothing sounds behind the loading screen
	end
	local clip = clips[name]
	nextVoice[name] = nextVoice[name] % clip.voices + 1
	local voice = voices[name][nextVoice[name]]
	local volume = clip.volume * (loudness or 1)
	voice:Stop()
	voice.TimePosition = 0
	voice.PlaybackSpeed = pitch or 1
	voice.Volume = volume
	voice:Play()
	if clip.seconds then
		-- Fade out long recordings instead of cutting them.
		local started = os.clock()
		voice:SetAttribute("Started", started)
		task.delay(clip.seconds, function()
			for step = 1, 8 do
				if voice:GetAttribute("Started") ~= started then
					return
				end
				voice.Volume = volume * (1 - step / 8)
				task.wait(0.03)
			end
			voice:Stop()
		end)
	end
end

-- Coins picked up in a row walk up and down a five-note scale, so a sweep sounds like a tune
-- instead of one note hammered over and over.
local scale = { 0, 2, 4, 7, 9, 12, 14 }
local run, lastCoin = 0, 0
function Sounds.coin(golden: boolean)
	local now = os.clock()
	if now - lastCoin > 0.9 then
		run = 0
	end
	if golden then
		Sounds.play("coin", 0.75, 1.6)
		task.delay(0.07, Sounds.play, "coin", 1.12, 1.4)
		task.delay(0.14, Sounds.play, "coin", 1.5, 1.3)
	elseif now - lastCoin > 0.05 then
		local round = 2 * (#scale - 1)
		local place = run % round
		local note = scale[(if place < #scale then place else round - place) + 1]
		Sounds.play("coin", 0.8 * 2 ^ (note / 12), math.max(0.6, 1 - run * 0.03))
		run += 1
	else
		return
	end
	lastCoin = now
end

-- The machine's electrical hum, louder as you get closer.
function Sounds.hum(source: BasePart)
	local voice = Instance.new("AudioPlayer")
	voice.Name = "hum"
	voice.Asset = `rbxassetid://{HUM}`
	voice.Looping = true
	voice.Volume = 0.35
	voice.PlaybackSpeed = 0.8
	local soften = Instance.new("AudioEqualizer")
	soften.HighGain = -24
	soften.MidGain = -8
	local speaker = Instance.new("AudioEmitter")
	speaker:SetDistanceAttenuation({ [0] = 1, [8] = 0.8, [25] = 0.35, [60] = 0.1 })
	voice.Parent = source
	soften.Parent = source
	speaker.Parent = source
	wire(voice, soften)
	wire(soften, speaker)
	if player:GetAttribute("Loading") then
		player:GetAttributeChangedSignal("Loading"):Once(function()
			voice:Play()
		end)
	else
		voice:Play()
	end
end

return Sounds
