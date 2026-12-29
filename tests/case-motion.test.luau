-- How a case jumps, gapes and breaks. Only looks: the server decides what a hit does and pays.
local CaseMotion = require("../src/shared/CaseMotion")
assert(CaseMotion.opens(0.1, 0.3, 0.2), "missed the burst")
assert(not CaseMotion.opens(0.3, 0.4, 0.2), "cloning a rejected burst again")
local Moves = require("../src/shared/Moves")
local CaseHits = require("../src/client/moves/CaseHits")
local CaseBursts = require("../src/client/moves/CaseBursts")
local ChuteFlaps = require("../src/client/moves/ChuteFlaps")
local LampSwing = require("../src/client/moves/LampSwing")
local Flutter = require("../src/client/moves/Flutter")

-- Every blow plays its own part of the recording, and a weaker case moves through it faster.
local last = 0
for hits = 1, 4 do
	local from, to = CaseMotion.blow(hits / 5)
	assert(from >= last and to > from, "blows out of order")
	last = to
end
assert(CaseMotion.blow(1 / 3) >= CaseMotion.blow(1 / 9), "a harder hit looks weaker")
for _, hurt in { 0.01, 0.99 } do
	local from, to = CaseMotion.blow(hurt)
	assert(from >= 0 and to <= 4 * CaseMotion.BLOW, "outside the recording")
end

-- Whole at first, broken from the third of five blows, never whole again.
assert(not CaseMotion.gapes(0.4) and CaseMotion.gapes(0.6), "breaks at the wrong blow")

for kind, text in CaseHits.tracks do
	local rows = Moves.read(text, 10)
	local seconds = #rows / CaseHits.fps
	assert(seconds >= 4 * CaseMotion.BLOW, `{kind}: too short for its blows`)
	for blow = 1, 4 do
		local at = Moves.at(rows, blow * CaseMotion.BLOW * CaseHits.fps)
		assert(math.abs(at[2]) < 0.1, `{kind} still in the air after blow {blow}`)
	end
end
for kind, burst in CaseBursts do
	assert(burst.opens < 0.2, `{kind} waits before it breaks`)
	for piece, text in burst.pieces do
		local rows = Moves.read(text, 10)
		assert(rows[#rows][2] < 1.5, `{kind} {piece} does not come down`)
		assert(burst.middle[piece], `{kind} {piece} has no middle`)
	end
	assert(burst.pieces.Base and burst.pieces.Lid and burst.pieces.Handle, `{kind} misses a piece`)
end

-- Flaps and lamp start and end at rest.
local function atRest(row: { number }): boolean
	return math.abs(row[4]) + math.abs(row[5]) + math.abs(row[6]) < 0.02
end
for name, text in ChuteFlaps.tracks do
	local rows = Moves.read(text, 7)
	assert(atRest(rows[1]) and atRest(rows[#rows]), `{name} jumps`)
end
for name, text in LampSwing.tracks do
	local rows = Moves.read(text, 7)
	assert(atRest(rows[1]) and atRest(rows[#rows]), `{name} jumps`)
end
for name, thing in Flutter.things do
	for part, text in thing.parts do
		local rows = Moves.read(text, 7)
		assert(#rows / Flutter.fps >= thing.lands, `{name} {part} never lands`)
	end
end

-- A crowd of bursts clears away sooner, so phones keep up.
assert(CaseMotion.lies(1, false) > CaseMotion.lies(6, false), "a crowd lies as long as one")
assert(CaseMotion.lies(1, true) > CaseMotion.lies(1, false), "the trunk is gone too soon")
print("case motion: ok")
