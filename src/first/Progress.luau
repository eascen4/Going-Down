-- Decides how full the loading bar is and when the screen may lift.
-- Roblox has no signal for finished lighting: lamps fade in over about a second each time they
-- come into view. So the first view is held behind the screen until it has been drawn for a while.

-- These sit here, not in Balance, because this runs before the rest of the game has arrived.
local timings = table.freeze({
	-- The bar creeps toward this share while the hotel arrives; Roblox doesn't say how much is left.
	arriveShare = 0.6,
	arriveSeconds = 6,
	-- How long the first view is drawn behind the screen, so its lamps are fully lit.
	settleSeconds = 3,
	-- The longest wait after the hotel has arrived, whatever is still missing.
	limitSeconds = 15,
	-- The most one frame counts toward settling, so slow devices get longer.
	longestFrame = 1 / 15,
	-- How much of the bar fills per second at most, so it never jumps.
	fillSpeed = 0.6,
	-- After the bell: a short rest on L, then to black, then the first view fades in.
	restSeconds = 0.6,
	blackSeconds = 0.35,
	revealSeconds = 0.9,
	-- One slow blink of the logo, bright to dim and back.
	blinkSeconds = 3.2,
})

-- Where the needle stops, from the top floor down to the lobby.
local LOBBY = 4

local Progress = {}
Progress.__index = Progress
Progress.timings = timings
Progress.lobby = LOBBY

export type State = {
	arrived: boolean, -- everything has replicated and nothing covers the game, such as an ad
	inView: boolean, -- the camera is where the game will start
}

function Progress.new()
	return setmetatable({
		share = 0,
		done = false,
		arriving = 0,
		waited = 0,
		settled = 0,
	}, Progress)
end

export type Progress = typeof(Progress.new())

function Progress.step(self: Progress, dt: number, state: State)
	local target
	local ready = false
	if state.arrived then
		self.waited += dt
		if state.inView then
			self.settled += math.min(dt, timings.longestFrame)
		end
		ready = self.settled >= timings.settleSeconds or self.waited >= timings.limitSeconds
		local settled = if ready then 1 else self.settled / timings.settleSeconds
		target = timings.arriveShare + (1 - timings.arriveShare) * settled
	else
		self.arriving += dt
		target = timings.arriveShare * (1 - math.exp(-self.arriving / timings.arriveSeconds))
	end
	self.share = math.clamp(target, self.share, self.share + timings.fillSpeed * dt)
	self.done = ready and self.share >= 1
end

-- The needle's place on the dial: 0 is the top floor. It glides between floors and rests on each.
function Progress.needle(share: number): number
	local place = math.clamp(share, 0, 1) * LOBBY
	local floor = math.floor(place)
	local glide = math.min((place - floor) / 0.6, 1)
	return floor + glide * glide * (3 - 2 * glide)
end

return Progress
