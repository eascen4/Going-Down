-- Playing the filmed cutscenes: reading packed frames, blending between them but never across a cut,
-- fitting the picture to a narrow screen, and keeping the films in step with the server's times.
local Balance = require("../src/shared/Balance")
local Shot = require("../src/shared/Shot")
local Gate = require("../src/client/shots/Gate")
local Opening = require("../src/client/shots/Opening")
local RepairFirst = require("../src/client/shots/RepairFirst")
local RepairLater = require("../src/client/shots/RepairLater")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

for _, offset in { 0, -40, -120 } do
	for _, scale in { 1, 1.1, 0.9 } do
		local y = 2.5
		assert(
			near(Shot.lift(y + offset, 0, offset, scale), y * (scale - 1)),
			"repair feet moved floors"
		)
	end
end

-- A small film: four frames with a place, a turn, and something that is either there or not. The
-- place jumps at the cut after frame 1.
local function pack(columns: { { number } }): buffer
	local raw, at = buffer.create(#columns * #columns[1] * 3), 0
	for _, column in columns do
		local steps, last = {}, 0
		for _, value in column do
			local change = value - last
			last = value
			table.insert(steps, if change >= 0 then change * 2 else -change * 2 - 1)
		end
		for shift = 0, 2 do
			for _, step in steps do
				buffer.writeu8(raw, at, step // 256 ^ shift % 256)
				at += 1
			end
		end
	end
	return raw
end
local small: Shot.Film = {
	fps = 10,
	frames = 4,
	cuts = { 1 },
	marks = {},
	lists = {},
	channels = {
		{ name = "place", wide = 2, scale = 100, step = false },
		{ name = "seen", wide = 1, scale = 1, step = true },
	},
	size = 36,
	data = "",
}
local at = Shot.read(small, pack({ { 0, 100, -90000, -90200 }, { 5, 5, 5, 5 }, { 0, 1, 1, 0 } }))
assert(near(at(0).place[1], 0) and near(at(0).place[2], 0.05), "does not start at the first frame")
assert(near(at(0.05).place[1], 0.5), "does not blend between frames")
assert(at(0.05).seen[1] == 0, "blends something that is there or not")
assert(near(at(0.1).place[1], 1), "wrong at a frame")
assert(near(at(0.19).place[1], 1), "blends across a cut")
assert(near(at(0.2).place[1], -900), "wrong after a cut")
assert(near(at(0.25).place[1], -901), "wrong between the last frames")
assert(near(at(9).place[1], -902) and near(at(-1).place[1], 0), "runs past an end")
assert(not pcall(Shot.read, small, buffer.create(35)), "accepted a damaged film")
-- A time computed from a clock can fall a hair before the frame it means.
assert(near(at(0.2 - 1e-9).place[1], -900), "a cut comes a frame late")

-- Screens. The films are wide; on a narrow one the view widens instead of losing its sides.
assert(near(Shot.wide(50, 1920, 1080), 50), "changes the film's own picture")
assert(near(Shot.wide(50, 2400, 1080), 50), "changes the picture on a wide phone")
local tablet = Shot.wide(50, 1024, 768)
assert(tablet > 50 and tablet < 70, "a tablet loses the sides")
local upright = Shot.wide(50, 400, 860)
assert(
	upright > tablet and upright <= 100,
	"a phone held upright is not widened, or bends the picture"
)
assert(Shot.wide(110, 400, 860) == 110, "narrows a wide view")

-- The elevator's entrance from the front keeps today's rule: move back instead.
local flat, still = Shot.entrance(1920, 1080)
assert(math.abs(flat - 54.815) < 0.01 and still == 0, "the entrance is not seen as in the film")
local tall, back = Shot.entrance(400, 860)
assert(back > 5, "a narrow screen does not move back")
local across = 2 * (13.5 + back) * math.tan(math.rad(tall / 2)) * 400 / 860
assert(across >= 21.9, "a narrow screen cuts off the entrance")

local dark = false
local lamp = Shot.beats({
	{
		at = Gate.marks.lampDies,
		act = function()
			dark = true
		end,
		permanent = true,
	},
})
lamp(Gate.marks.lampDies + 0.6)
assert(dark, "stalled frame left lamp lit")

-- Sounds and such: once each, in order, and not all at once for somebody who comes in late.
local heard = {}
local function beat(moment: number, name: string): Shot.Beat
	return {
		at = moment,
		act = function()
			table.insert(heard, name)
		end,
	}
end
local list = { beat(2, "second"), beat(1, "first"), beat(9, "last") }
local step = Shot.beats(list)
step(0.5)
assert(#heard == 0, "too early")
step(1.1)
step(1.2)
step(2)
assert(table.concat(heard, " ") == "first second", "wrong order, or twice")
Shot.beats(list)(8)
assert(#heard == 2, "somebody who comes late hears everything at once")
assert(list[1].at == 2, "changed the list it was given")

-- The films themselves.
local films: { [string]: Shot.Film } =
	{ Opening = Opening, First = RepairFirst, Later = RepairLater, Gate = Gate }
for name, film in films do
	local columns = 0
	for _, channel in film.channels do
		columns += channel.wide
	end
	assert(film.size == columns * film.frames * 3, name .. ": the size does not match the channels")
	local last = -1
	for _, cut in film.cuts do
		assert(cut > last and cut < film.frames - 1, name .. ": a cut is out of order")
		last = cut
	end
	for mark, seconds in film.marks do
		assert(seconds <= film.frames / film.fps, `{name}: {mark} comes after the end`)
	end
end

-- These cues are now in fixed recordings. Retiming a shot also means remixing its track.
local recorded: { [string]: { [string]: number } } = {
	Opening = { phoneStops = 9.7, drop = 11.9, bump = 13.9, jam = 15.1, rattle = 19 },
	First = { slip = 0.8, clunk = 3, motor = 3.98, ding = 4.72, bell = 11.3 },
	Later = { turn = 0.2, clunk = 0.74, motor = 0.86, ding = 1.4, bell = 5.15 },
	Gate = { scrape = 0.7, clunk = 2.52, bows = 21.75, slams = 26.9, mesh = 27.12 },
}
for name, cues in recorded do
	for mark, seconds in cues do
		assert(
			near(films[name].marks[mark], seconds),
			`{name}: {mark} is out of sync with the audio`
		)
	end
end
assert(near(Opening.lists.rings[6][2], Opening.marks.lamp5), "phone rings past the lamp")
for i, time in { 23.59, 24.83, 26.07, 27.31, 28.55, 29.79 } do
	assert(near(Gate.lists.strokes[i], time), `broom stroke {i} is out of sync`)
end

-- The server's times and the films' have to agree.
local O = Balance.opening
assert(
	near(O.machine, Opening.marks.machine),
	"the machine starts at another time than in the film"
)
assert(near(O.machine + Balance.firstShakeSeconds, Opening.marks.shake), "the first shake is off")
assert(near(Balance.rideSeconds, RepairFirst.marks.arrive), "the first ride is not the film's")
assert(near(Balance.laterRepair.rideSeconds, RepairLater.marks.arrive), "the later ride is not")
local function length(film: Shot.Film): number
	return film.frames / film.fps
end
assert(
	near(Balance.rideSeconds + Balance.arrival.stepBack, length(RepairFirst)),
	"ends early or late"
)
local laterEnd = Balance.laterRepair.rideSeconds + Balance.laterArrival.stepBack
assert(near(laterEnd, length(RepairLater)), "the later repair ends early or late")
assert(Balance.gate.seconds >= Gate.frames / Gate.fps, "the gate opens before its film is over")
assert(Balance.gate.seconds < Gate.frames / Gate.fps + 1, "the player waits after the film")
print("shot: ok")
