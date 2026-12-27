-- The giant clock's glow as the Night Guard walks into it: a round, soft light on the screen that spreads
-- from the middle of the dial over everything in front of it, and a wider bloom on whatever is bright.
local GuardGlow = {}

local WARM = Color3.fromRGB(255, 238, 206)
-- Toward the edge it turns amber, or it would look grey over the dark.
local SHADES = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 205, 140))
local STEPS = 16

-- A bell curve from the middle outward, exactly nothing at the edge so the edge never shows.
function GuardGlow.fade(steep: number): NumberSequence
	local points = {}
	local edge = math.exp(-steep)
	for step = 0, STEPS do
		local away = step / STEPS
		local shine = (math.exp(-steep * away * away) - edge) / (1 - edge)
		table.insert(points, NumberSequenceKeypoint.new(away, 1 - shine))
	end
	return NumberSequence.new(points)
end

-- `middle` and `radius` are the dial's. Gives back a function that sets the glow, from 0 to 1, for where
-- the camera is now.
function GuardGlow.new(parent: Instance, middle: Vector3, radius: number): (number) -> ()
	local shape = Instance.new("UIGradient")
	shape.Type, shape.Transparency = Enum.GradientType.Radial, GuardGlow.fade(4.5)
	shape.Color = SHADES
	local light = Instance.new("Frame")
	light.Name = "ClockGlow"
	light.AnchorPoint = Vector2.new(0.5, 0.5)
	light.BackgroundColor3, light.BorderSizePixel = WARM, 0
	light.Visible = false
	shape.Parent = light
	light.Parent = parent
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ClockBloom"
	bloom.Size, bloom.Threshold = 56, 1

	return function(level: number)
		local on = level > 0
		light.Visible = on
		bloom.Parent = if on then workspace.CurrentCamera else nil
		if not on then
			return
		end
		local camera = workspace.CurrentCamera
		local point = camera:WorldToViewportPoint(middle)
		local tall = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
		local size = 2 * radius / math.max(point.Z, 1) * tall * (1.5 + 2.5 * level)
		light.Position = UDim2.fromOffset(point.X, point.Y)
		light.Size = UDim2.fromOffset(size, size)
		light.BackgroundTransparency = 1 - level
		bloom.Intensity = 0.7 * level
	end
end

return GuardGlow
