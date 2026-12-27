-- The Night Guard's music. One track at a time; a change waits for the clock's next bar, where the two
-- tracks blend. Quieter for a moment under what the player must hear.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local rules = require(Shared:WaitForChild("Balance")).nightGuard.music
local Waltz = require(Shared:WaitForChild("Waltz"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

-- `zero` is the mixer's time at which this track's beginning was, or would have been.
type Track = { name: string, voice: AudioPlayer, zero: number, order: number? }

local GuardMusic = {}

local current: Track? = nil
-- The track that takes over, and when.
local coming: { track: Track, at: number }? = nil
-- What is dying away: from when, for how long, and how loud it was.
local fading: { [AudioPlayer]: { from: number, seconds: number, level: number } } = {}
-- How many decibels quieter, and until when.
local quieter, quietUntil, quiet = 0, 0, 0

local function begin(name: string, at: number, from: number): Track
	local voice = Sounds.voice(name)
	fading[voice] = nil
	voice:Stop()
	voice.Looping = true
	voice.Volume = 0
	voice.TimePosition = from
	return { name = name, voice = voice, zero = at - from, order = voice:Play(at) }
end

-- Call every frame with the track that suits the moment.
function GuardMusic.play(name: string)
	if coming or (current and current.name == name) or not Sounds.voice(name).IsReady then
		return
	end
	local now = SoundService:GetMixerTime()
	if current then
		local wait, start = Waltz.change(rules, current.name, name, now - current.zero)
		local track = begin(name, now + wait - rules.blend, start)
		coming = { track = track, at = now + wait }
	else
		-- Out of silence, from the top.
		current = begin(name, now + 0.05, 0)
	end
end

-- Dies away in this many seconds, from this moment on.
function GuardMusic.fade(seconds: number, from: number?)
	local start = from or SoundService:GetMixerTime()
	if coming then
		local track = coming.track
		if track.order and track.voice:Cancel(track.order) then
			track.voice:Stop()
		else
			fading[track.voice] = { from = start, seconds = seconds, level = track.voice.Volume }
		end
		coming = nil
	end
	if current then
		fading[current.voice] = { from = start, seconds = seconds, level = current.voice.Volume }
		current = nil
	end
end

-- The ending, on the clock's next tick.
function GuardMusic.finish(name: string)
	local now = SoundService:GetMixerTime()
	local at = now + (if current then Waltz.tick(rules, current.name, now - current.zero) else 0.05)
	GuardMusic.fade(rules.last, at)
	local voice = Sounds.voice(name)
	voice:Stop()
	voice.TimePosition = 0
	voice.Volume = 1
	voice:Play(at)
end

function GuardMusic.duck(decibels: number, seconds: number)
	local now = os.clock()
	quieter = if now < quietUntil then math.max(quieter, decibels) else decibels
	quietUntil = math.max(quietUntil, now + seconds)
end

function GuardMusic.step(dt: number)
	local wish = if os.clock() < quietUntil then quieter else 0
	quiet += (wish - quiet) * math.min(1, dt * (if wish > quiet then 14 else 4))
	local loud = 10 ^ (-quiet / 20)
	local now = SoundService:GetMixerTime()
	if coming and now >= coming.at then
		if current then
			current.voice:Stop()
		end
		current = coming.track
		coming = nil
	end
	-- From 0 to 1 while the two blend, just before the bar.
	local blend = if coming then math.clamp(1 - (coming.at - now) / rules.blend, 0, 1) else 0
	if coming then
		coming.track.voice.Volume = loud * math.sin(blend * math.pi / 2)
	end
	if current then
		current.voice.Volume = loud * math.cos(blend * math.pi / 2)
	end
	for voice, fade in fading do
		local left = 1 - math.max(now - fade.from, 0) / fade.seconds
		voice.Volume = fade.level * math.clamp(left, 0, 1) ^ 2
		if left <= 0 then
			voice:Stop()
			fading[voice] = nil
		end
	end
end

return GuardMusic
