-- A held prompt. A completed one can report release just before the trigger, so this measures the
-- actual hold, never the time spent waiting after an early release.
local Hold = {}

function Hold.new()
	local hold = {}
	local began: number? = nil
	local released: number? = nil
	function hold:begin(now: number)
		began, released = now, nil
	end
	function hold:stop(now: number)
		released = released or now
	end
	function hold:complete(
		now: number,
		timing: { read hold: number, read holdTolerance: number }
	): boolean
		local start, stop = began, released or now
		began, released = nil, nil
		return start ~= nil
			and now - stop <= timing.holdTolerance
			and stop - start >= timing.hold - timing.holdTolerance
	end
	return hold
end

return Hold
