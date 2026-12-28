-- Decides when a floor's background music comes in, where in its piece, and how loud it is. The numbers
-- are in Balance.music; Music.client plays it.
local Tune = {}

export type Piece = { seconds: number, starts: { number } }
export type Rules = {
	wait: number,
	fadeIn: number,
	fadeOut: number,
	leave: number,
	ghostFloor: number,
	rolling: { level: number, down: number, up: number },
	floors: { Piece },
}
-- `floor` is nil while nothing should play, such as during a scene. `left` is whether the player is off the
-- floor that still sounds.
export type Scene = { floor: number?, left: boolean?, ghost: boolean?, rolling: boolean? }

local function approach(value: number, goal: number, step: number): number
	return if value < goal then math.min(value + step, goal) else math.max(value - step, goal)
end

function Tune.new(rules: Rules, random: (number, number) -> number)
	local tune: {
		floor: number?,
		level: number,
		answer: number,
		step: (any, number, Scene) -> number?,
	} =
		{
			-- The floor that sounds now, and how loud all of it is, from 0 to 1.
			floor = nil,
			level = 0,
			-- How much of the ghost's second piano is heard with it, from 0 to 1.
			answer = 0,
			step = nil :: any,
		}
	local last: number? = nil
	local wanted: number? = nil
	local wantedSince = 0
	local fade, duck = 0, 1
	-- Which of a piece's starts the last visit had, so the next one begins differently.
	local opener: number? = nil

	-- Gives where in the piece to start, in seconds, at the moment it has to.
	function tune:step(now: number, scene: Scene): number?
		local dt = if last then now - last else 0
		last = now
		if scene.floor ~= wanted then
			wanted, wantedSince = scene.floor, now
		end
		local start: number? = nil
		if self.floor ~= nil and self.floor ~= wanted then
			fade = approach(fade, 0, dt / (if scene.left then rules.leave else rules.fadeOut))
			if fade == 0 then
				self.floor = nil
			end
		elseif self.floor == nil and wanted and now - wantedSince >= rules.wait then
			self.floor = wanted
			local starts = rules.floors[wanted].starts
			local pick = random(1, #starts)
			if pick == opener then
				pick = pick % #starts + 1
			end
			opener = pick
			start = starts[pick]
		elseif self.floor then
			fade = approach(fade, 1, dt / rules.fadeIn)
		end
		local rolls = rules.rolling
		local goal = if scene.rolling then rolls.level else 1
		local speed = (1 - rolls.level) / (if scene.rolling then rolls.down else rolls.up)
		duck = approach(duck, goal, dt * speed)
		self.level = fade * duck
		local answers = scene.ghost and self.floor == rules.ghostFloor
		self.answer = approach(self.answer, if answers then 1 else 0, dt / rules.fadeIn)
		return start
	end

	return tune
end

return Tune
