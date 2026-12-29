-- The badge machine's movement. While the names slide, the flywheel spins up and the press rises,
-- slowly, as if it held its breath. It falls so that it lands exactly when they stop, stays down for
-- a moment, and springs back. The new badge comes out hot, with its name on it, and flies to the player.
local Storage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local BodyMoves = require(Storage:WaitForChild("Shared"):WaitForChild("BodyMoves"))
local BadgeBook = require(script.Parent:WaitForChild("BadgeBook"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local BadgePress = {}

-- In seconds and studs. `strength` runs from 0 for everyday badges to 1 for the rare half.
local FALL = 0.085
local LIFT, LIFT_RARE = 0.28, 0.3
local HOLD = BodyMoves.press.hold
local RISE = 0.42
local WAIT, FLY = BodyMoves.press.wait, BodyMoves.press.fly
-- How large the badge still is in the player's hand.
local HELD = 0.45
-- How far the eye turns, in radians: down, up and to the sides.
local LOOK_DOWN, LOOK_UP, LOOK_SIDE = math.rad(60), math.rad(30), math.rad(30)
local HOT = Color3.fromRGB(255, 150, 60)

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
-- Reaches 1 a little too far and settles back.
local function spring(k: number): number
	k = math.clamp(k, 0, 1) - 1
	return 1 + 2.6 * k ^ 3 + 1.6 * k ^ 2
end

type Rest = { part: BasePart, at: CFrame }
type Stroke = {
	started: number,
	stops: number,
	hit: number,
	-- Faster rolls leave less time for the way back and the badge.
	hold: number,
	pace: number,
	strength: number,
	color: Color3,
	name: string,
	caught: boolean,
}

function BadgePress.new(room: Instance)
	local machine = room:WaitForChild("BadgeMachine")
	local depth = machine:GetAttribute("Stroke") :: number
	local eyeAt = CFrame.new(machine:GetAttribute("EyeAt") :: Vector3)
	local wheelAt = CFrame.new(machine:GetAttribute("WheelAt") :: Vector3)

	local function rests(names: { string }): { Rest }
		local found: { Rest } = {}
		for _, name in names do
			local part = machine:WaitForChild(name) :: BasePart
			table.insert(found, { part = part, at = part.CFrame })
		end
		return found
	end
	local ram = rests({ "Ram", "RamBlock" })
	local wheel = rests({ "Wheel", "WheelNut" })
	local eye = rests({ "Eye", "EyeRim", "EyeIris", "EyeGlow", "EyePupil", "EyeShine" })
	local frame = rests({ "Foot", "Body", "Table", "Brass", "FrontPlate", "Letters", "Chips" })
	local blank = rests({ "BadgeBlank", "BadgeBlankFace" })
	local pupil = machine:WaitForChild("EyePupil") :: BasePart
	local pupilSize = pupil.Size
	local trayAt = blank[1].at.Position

	-- The badge that flies away is a copy, so the tray can hold the next blank.
	local flying: { Rest } = {}
	for _, item in blank do
		local copy = item.part:Clone()
		copy.Name = "Stamped"
		copy.Transparency = 1
		copy.CastShadow = false
		copy.Parent = machine
		table.insert(flying, { part = copy, at = item.at })
	end
	local flyingSizes: { Vector3 } = {}
	for index, item in flying do
		flyingSizes[index] = item.part.Size
	end
	local face = flying[2].part
	local paper = face.Color
	local writing = Instance.new("SurfaceGui")
	writing.Face = Enum.NormalId.Top
	writing.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	-- The top's writing lies along the badge's short side, so it is turned.
	writing.CanvasSize = Vector2.new(192, 456)
	writing.LightInfluence = 0.2
	writing.Enabled = false
	writing.Parent = face
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromOffset(410, 115)
	label.Rotation = -90
	label.Font = Kit.BOLD
	label.TextColor3 = Kit.INK
	label.Parent = writing

	-- Sparks and dust burst out from under the press.
	local source = Instance.new("Part")
	source.Name = "PressBurst"
	source.Anchored = true
	source.CanCollide, source.CanTouch, source.CanQuery = false, false, false
	source.Transparency = 1
	source.Size = Vector3.new(3, 0.1, 2)
	source.Position = trayAt + Vector3.new(0, 0.1, 0.3)
	source.Parent = machine
	local function burst(texture: string, side: Enum.NormalId): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = texture
		emitter.EmissionDirection = side
		emitter.Parent = source
		return emitter
	end
	local sparks: { ParticleEmitter }, dust: { ParticleEmitter } = {}, {}
	for _, side in { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Back } do
		local spark = burst("rbxasset://textures/particles/sparkles_main.dds", side)
		spark.Size = NumberSequence.new(0.22, 0)
		spark.LightEmission, spark.LightInfluence = 1, 0
		spark.Lifetime = NumberRange.new(0.25, 0.7)
		spark.Speed = NumberRange.new(8, 20)
		spark.Drag = 2
		spark.Acceleration = Vector3.new(0, -34, 0)
		spark.SpreadAngle = Vector2.new(32, 32)
		table.insert(sparks, spark)
		local puff = burst("rbxasset://textures/particles/smoke_main.dds", side)
		puff.Color = ColorSequence.new(Color3.fromRGB(176, 160, 136))
		puff.Size = NumberSequence.new(0.5, 2)
		puff.Transparency = NumberSequence.new(0.65, 1)
		puff.Lifetime = NumberRange.new(0.4, 0.9)
		puff.Speed = NumberRange.new(5, 9)
		puff.Drag = 5
		puff.SpreadAngle = Vector2.new(18, 18)
		table.insert(dust, puff)
	end

	local lamp = room:WaitForChild("Lights"):WaitForChild("PressLight") :: Instance
	local light = lamp:FindFirstChildWhichIsA("Light", true) :: Light
	local calm = { color = light.Color, brightness = light.Brightness }

	local press = {}
	-- The roll whose names slide, and the last blow. At the fastest Auto the next roll starts before
	-- the last badge is out.
	local winding: Stroke? = nil
	local struck: Stroke? = nil
	local spin, turned = 0, 0
	local gaze = Vector2.zero -- up and to the side, in radians

	-- The names start sliding and stop at `stops`; the next roll can come after `seconds`.
	function press.roll(key: string, name: string, strength: number, stops: number, seconds: number)
		local hold, pace = BodyMoves.stroke(seconds, strength)
		winding = {
			started = os.clock(),
			stops = stops,
			hit = 0,
			hold = hold,
			pace = pace,
			strength = strength,
			color = BadgeBook.color(key),
			name = name,
			caught = false,
		}
	end

	-- The names have stopped.
	function press.hit(now: number)
		local at = winding
		if not at then
			return
		end
		at.hit = math.min(now, at.stops)
		winding, struck = nil, at
		label.Text = at.name
		local size = 84
		while
			size > 30
			and TextService:GetTextSize(at.name, size, Kit.BOLD, Vector2.new(9999, 9999)).X
				> 410
		do
			size -= 4
		end
		label.TextSize = size
		for _, puff in dust do
			puff:Emit(math.round(2 + 6 * at.strength))
		end
		for _, spark in sparks do
			spark.Color = ColorSequence.new(HOT:Lerp(at.color, 0.3 + 0.6 * at.strength))
			spark:Emit(math.round(3 + 22 * at.strength))
		end
	end

	local function place(items: { Rest }, offset: Vector3)
		for _, item in items do
			item.part.CFrame = item.at + offset
		end
	end
	local function hide(items: { Rest }, hidden: boolean)
		for _, item in items do
			item.part.Transparency = if hidden then 1 else 0
		end
	end

	-- The press, from its resting place: below zero is down.
	local function ramAt(now: number): number
		local where = 0
		if struck then
			local after = now - struck.hit - struck.hold
			where = -depth * (1 - spring(after / (RISE * struck.pace)))
		end
		if winding then
			local at = winding
			local total = at.stops - at.started
			local k = (now - at.started - total * 0.5) / (total * 0.5 - FALL)
			where += (LIFT + LIFT_RARE * at.strength) * smooth(k)
			-- It strains at the top, more for a rare badge.
			where += 0.03 * at.strength * math.noise(now * 30, 3) * math.clamp(k, 0, 1)
			local fall = math.clamp((now - at.stops + FALL) / FALL, 0, 1) ^ 2.2
			where += (-depth - where) * fall
		end
		return where
	end

	-- Out from under the press, up, and into the player's hand, which holds it for a while.
	local function fly(at: Stroke, since: number, heart: Vector3?, held: CFrame?)
		local start = at.hold + WAIT * at.pace
		local k = (since - start) / (FLY * at.pace)
		local inHand = k >= 1 and held ~= nil
		local gone = not inHand and (k >= 1 or heart == nil)
		hide(flying, gone)
		writing.Enabled = not gone
		-- The next blank drops in once the tray is free.
		local drop = (since - start - FLY * at.pace * 0.45) / 0.14
		hide(blank, drop < 0)
		place(blank, Vector3.new(0, 0.3 * (1 - smooth(drop)), 0))
		-- It shrinks and turns into the hand on the last part of the way.
		local catching = if held then smooth((k - 0.55) / 0.45) else 0
		local size = 1 + (HELD - 1) * catching
		for index, item in flying do
			item.part.Size = flyingSizes[index] * size
		end
		if inHand and held then
			for _, item in flying do
				local offset = CFrame.new(trayAt):ToObjectSpace(item.at)
				item.part.CFrame = held * (offset.Rotation + offset.Position * size)
			end
		elseif not gone and heart then
			local from = trayAt
			local up = from + Vector3.new(0, 1.3, 6)
			local t = math.clamp(k, 0, 1)
			t = t * t * (2 - t)
			local spot = from:Lerp(up, t):Lerp(up:Lerp(heart, t), t)
			-- It turns to show its name to the camera on the way.
			local eyes = workspace.CurrentCamera.CFrame
			local flat = CFrame.new(spot)
			local shown = CFrame.fromMatrix(spot, eyes.RightVector, -eyes.LookVector)
			local turn = flat:Lerp(shown, smooth(t * 2.2))
			if held then
				turn = turn:Lerp(held.Rotation + spot, catching)
			end
			for _, item in flying do
				local offset = CFrame.new(trayAt):ToObjectSpace(item.at)
				item.part.CFrame = turn * (offset.Rotation + offset.Position * size)
			end
			local heat = math.exp(-math.max(since - HOLD, 0) * 5)
			face.Color = paper:Lerp(at.color, 0.25 + 0.5 * at.strength):Lerp(HOT, heat)
			face.Material = if heat > 0.35 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if k >= 1 and not at.caught then
			at.caught = true
			Sounds.play("badge", 0.9 + 0.1 * math.random())
		end
	end

	-- Moves everything. `watch` is what the eye stares at, `heart` where a badge flies to, and `held`
	-- where a caught one is while the hand has it. Returns how far the blow throws the view, in studs.
	function press.update(
		now: number,
		dt: number,
		watch: Vector3?,
		heart: Vector3?,
		held: CFrame?
	): number
		local at = struck
		local kick, blow = 0, 0
		if at or winding then
			place(ram, Vector3.new(0, ramAt(now), 0))
		end
		if at then
			local since = now - at.hit
			fly(at, since, heart, held)
			blow = math.exp(-since * 4) * (0.12 + 0.88 * at.strength)
			local swing = math.exp(-since * 10) * math.cos(since * 42)
			kick = -(0.07 + 0.45 * at.strength) * swing
			-- The whole machine gives way under the blow.
			place(frame, Vector3.new(0, -(0.03 + 0.06 * at.strength) * swing, 0))
			light.Color = calm.color:Lerp(at.color, math.min(blow * at.strength * 1.3, 1))
			light.Brightness = calm.brightness * (1 + 1.3 * blow)
			if since > 1.6 and not held then
				fly(at, since, nil, nil)
				struck = nil
				place(frame, Vector3.zero)
				light.Color, light.Brightness = calm.color, calm.brightness
			end
		end

		-- The wheel gathers speed for the blow, spends most of it, and runs down.
		local goal = if winding then 13 else 0
		if at and now - at.hit < 0.1 then
			spin = math.min(spin, 3)
		end
		spin += (goal - spin) * (1 - math.exp(-dt * (if winding then 2.6 else 0.9)))
		Sounds.flywheel(math.clamp(spin / 13, 0, 1))
		if spin > 0.02 then
			turned += spin * dt
			for _, item in wheel do
				item.part.CFrame = wheelAt
					* CFrame.Angles(turned, 0, 0)
					* wheelAt:ToObjectSpace(item.at)
			end
		end

		-- The eye stares, or drifts over the room while nobody rolls.
		local wish: Vector2
		if watch then
			local to = watch - eyeAt.Position
			wish = Vector2.new(math.atan2(to.Y, math.max(to.Z, 0.1)), math.atan2(to.X, to.Z))
		else
			wish = Vector2.new(-0.35 + 0.5 * math.noise(now * 0.16, 7), math.noise(now * 0.16, 1))
		end
		wish = Vector2.new(
			math.clamp(wish.X, -LOOK_DOWN, LOOK_UP),
			math.clamp(wish.Y, -LOOK_SIDE, LOOK_SIDE)
		)
		gaze = gaze:Lerp(wish, 1 - math.exp(-dt * (if watch then 14 else 1.5)))
		local turn = eyeAt * CFrame.fromOrientation(-gaze.X, gaze.Y, 0)
		for _, item in eye do
			item.part.CFrame = turn * eyeAt:ToObjectSpace(item.at)
		end
		-- Its pupil narrows while it stares, and opens wide at a rare badge.
		local open = if winding then 0.8 else 1 + (if at then 1.1 * blow * at.strength else 0)
		local wide = pupil.Size.X / pupilSize.X
		wide += (open - wide) * (1 - math.exp(-dt * 12))
		pupil.Size = Vector3.new(pupilSize.X * wide, pupilSize.Y * wide, pupilSize.Z)
		return kick
	end

	return press
end

return BadgePress
