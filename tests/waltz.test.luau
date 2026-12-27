-- The Night Guard's waltz: a change of track waits for the clock and carries on with the same bar.
local Waltz = require("../src/shared/Waltz")
local rules = require("../src/shared/Balance").nightGuard.music

local tracks = rules.seconds :: { [string]: number }
local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

test("every change lands on a bar in both tracks, at the same place in the tune", function()
	for from, long in tracks do
		for to, other in tracks do
			for step = 0, 200 do
				local place = step / 200 * long * 2.5
				local wait, start = Waltz.change(rules, from, to, place)
				local oldBar = (place + wait) / (long / Waltz.BARS)
				local newBar = (start + rules.blend) / (other / Waltz.BARS)
				assert(near(oldBar, math.round(oldBar)), `{from} is left at bar {oldBar}`)
				assert(near(newBar, math.round(newBar)), `{to} is entered at bar {newBar}`)
				assert(
					math.round(oldBar) % Waltz.BARS == math.round(newBar) % Waltz.BARS,
					`the tune jumps from bar {oldBar} to {newBar}`
				)
				assert(start >= 0 and start < other, `{to} can't start at {start}`)
			end
		end
	end
end)

test("a change comes within a bar, with enough time to blend", function()
	for from, long in tracks do
		for step = 0, 200 do
			local wait = Waltz.change(rules, from, "lap-1", step / 200 * long)
			assert(wait >= rules.lead - 1e-6, `only {wait} seconds to get ready`)
			assert(wait <= rules.lead + long / Waltz.BARS + 1e-6, `{wait} seconds is too late`)
		end
	end
end)

test("the last bell waits for the next tick of the clock", function()
	for step = 0, 200 do
		local place = step / 200 * tracks["lap-3"]
		local wait = Waltz.tick(rules, "lap-3", place)
		local beat = (place + wait) / (tracks["lap-3"] / 24)
		assert(near(beat, math.round(beat)), `beat {beat}`)
		assert(wait >= 0.05 - 1e-6 and wait < 0.52, `{wait} seconds`)
	end
end)

assert(failures == 0, `{failures} failed`)
