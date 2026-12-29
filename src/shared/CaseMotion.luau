-- Which part of a recording a case on floor three plays. Knows nothing about Studio.
local CaseMotion = {}

-- Only on the frame the locks give, even if the parts budget is full.
function CaseMotion.opens(before: number, age: number, opens: number): boolean
	return before < opens and age >= opens
end

-- Seconds of the recording for one blow. The recorded case takes five; the fifth bursts it.
CaseMotion.BLOW = 0.7

-- From when to when, for a case that is `hurt`: 0 whole, 1 about to burst.
function CaseMotion.blow(hurt: number): (number, number)
	local blow = math.clamp(math.floor(hurt * 5 + 0.5), 1, 4)
	return (blow - 1) * CaseMotion.BLOW, blow * CaseMotion.BLOW
end

-- Whether its lid stands open and its lock hangs loose.
function CaseMotion.gapes(hurt: number): boolean
	return hurt >= 0.55
end

-- Seconds the pieces of a burst case are there, when `crowd` cases burst in the same swing.
function CaseMotion.lies(crowd: number, trunk: boolean): number
	if trunk then
		return 3
	end
	return if crowd >= 4 then 1.15 elseif crowd >= 2 then 1.5 else 2
end

return CaseMotion
