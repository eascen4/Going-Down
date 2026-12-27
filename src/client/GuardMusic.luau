-- The Night Guard's music: one track at a time, quieter for a moment under what the player must hear.
local Sounds = require(script.Parent:WaitForChild("Sounds"))

-- Seconds to fade out, long when it dies away at the end.
local SWITCH, DYING = 0.1, 1.6

local GuardMusic = {}

local playing: string? = nil
local current: AudioPlayer? = nil
local fading: { [AudioPlayer]: number } = {}
-- How many decibels quieter, and until when.
local quieter, quietUntil, quiet = 0, 0, 0

-- Plays this track from its start, unless it is playing already. Nil fades out.
function GuardMusic.play(name: string?)
	if name == playing then
		return
	end
	if current then
		fading[current] = if name then SWITCH else DYING
	end
	playing, current = name, nil
	if name then
		local voice = Sounds.loop(name)
		fading[voice] = nil
		voice.Volume = 10 ^ (-quiet / 20)
		current = voice
	end
end

-- Silence at once.
function GuardMusic.cut()
	if current then
		current:Stop()
	end
	for voice in fading do
		voice:Stop()
	end
	table.clear(fading)
	playing, current = nil, nil
end

function GuardMusic.duck(decibels: number, seconds: number)
	local now = os.clock()
	quieter = if now < quietUntil then math.max(quieter, decibels) else decibels
	quietUntil = math.max(quietUntil, now + seconds)
end

function GuardMusic.step(dt: number)
	local wish = if os.clock() < quietUntil then quieter else 0
	quiet += (wish - quiet) * math.min(1, dt * (if wish > quiet then 30 else 6))
	if current then
		current.Volume = 10 ^ (-quiet / 20)
	end
	for voice, seconds in fading do
		voice.Volume = math.max(voice.Volume - dt / seconds, 0)
		if voice.Volume <= 0 then
			voice:Stop()
			fading[voice] = nil
		end
	end
end

return GuardMusic
