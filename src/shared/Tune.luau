-- Decides what a floor's background music does next: when the tone comes in and dies away, which phrase
-- follows which, and when the ghost answers. The numbers are in Balance.music; Music.client plays it.
local Tune = {}

type Range = { number }
export type Clip = { at: number, seconds: number }
export type Rules = {
	wait: number,
	first: number,
	fadeIn: number,
	fadeOut: number,
	leave: number,
	rest: Range,
	hintEvery: Range,
	answer: { floor: number, every: Range, delay: number, level: number },
	rolling: { level: number, down: number, up: number },
	floors: { { phrases: { Clip }, hint: Clip? } },
}
-- `floor` is nil while nothing should play, such as during a scene. `left` is whether the player is off the
-- floor that still sounds.
export type Scene = { floor: number?, left: boolean?, ghost: boolean?, rolling: boolean? }
-- Phrases by number. The one after the last ordinary phrase is the hint of the waltz.
export type News = { phrase: number?, answer: number? }

function Tune.clip(rules: Rules, floor: number, phrase: number): Clip
	local list = rules.floors[floor]
	return list.phrases[phrase] or list.hint :: Clip
end

function Tune.new(rules: Rules, random: (number?, number?) -> number)
	local tune: { floor: number?, level: number, step: (any, number, Scene) -> News } = {
		-- The floor that sounds now, and how loud all of it is, from 0 to 1.
		floor = nil,
		level = 0,
		step = nil :: any,
	}
	local last: number? = nil
	local wanted: number? = nil
	local wantedSince = 0
	local fade, duck = 0, 1
	local nextAt = 0
	local bag: { number } = {}
	local opener: number? = nil
	local untilHint: number, untilAnswer: number = 0, 0
	local answer: { at: number, phrase: number }? = nil
	local before: number? = nil

	local function between(range: Range): number
		return range[1] + (range[2] - range[1]) * random()
	end
	local function whole(range: Range): number
		return random(range[1], range[2])
	end
	-- Whether the ghost answers this phrase.
	local function answers(): boolean
		untilAnswer -= 1
		if untilAnswer > 0 then
			return false
		end
		untilAnswer = whole(rules.answer.every)
		return true
	end
	-- Every phrase once in a new order, before any comes again.
	local function draw(count: number, avoid: number?): number
		if #bag == 0 then
			for index = 1, count do
				table.insert(bag, random(1, index), index)
			end
		end
		local place = #bag
		if bag[place] == avoid then
			if place == 1 then
				-- The only one left is the one to avoid, so shuffle in the others.
				for index = 1, count do
					if index ~= avoid then
						table.insert(bag, random(1, #bag + 1), index)
					end
				end
				place = #bag
			end
			if bag[place] == avoid then
				place -= 1
			end
		end
		return table.remove(bag, place) :: number
	end

	local function approach(value: number, goal: number, step: number): number
		return if value < goal then math.min(value + step, goal) else math.max(value - step, goal)
	end

	function tune:step(now: number, scene: Scene): News
		local dt = if last then now - last else 0
		last = now
		if scene.floor ~= wanted then
			wanted, wantedSince = scene.floor, now
		end
		if self.floor ~= nil and self.floor ~= wanted then
			answer = nil
			fade = approach(fade, 0, dt / (if scene.left then rules.leave else rules.fadeOut))
			if fade == 0 then
				self.floor = nil
			end
		elseif self.floor == nil and wanted and now - wantedSince >= rules.wait then
			self.floor = wanted
			table.clear(bag)
			nextAt = now + rules.first
			before = nil
			untilHint, untilAnswer = whole(rules.hintEvery), whole(rules.answer.every)
		elseif self.floor then
			fade = approach(fade, 1, dt / rules.fadeIn)
		end
		local rolls = rules.rolling
		local goal = if scene.rolling then rolls.level else 1
		local speed = (1 - rolls.level) / (if scene.rolling then rolls.down else rolls.up)
		duck = approach(duck, goal, dt * speed)
		self.level = fade * duck

		local news: News = {}
		local floor = self.floor
		if not floor or floor ~= wanted then
			return news
		end
		if answer and now >= answer.at then
			-- After a long pause of the device it would no longer be an answer.
			if now < answer.at + 1 then
				news.answer = answer.phrase
			end
			answer = nil
		end
		if now >= nextAt then
			local list = rules.floors[floor]
			local phrase
			if list.hint and untilHint == 0 then
				phrase = #list.phrases + 1
				untilHint = whole(rules.hintEvery)
			else
				phrase = draw(#list.phrases, before or opener)
				untilHint -= 1
			end
			if before == nil then
				opener = phrase
			end
			before = phrase
			nextAt = now + Tune.clip(rules, floor, phrase).seconds + between(rules.rest)
			news.phrase = phrase
			if scene.ghost and floor == rules.answer.floor and answers() then
				answer = { at = now + rules.answer.delay, phrase = phrase }
			end
		end
		return news
	end

	return tune
end

return Tune
