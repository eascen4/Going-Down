-- The five upgrade panels and the elevator's repair sign: what they say, and how they react.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Format = require(script.Parent:WaitForChild("Format"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local floor = workspace:WaitForChild("FloorOne")

local rgb = Color3.fromRGB
local INK, CREAM, LIT = rgb(48, 30, 18), rgb(196, 176, 132), rgb(255, 214, 128)

local function surface(part: BasePart, face: Enum.NormalId): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	-- Signs stay readable in the dark corners.
	gui.LightInfluence = 0.25
	gui.Parent = part
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BorderSizePixel = 0
	back.BackgroundColor3 = CREAM
	back.Parent = gui
	return back
end

local function write(parent: Instance, y: number, height: number, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.94, height)
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = INK
	label.Parent = parent
	return label
end

-- What the next level changes, in the player's terms.
local function change(key: string, now: number, next: number?): string
	local unit = if key == "golden" then 100 else 1
	local numbers = `{now * unit}` .. (if next then ` → {next * unit}` else "")
	if key == "coins" then
		return `{numbers} per shake`
	elseif key == "speed" then
		return `every {numbers} seconds`
	elseif key == "reach" then
		return `reach {numbers}`
	elseif key == "value" then
		return `worth {numbers} each`
	end
	return `{numbers} in 100, worth x{Balance.goldenTimes}`
end

local function cash(): number
	return tonumber(player:GetAttribute("Cash")) or 0
end

type Glow = { light: PointLight, button: BasePart }
local glowing: { Glow } = {}
local refreshers: { () -> () } = {}

for index, upgrade in Balance.upgrades do
	local panel = floor:WaitForChild("UpgradeWall"):WaitForChild(`Panel{index}`)
	local button = panel:WaitForChild("Button") :: BasePart
	local sleeve = panel:WaitForChild("ButtonSide") :: BasePart
	local light = panel:WaitForChild("ButtonLamp"):WaitForChild("ButtonLight") :: PointLight
	local prompt = button:WaitForChild("Buy") :: ProximityPrompt
	local idleColor, idleBrightness = button.Color, light.Brightness
	local buttonHome, sleeveHome = button.Position, sleeve.Position

	local nameBack = surface(panel:WaitForChild("NamePlate") :: BasePart, Enum.NormalId.Right)
	local name = write(nameBack, 0.06, 0.5, Enum.Font.GothamBlack)
	name.Text = string.upper(upgrade.name)
	local effect = write(nameBack, 0.6, 0.32, Enum.Font.GothamBold)
	local priceBack = surface(panel:WaitForChild("PricePlate") :: BasePart, Enum.NormalId.Right)
	local price = write(priceBack, 0.06, 0.88, Enum.Font.GothamBlack)

	local burst = Instance.new("ParticleEmitter")
	burst.Enabled = false
	burst.Color = ColorSequence.new(rgb(255, 210, 110))
	burst.LightEmission = 1
	burst.LightInfluence = 0
	burst.Size = NumberSequence.new(0.4, 0)
	burst.Lifetime = NumberRange.new(0.3, 0.7)
	burst.Speed = NumberRange.new(8, 16)
	burst.Drag = 4
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.EmissionDirection = Enum.NormalId.Right
	burst.Parent = button

	local glow: Glow = { light = light, button = button }
	local known = 1
	local function refresh()
		local level = tonumber(player:GetAttribute(upgrade.key)) or 1
		local cost: number? = upgrade.costs[level]
		local ready = cost ~= nil and cash() >= cost
		effect.Text = change(upgrade.key, upgrade.values[level], upgrade.values[level + 1])
		price.Text = if cost then Format.number(cost) else "MAX"
		nameBack.BackgroundColor3 = if ready then LIT else CREAM
		priceBack.BackgroundColor3 = if ready then LIT else CREAM
		prompt.Enabled = cost ~= nil
		if cost then
			prompt.ObjectText = `{upgrade.name}: {Format.number(cost)}`
			prompt.ActionText = if ready then "Buy" else `Need {Format.number(cost - cash())} more`
		end

		local place = table.find(glowing, glow)
		if ready and not place then
			table.insert(glowing, glow)
			button.Material = Enum.Material.Neon
		elseif place and not ready then
			table.remove(glowing, place)
			button.Material = Enum.Material.SmoothPlastic
			light.Brightness = idleBrightness
			button.Color = idleColor
		end
		if not cost then
			button.Color = rgb(110, 70, 40)
		end

		if level > known then
			burst:Emit(40)
			Sounds.play("press")
			task.delay(0.08, Sounds.play, "coin", 0.6, 1.5)
			task.delay(0.18, Sounds.play, "coin", 0.9, 1.5)
			local push = Vector3.new(-0.32, 0, 0)
			button.Position, sleeve.Position = buttonHome + push, sleeveHome + push
			local out = Enum.EasingDirection.Out
			local back = TweenInfo.new(0.4, Enum.EasingStyle.Back, out, 0, false, 0.1)
			TweenService:Create(button, back, { Position = buttonHome }):Play()
			TweenService:Create(sleeve, back, { Position = sleeveHome }):Play()
		end
		known = level
	end
	table.insert(refreshers, refresh)

	prompt.Triggered:Connect(function()
		local cost: number? = upgrade.costs[tonumber(player:GetAttribute(upgrade.key)) or 1]
		if cost and cash() < cost then
			Sounds.play("deny")
			price.TextColor3 = rgb(200, 30, 20)
			TweenService:Create(price, TweenInfo.new(0.6), { TextColor3 = INK }):Play()
		end
	end)
end

-- An affordable button breathes, so you can spot it from across the room.
RunService.PreRender:Connect(function()
	local wave = 0.5 + 0.5 * math.sin(os.clock() * 4)
	for _, glow in glowing do
		glow.light.Brightness = 2 + 1.6 * wave
		glow.button.Color = rgb(255, 120, 20):Lerp(rgb(255, 190, 70), wave)
	end
end)

local plate = floor:WaitForChild("RepairSign"):WaitForChild("Plate") :: BasePart
local sign = surface(plate, Enum.NormalId.Front)
local title = write(sign, 0.07, 0.2, Enum.Font.GothamBold)
local repair = write(sign, 0.28, 0.42, Enum.Font.GothamBlack)
repair.Text = `REPAIR {Format.number(Balance.repairCost)}`
local track = Instance.new("Frame")
track.Position = UDim2.fromScale(0.06, 0.76)
track.Size = UDim2.fromScale(0.88, 0.14)
track.BorderSizePixel = 0
track.BackgroundColor3 = INK
track.Parent = sign
local bar = Instance.new("Frame")
bar.BorderSizePixel = 0
bar.BackgroundColor3 = rgb(255, 160, 40)
bar.Parent = track
local rang = false
table.insert(refreshers, function()
	local share = math.min(cash() / Balance.repairCost, 1)
	bar.Size = UDim2.fromScale(share, 1)
	sign.BackgroundColor3 = if share == 1 then LIT else CREAM
	title.Text = if share == 1 then "YOU CAN AFFORD THE" else "ELEVATOR OUT OF ORDER"
	if share == 1 and not rang then
		rang = true
		Sounds.play("bell")
	end
end)

local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end
player.AttributeChanged:Connect(refreshAll)
refreshAll()
