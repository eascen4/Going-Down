-- All sounds. Most come from the Creator Store, free to use on Roblox: Pro Sound Effects (PSE)
-- and Daily Sounds (DS).
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer

type Clip = {
	asset: number,
	volume: number,
	voices: number,
	-- More recordings of the same sound, for its other voices, so repeats differ.
	takes: { number }?,
	seconds: number?,
	-- Rings on, as in a long hall.
	echo: boolean?,
	-- Only loaded once the Night Guard's fight asks for it.
	fight: boolean?,
	-- Load on the first visit and cut off even the ringing tails when travelling.
	badgeRoom: boolean?,
	music: boolean?,
	-- Comes from the Night Guard himself.
	his: boolean?,
}
local clips: { [string]: Clip } = {
	coin = { asset = 130378474223829, volume = 0.17, voices = 6 }, -- DS Coin Pickup
	clink = { asset = 9125445715, volume = 0.16, voices = 2 }, -- PSE Coins Drop 3 Inch Medallions 11
	rattle = { asset = 9116797024, volume = 0.4, voices = 2, seconds = 0.8 }, -- PSE Metal Rattle Thick Shake 2
	press = { asset = 9120103801, volume = 0.6, voices = 1 }, -- PSE Toggle Switch Metal Industrial 32
	tick = { asset = 9120103801, volume = 0.6, voices = 4 }, -- the same, for many in a row
	deny = { asset = 91501650514390, volume = 0.12, voices = 1 }, -- DS Error Buzz
	bell = { asset = 9114132512, volume = 0.7, voices = 1 }, -- PSE Door Chime 10
	-- The lost luggage.
	thump = { asset = 9113562288, volume = 0.9, voices = 4 }, -- PSE Box Grab Department Store Type 1
	land = { asset = 9113481803, volume = 0.35, voices = 3, seconds = 0.5 }, -- PSE Body Fall Wood 1
	rip = { asset = 9113834475, volume = 0.45, voices = 3 }, -- PSE Cloth Rips Tears Fast 17
	crack = { asset = 9120801590, volume = 0.8, voices = 1 }, -- PSE Wood Break 1
	keys = { asset = 9116173869, volume = 0.5, voices = 4 }, -- PSE Keys Grab Set Down 12
	-- The gate and the sweeper.
	step = { asset = 9120880564, volume = 0.5, voices = 3, echo = true }, -- PSE Wood Grab Muted Thuds 19
	gate = { asset = 9119633805, volume = 0.5, voices = 1 }, -- PSE Steel Lockers Open Close Full Length 2
	broom = { asset = 9118768773, volume = 0.22, voices = 2 }, -- PSE Sand Paper Rubbing Course Sheet On Wood 3
	lock = { asset = 9114143916, volume = 0.6, voices = 1, seconds = 1.1 }, -- PSE Door Lock Turn Deadbolt 4
	unlock = { asset = 9116836003, volume = 0.7, voices = 1, seconds = 1.2 }, -- PSE Metal Screen Security Door 10
	out = { asset = 9120103801, volume = 0.9, voices = 3, echo = true }, -- PSE Toggle Switch Metal Industrial 32
	breath = { asset = 9113586280, volume = 0.9, voices = 1 }, -- PSE Breath Exhale 20
	chill = { asset = 9113802218, volume = 0.5, voices = 1 }, -- PSE Choral Wind Exhale Breath Eerie 1
	drone = { asset = 9112795463, volume = 0.5, voices = 1 }, -- PSE Hollow Rumble 1
	-- The elevator.
	doors = { asset = 9114305290, volume = 0.5, voices = 1 }, -- PSE Elevator Doors Open Close 9
	phone = { asset = 9117304268, volume = 0.3, voices = 1 }, -- PSE Phone Ring 1920s Hand Crank Rattly Buzz 1
	jam = { asset = 9116684884, volume = 0.9, voices = 3 }, -- PSE Metal Impacts 5
	creak = { asset = 9116644054, volume = 0.3, voices = 1 }, -- PSE Metal Hatch Squeak Open Quickly Close 2
	rain = { asset = 9112854469, volume = 0.3, voices = 1 }, -- PSE Rain On Water 1
	thunder = { asset = 9120018411, volume = 0.9, voices = 2, seconds = 6 }, -- PSE Thunder Distant Rumble 1
	-- The badge press. One plucked steel tine plays the whole reward.
	flywheel = { asset = 122725226458989, volume = 0.019, voices = 1, badgeRoom = true },
	filament = { asset = 107736515720118, volume = 0.009, voices = 1, badgeRoom = true },
	pawl = { asset = 129429947648875, volume = 0.1, voices = 4, badgeRoom = true },
	badge = { asset = 80950583404224, volume = 0.092, voices = 2, badgeRoom = true },
	stamp = { asset = 114680233592161, volume = 1, voices = 1, badgeRoom = true },
	ironRoom = { asset = 84015157833725, volume = 0.34, voices = 3, badgeRoom = true },
	tine = { asset = 128798577754501, volume = 0.1, voices = 9, badgeRoom = true },
	draw = { asset = 132424715975212, volume = 0.155, voices = 1, badgeRoom = true },
	sigh = { asset = 88998541887077, volume = 0.089, voices = 2, badgeRoom = true },
	-- The Night Guard's fight, made for this game. Volumes as in the preview the user approved.
	calm = { asset = 115714697219148, volume = 1, voices = 1, fight = true, music = true },
	sweep = { asset = 76560344009547, volume = 1, voices = 1, fight = true, music = true },
	breaking = { asset = 81782582460852, volume = 1, voices = 1, fight = true, music = true },
	["lap-1"] = { asset = 133289077783760, volume = 1, voices = 1, fight = true, music = true },
	["lap-2"] = { asset = 133175392370824, volume = 1, voices = 1, fight = true, music = true },
	["lap-3"] = { asset = 138105118716138, volume = 1, voices = 1, fight = true, music = true },
	entrance = { asset = 130114047888915, volume = 1, voices = 1, fight = true },
	ending = { asset = 98660345841350, volume = 1, voices = 1, fight = true },
	blackout = { asset = 96293022518216, volume = 1, voices = 1, fight = true },
	marks = { asset = 134317664120009, volume = 0.89, voices = 1, fight = true },
	ring = { asset = 118288959016645, volume = 0.89, voices = 5, fight = true },
	warning = { asset = 84944161648531, volume = 0.89, voices = 2, fight = true },
	beam = { asset = 73838492812453, volume = 1, voices = 1, fight = true },
	caught = { asset = 90293955906132, volume = 1, voices = 1, fight = true },
	split = { asset = 100528855771481, volume = 0.89, voices = 2, fight = true },
	wrench = {
		asset = 117399400744754,
		takes = { 84543602791899, 73577898434021 },
		volume = 0.56,
		voices = 3,
		fight = true,
	},
	snap = { asset = 132954470088243, volume = 1, voices = 2, fight = true },
	rise = { asset = 77044703948383, volume = 0.94, voices = 2, fight = true },
	guardBreath = { asset = 94165832572334, volume = 1, voices = 1, fight = true, his = true },
	glide = { asset = 76920332870255, volume = 0.89, voices = 2, fight = true, his = true },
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

local hall = Instance.new("AudioReverb")
hall.DecayTime = 3.2
hall.WetLevel = -4
hall.Parent = folder
wire(hall, output)

local voices: { [string]: { AudioPlayer } } = {}
local nextVoice: { [string]: number } = {}
local function load(name: string, clip: Clip, speaker: Instance?)
	voices[name] = {}
	nextVoice[name] = 0
	for index = 1, clip.voices do
		local voice = Instance.new("AudioPlayer")
		voice.Name = name
		voice.Asset = `rbxassetid://{clip.takes and clip.takes[index - 1] or clip.asset}`
		voice.Parent = folder
		wire(voice, speaker or (if clip.echo then hall else output))
		table.insert(voices[name], voice)
	end
end
for name, clip in clips do
	if not clip.fight and not clip.badgeRoom then
		load(name, clip)
	end
end

local Sounds = {}

local inBadgeRoom = false
function Sounds.badgeRoom(here: boolean)
	if inBadgeRoom == here then
		return
	end
	inBadgeRoom = here
	for name, clip in clips do
		if clip.badgeRoom then
			if not voices[name] then
				load(name, clip)
			end
			if not here then
				for _, voice in voices[name] do
					voice:Stop()
				end
			elseif name == "flywheel" or name == "filament" then
				local voice = voices[name][1]
				voice.Looping = true
				voice.Volume = clip.volume
				voice:Play()
			end
		end
	end
end

function Sounds.flywheel(speed: number)
	if inBadgeRoom then
		local voice = voices.flywheel[1]
		voice.Volume = clips.flywheel.volume + 0.102 * speed
		voice.PlaybackSpeed = 0.57 + 0.5 * speed
	end
end

-- The Night Guard's fight. What he makes himself comes from where he is.
function Sounds.fight(him: BasePart)
	local speaker = Instance.new("AudioEmitter")
	speaker:SetDistanceAttenuation({ [0] = 1, [40] = 1, [120] = 0.45 })
	speaker.Parent = him
	for name, clip in clips do
		if clip.fight then
			load(name, clip, if clip.his then speaker else nil)
		end
	end
end
-- Cuts off everything in the fight but its music.
function Sounds.hush()
	for name, clip in clips do
		if clip.fight and not clip.music then
			for _, voice in voices[name] do
				voice:Stop()
			end
		end
	end
end

function Sounds.stop(name: string)
	for _, voice in voices[name] do
		voice:Stop()
	end
end

-- For whoever plays it by the mixer's time.
function Sounds.voice(name: string): AudioPlayer
	return voices[name][1]
end

function Sounds.play(name: string, pitch: number?, loudness: number?)
	local clip = clips[name]
	if player:GetAttribute("Loading") or (clip.badgeRoom and not inBadgeRoom) then
		return
	end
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
			if voice:GetAttribute("Started") == started then
				voice:Stop()
			end
		end)
	end
end

-- Starts it this many seconds in, to join a scene that has already begun.
function Sounds.join(name: string, seconds: number)
	Sounds.play(name)
	voices[name][nextVoice[name]].TimePosition = seconds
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
function Sounds.hum(source: BasePart): AudioPlayer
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
	return voice
end

-- Loops a clip from silence, for a scene to fade in and out.
function Sounds.loop(name: string): AudioPlayer
	local voice = voices[name][1]
	voice.Looping = true
	voice.Volume = 0
	voice:Play()
	return voice
end

-- The elevator's motor: the bulb buzz slowed into a low hum, silent until a scene raises it.
function Sounds.motor(): AudioPlayer
	local voice = Instance.new("AudioPlayer")
	voice.Name = "motor"
	voice.Asset = `rbxassetid://{HUM}`
	voice.Looping = true
	voice.Volume = 0
	voice.PlaybackSpeed = 0.42
	local soften = Instance.new("AudioEqualizer")
	soften.HighGain = -30
	soften.MidGain = -6
	soften.LowGain = 6
	voice.Parent = folder
	soften.Parent = folder
	wire(voice, soften)
	wire(soften, output)
	voice:Play()
	return voice
end

return Sounds
