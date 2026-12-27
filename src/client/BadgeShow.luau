-- What a roll's result does on the screen: the name slams in above the menu, and a ring, scraps of
-- brass and turning rays burst out behind it. All of it is small for everyday badges, so Auto stays
-- pleasant to watch, and grows with rarity.
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local box, write = Kit.box, Kit.write

local BadgeShow = {}

type Result = {
	key: string,
	name: string,
	odds: string,
	new: boolean,
	strength: number,
}
type Scrap = { frame: Frame, at: Vector2, speed: Vector2, spin: number, born: number, life: number }

-- `plate` is the size of a name on the row, and `middle` how far above the screen's bottom it is.
function BadgeShow.new(gui: ScreenGui, plate: Vector2)
	local flash = box(gui, Kit.CREAM, UDim2.fromOffset(-200, -200), UDim2.new(1, 400, 1, 400))
	flash.Name = "Flash"
	flash.ZIndex = 0
	flash.BackgroundTransparency = 1

	local result = box(gui, Kit.INK, UDim2.new(), UDim2.fromOffset(620, 100))
	result.Name = "Result"
	result.BackgroundTransparency = 1
	result.AnchorPoint = Vector2.new(0.5, 0.5)
	result.Visible = false
	local size = Instance.new("UIScale")
	size.Parent = result
	local rays: { Frame } = {}
	for index = 1, 7 do
		local ray = box(
			result,
			Kit.CREAM,
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromOffset(560, 14 + index % 3 * 9)
		)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = ray
		rays[index] = ray
	end
	local isNew = write(result, "New badge!", 18, Kit.AMBER)
	isNew.Size = UDim2.new(1, 0, 0, 22)
	local name = write(result, "", 46, Kit.CREAM)
	name.Position = UDim2.fromOffset(0, 22)
	name.Size = UDim2.new(1, 0, 0, 50)
	local odds = write(result, "", 20, Kit.CREAM)
	odds.Position = UDim2.fromOffset(0, 73)
	odds.Size = UDim2.new(1, 0, 0, 24)

	local ring = box(gui, Kit.INK, UDim2.new(), UDim2.new())
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	Kit.round(ring, UDim.new(0, 10))
	local rim = Kit.outline(ring, Kit.CREAM, 4)

	local show = {}
	local fit, bottom = 1, 0
	local shown: { result: Result, at: number }? = nil
	local leftAt = math.huge
	local scraps: { Scrap } = {}

	-- How large everything is, where the row's middle is above the screen's bottom, and where the
	-- result goes.
	function show.resize(scale: number, row: number, above: number)
		fit, bottom = scale, row
		result.Position = UDim2.new(0.5, 0, 1, -above)
	end

	function show.land(new: Result, now: number)
		shown = { result = new, at = now }
		leftAt = math.huge
		local color = BadgeBook.color(new.key)
		isNew.Visible = new.new
		name.Text = new.name
		BadgeBook.paint(name, new.key)
		odds.Text = new.odds
		flash.BackgroundColor3 = color
		rim.Color = color
		for _, ray in rays do
			ray.BackgroundColor3 = color
		end
		for index = 1, math.round(7 + 34 * new.strength + (if new.new then 8 else 0)) do
			local brass = index % 3 == 0
			local frame = box(
				gui,
				if brass then Kit.AMBER else color,
				UDim2.new(),
				UDim2.fromOffset(math.random(4, 9) * fit, math.random(4, 9) * fit)
			)
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			local side = math.random() * 2 - 1
			table.insert(scraps, {
				frame = frame,
				at = Vector2.new(side * plate.X * 0.5, 0) * fit,
				speed = Vector2.new(
					side * (180 + 320 * new.strength),
					-(170 + math.random() * (240 + 260 * new.strength))
				) * fit,
				spin = (math.random() - 0.5) * 900,
				born = now,
				life = 0.45 + math.random() * (0.35 + 0.5 * new.strength),
			})
		end
	end

	-- The name makes way for the next roll.
	function show.leave(now: number)
		leftAt = math.min(leftAt, now)
	end

	function show.update(now: number, dt: number, visible: boolean)
		local last = shown
		local stays = 1 - math.clamp((now - leftAt) / 0.14, 0, 1)
		result.Visible = visible and last ~= nil and stays > 0
		if last then
			local since, strength = now - last.at, last.result.strength
			-- It comes down from large, and shivers once it has hit.
			local k = math.clamp(since / 0.12, 0, 1)
			local shiver = 0.07 * math.exp(-since * 9) * math.sin(since * 46)
			size.Scale = fit * stays * (1 + (0.7 + 0.8 * strength) * (1 - k) ^ 2 + shiver)
			local special = math.max(strength, if last.result.new then 0.35 else 0)
			local fade = special * math.clamp(1.8 - since, 0, 1)
			for index, ray in rays do
				ray.Visible = fade > 0
				ray.Rotation = index * 180 / #rays + since * 24
				ray.BackgroundTransparency = 1 - 0.42 * fade
			end
			flash.BackgroundTransparency = 1
				- (0.03 + 0.3 * strength) * math.exp(-since * 9) * (if visible then 1 else 0)
			local grown = math.clamp(since / 0.32, 0, 1)
			ring.Visible = visible and grown < 1
			local out = 1 - (1 - grown) ^ 3
			ring.Position = UDim2.new(0.5, 0, 1, -bottom)
			ring.Size = UDim2.fromOffset(
				(plate.X + (60 + 220 * strength) * out) * fit,
				(plate.Y + (50 + 130 * strength) * out) * fit
			)
			rim.Transparency = 0.15 + 0.85 * grown
			rim.Thickness = (2 + 5 * (1 - grown)) * fit
		end
		for index = #scraps, 1, -1 do
			local scrap = scraps[index]
			local age = (now - scrap.born) / scrap.life
			if age >= 1 then
				scrap.frame:Destroy()
				table.remove(scraps, index)
			else
				scrap.speed += Vector2.new(0, 1100 * fit * dt)
				scrap.at += scrap.speed * dt
				scrap.frame.Visible = visible
				scrap.frame.Position = UDim2.new(0.5, scrap.at.X, 1, scrap.at.Y - bottom)
				scrap.frame.Rotation += scrap.spin * dt
				scrap.frame.BackgroundTransparency = age ^ 2
			end
		end
	end

	return show
end

return BadgeShow
