-- The sound follows the badge's place on the staff list, even for the badges
-- whose blows are already at full strength.
local BadgeAudio = {}
local NOTES = { 0, 4, 7, 9, 12, 16, 19 }

function BadgeAudio.strength(index: number): number
	return math.clamp((index - 3) / 9, 0, 1)
end

function BadgeAudio.drawSpeed(index: number, slide: number): number?
	-- Room Zero and beyond. Start halfway through the slide with the ram, then
	-- leave a short silence before it drops. The inhale lasts 0.48s at speed 1.
	return if index >= 16 then 0.48 / math.min(0.55, slide * 0.34) else nil
end

type Note = { after: number, pitch: number, volume: number }

function BadgeAudio.notes(index: number, fresh: boolean): { Note }
	local notes: { Note } = {}
	local function add(after: number, semitones: number, volume: number)
		table.insert(notes, { after = after, pitch = 2 ^ (semitones / 12), volume = volume })
	end
	local count = math.min(math.ceil(index / 3), #NOTES)
	local volume = 0.59 + 0.45 * BadgeAudio.strength(index)
	for i = 1, count do
		add(0.076 + (i - 1) * 0.085, NOTES[i], volume * 0.92 ^ (i - 1))
	end
	if fresh then
		add(0.09 + count * 0.085, 14, 0.74)
		add(0.16 + count * 0.085, 19, 0.6)
	end
	return notes
end

return BadgeAudio
