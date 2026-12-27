local Balance = require("../src/shared/Balance")
local Audio = require("../src/client/BadgeAudio")

-- One note on everyday rolls. The reward climbs even after the animation reaches full strength.
local previous = 0
for index, badge in Balance.floorFour.badges do
	local notes = Audio.notes(index, false)
	local fresh = Audio.notes(index, true)
	assert(#notes == math.ceil(index / 3), `wrong number of notes for {badge.name}`)
	assert(#fresh == #notes + 2, "new kind gets a small flourish")
	assert(notes[#notes].pitch >= previous, `reward dropped in pitch at {badge.name}`)
	previous = notes[#notes].pitch
	for i, note in notes do
		assert(note.after > 0 and note.after < 0.8, "notes start after the blow")
		assert(i == 1 or note.pitch > notes[i - 1].pitch, "notes should climb")
		assert(fresh[i].pitch == note.pitch and fresh[i].after == note.after, "keep base reward")
	end
	assert(fresh[#fresh].after < 0.8, "new kind finishes before the next fast blow")
	for _, seconds in Balance.floorFour.upgrades[2].values do
		local slide = seconds * 0.8
		local speed = Audio.drawSpeed(index, slide)
		assert((speed ~= nil) == (index > #Balance.floorFour.badges - 5), badge.name)
		if speed then
			assert(0.48 / speed < slide / 2 - 0.085, "must hold its breath before the fall")
		end
	end
end
