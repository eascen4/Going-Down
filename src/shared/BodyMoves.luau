-- When the recorded body movements play, and which of their frames shows at any moment. The game
-- decides the times; the body follows them. Knows nothing about Studio.
local BodyMoves = {}

local FPS = 30

-- The wrench --------------------------------------------------------------------------------------
-- The recording for a player's `count`-th swing.
function BodyMoves.swing(count: number, heavy: boolean): "Trunk" | "Right" | "Overhead"
	return if heavy then "Trunk" elseif count % 2 == 1 then "Right" else "Overhead"
end

-- What a swing aims at: the trunk if it is hit, or else the nearest case.
function BodyMoves.aim<T>(hits: { T }, x: number, z: number): T?
	local best: T?, least = nil, math.huge
	for _, target in hits do
		local hit: any = target -- has a kind and a place
		local away = (hit.x - x) ^ 2 + (hit.z - z) ^ 2
		away -= if hit.kind == "trunk" then 1e6 else 0
		if away < least then
			best, least = target, away
		end
	end
	return best
end

-- The crank ---------------------------------------------------------------------------------------
-- The frame in which the handle stands at this angle. `degrees` is its angle in every frame.
function BodyMoves.crankFrame(degrees: { number }, turns: number, radians: number): number
	local round = turns * 360
	local angle = math.deg(radians) % round
	local low, high = 1, #degrees
	while high - low > 1 do
		local middle = (low + high) // 2
		if degrees[middle] <= angle then
			low = middle
		else
			high = middle
		end
	end
	if angle >= degrees[high] then
		low = high
	end
	local from = degrees[low]
	local to = degrees[low + 1] or round
	return low - 1 + (angle - from) / (to - from)
end

-- From 0 for the slowest crank to 1 for the fastest, by the seconds between bulbs.
function BodyMoves.crankPace(wait: number): number
	return math.clamp((4 - wait) / 2.4, 0, 1)
end

-- Paying ------------------------------------------------------------------------------------------
-- How far off the end of a hold can be reported, in seconds.
local SLACK = 0.12
-- Nil while there is nothing to show. All in seconds since the hold began: now, when the body stood
-- at the spot, and when the button was let go. Whoever arrives late moves faster, so the payment
-- still falls on the frame `held`.
function BodyMoves.payFrame(
	now: number,
	arrived: number?,
	released: number?,
	hold: number,
	held: number
): number?
	if released and released < hold - SLACK and now >= released then
		return nil
	elseif not arrived or now < arrived or arrived > hold * 0.7 then
		return nil
	elseif now <= hold then
		return held * (now - arrived) / (hold - arrived)
	end
	return held + (now - hold) * FPS
end

-- The badge press ---------------------------------------------------------------------------------
export type Roll = {
	started: number,
	-- When the names stop and the press comes down.
	stops: number,
	-- Seconds from the blow until the badge is caught, now and in the recording.
	lands: number,
	recorded: number,
	rare: boolean,
}
local SLIDE = 0.8 -- the share of a roll in which the names slide
local BLOW, BRACE = 60, 52 -- the frame of the blow, and a little before he ducks for it

-- Seconds a badge needs from the blow to the player: how long the press stays down, a moment, and
-- the flight. Faster rolls leave less time for the last two.
BodyMoves.press = { hold = 0.07, holdRare = 0.16, wait = 0.1, fly = 0.55 }
function BodyMoves.pace(seconds: number): number
	return math.clamp(seconds / 2, 0.45, 1)
end
local function lands(strength: number, pace: number): number
	local press = BodyMoves.press
	return press.hold + press.holdRare * strength + (press.wait + press.fly) * pace
end

-- Leave the last quarter of a short Auto cycle for the catch and the next wind-up.
function BodyMoves.stroke(seconds: number, strength: number): (number, number)
	local pace = BodyMoves.pace(seconds)
	local scale = math.min(1, seconds * 0.75 / lands(strength, pace))
	return (BodyMoves.press.hold + BodyMoves.press.holdRare * strength) * scale, pace * scale
end

-- `strength` runs from 0 for everyday badges to 1.
function BodyMoves.roll(now: number, seconds: number, strength: number): Roll
	local rare = strength > 0
	local hold, pace = BodyMoves.stroke(seconds, strength)
	return {
		started = now,
		stops = now + seconds * SLIDE,
		lands = hold + (BodyMoves.press.wait + BodyMoves.press.fly) * pace,
		recorded = lands(if rare then 1 else 0, 1),
		rare = rare,
	}
end

function BodyMoves.badgeFrame(roll: Roll, now: number): number
	if now < roll.stops then
		return BLOW * math.max(now - roll.started, 0) / (roll.stops - roll.started)
	end
	local since = now - roll.stops
	if since < roll.lands then
		return BLOW + since * roll.recorded / roll.lands * FPS
	end
	return BLOW + (roll.recorded + since - roll.lands) * FPS
end

-- Whether the body still answers to the last roll or already to this one. A rare badge plays to its
-- end, unless the next blow is close.
function BodyMoves.playing(last: Roll?, roll: Roll, now: number, rareFrames: number): Roll
	if
		last
		and last.rare
		and BodyMoves.badgeFrame(last, now) < rareFrames - 1
		and BodyMoves.badgeFrame(roll, now) < BRACE
	then
		return last
	end
	return roll
end

-- A common pose can make way for Auto's next wind-up while its badge is still flying.
function BodyMoves.catching(last: Roll?, now: number, frame: number, letsGo: number): boolean
	if last and now >= last.stops and now < last.stops + last.lands + 0.05 then
		return true
	end
	return frame >= BLOW and frame < letsGo
end

-- An arm that has to reach something ----------------------------------------------------------------
-- Where the elbow goes: along the line from the shoulder to the wrist, and how far off it. Out of
-- reach, the arm is straight.
function BodyMoves.elbow(upper: number, lower: number, away: number): (number, number)
	local most, least = (upper + lower) * 0.9995, math.abs(upper - lower) * 1.0005
	local d = math.max(math.clamp(away, math.min(least, most), most), 0.001)
	local along = (upper ^ 2 - lower ^ 2 + d ^ 2) / (2 * d)
	return along, math.sqrt(math.max(upper ^ 2 - along ^ 2, 0))
end

return BodyMoves
