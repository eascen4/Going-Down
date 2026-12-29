-- The two upgrade boards and the elevator's repair sign: what they say, and how they react.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local Perks = require(Storage.Shared:WaitForChild("Perks"))
local Boosts = require(script.Parent:WaitForChild("Boosts"))
local Format = require(script.Parent:WaitForChild("Format"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local FloorThree = require(Storage.Shared:WaitForChild("FloorThree"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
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

local refreshers: { () -> () } = {}

local wall = floor:WaitForChild("UpgradeWall")
local buy = Storage:WaitForChild("BuyUpgrade") :: RemoteEvent
local guiParent = player:WaitForChild("PlayerGui")
local dark, paper, brass = rgb(24, 22, 20), rgb(255, 240, 208), rgb(217, 173, 103)
local amber, muted = rgb(239, 180, 90), rgb(201, 186, 160)

local function box(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3
): Frame
	local part = Instance.new("Frame")
	part.BorderSizePixel = 0
	part.Position = UDim2.fromOffset(x, y)
	part.Size = UDim2.fromOffset(w, h)
	part.BackgroundColor3 = color
	part.Parent = parent
	return part
end

local function caption(
	parent: Instance,
	y: number,
	height: number,
	size: number,
	font: Enum.Font,
	text: string,
	color: Color3
): TextLabel
	local label = write(parent, 0, 1, font)
	label.Size = UDim2.new(1, 0, 0, height)
	label.Position = UDim2.new(0.5, 0, 0, y)
	label.TextScaled = false
	label.TextSize = size
	label.TextColor3 = color
	label.Text = text
	return label
end

-- Small line drawings on the same fixed canvas as the lettering.
local function icon(parent: Frame, key: string)
	local function line(x: number, y: number, w: number, h: number, angle: number?)
		box(parent, 128 + x - w / 2, 246 + y - h / 2, w, h, brass).Rotation = angle or 0
	end
	local function ring(y: number, w: number, h: number)
		local circle = box(parent, 128 - w / 2, 246 + y - h / 2, w, h, dark)
		Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = brass
		stroke.Parent = circle
	end
	if key == "coins" then
		for y = 15, -15, -15 do
			ring(y, 48, 19)
		end
	elseif key == "speed" then
		ring(2, 47, 47)
		line(0, -27, 4, 11)
		line(0, -32, 16, 4)
		line(0, -5, 3, 16)
		line(6, 6, 16, 3, 35)
	elseif key == "reach" then
		ring(0, 41, 41)
		ring(0, 10, 10)
		for _, d in { -22, 22 } do
			line(d, 0, 17, 3)
			line(0, d, 3, 17)
		end
	elseif key == "value" then
		ring(0, 52, 52)
		ring(0, 39, 39)
		line(0, 0, 3, 22)
		line(-4, -8, 10, 3, -35)
		line(0, 10, 14, 3)
	elseif key == "crank" then
		ring(4, 34, 34)
		line(0, 4, 8, 8)
		line(12, -8, 30, 4, -45)
		line(29, -19, 20, 5)
	elseif key == "more" then
		-- Bulbs with their caps, side by side.
		for _, d in { -30, 0, 30 } do
			local bulb = box(parent, 128 + d - 11, 240, 22, 22, dark)
			Instance.new("UICorner", bulb).CornerRadius = UDim.new(1, 0)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = brass
			stroke.Parent = bulb
			line(d, -14, 10, 8)
		end
	elseif key == "swing" then
		-- A wrench.
		line(-6, 6, 44, 9, -45)
		line(12, -12, 27, 9, 45)
		line(25, -13, 17, 8, -45)
		line(13, -25, 17, 8, -45)
	elseif key == "worth" then
		-- A key, with a plus.
		ring(-13, 24, 24)
		line(0, 13, 7, 30)
		line(7, 17, 12, 5)
		line(7, 26, 12, 5)
		line(28, -13, 14, 4)
		line(28, -13, 4, 14)
	elseif key == "badgeLuck" then
		-- A clover.
		for _, spot in { { -11, -12 }, { 11, -12 }, { -11, 9 }, { 11, 9 } } do
			local leaf = box(parent, 128 + spot[1] - 10, 246 + spot[2] - 10, 20, 20, dark)
			Instance.new("UICorner", leaf).CornerRadius = UDim.new(1, 0)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = brass
			stroke.Parent = leaf
		end
		line(8, 26, 4, 18, -25)
	elseif key == "rolls" then
		-- A badge, rushing past.
		line(10, 0, 44, 28)
		box(parent, 128 + 10 - 19, 246 - 11, 38, 22, dark)
		line(10, -3, 26, 3)
		line(10, 4, 18, 3)
		for _, d in { -9, 0, 9 } do
			line(-26, d, if d == 0 then 20 else 13, 3)
		end
	elseif key == "luggage" then
		for _, spot in { { -17, 12 }, { 17, 12 }, { 0, -12 } } do
			line(spot[1], spot[2], 30, 20)
			box(parent, 128 + spot[1] - 12, 246 + spot[2] - 7, 24, 14, dark)
			line(spot[1], spot[2] - 12, 10, 4)
		end
	else
		for _, d in { -1, 1 } do
			line(d * 10, -14, 35, 3, d * 55)
			line(d * 10, 14, 35, 3, -d * 55)
		end
		line(21, -22, 15, 3)
		line(21, -22, 3, 15)
	end
end

type Inside = (x: number, y: number, z: number) -> boolean
-- What a board is paid with: the player's attribute, and the word on its prices.
type Money = { attribute: string, word: string }
local COINS: Money = { attribute = "Cash", word = "coins" }
local KEYS: Money = { attribute = "Keys", word = "keys" }
local function column(
	number: number,
	back: Frame,
	index: number,
	upgrade: Balance.Upgrade,
	inside: Inside,
	money: Money
)
	local function wallet(): number
		return tonumber(player:GetAttribute(money.attribute)) or 0
	end
	local key = upgrade.key
	local col = box(back, 14 + (index - 1) * 256, 0, 256, 412, dark)
	col.Name = key
	if index > 1 then
		box(col, 0, 105, 2, 260, rgb(88, 70, 49))
	end
	caption(col, 105, 50, 30, Enum.Font.GothamBold, upgrade.name, paper)
	local levelText = caption(col, 155, 34, 26, Enum.Font.GothamBold, "", muted)
	icon(col, key)
	local effect = caption(col, 281, 44, 33, Enum.Font.GothamBold, "", paper)
	local button = Instance.new("TextButton")
	button.Name = "Buy"
	button.Size = UDim2.fromOffset(222, 64)
	button.Position = UDim2.fromOffset(17, 332)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 34
	button.Parent = col
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
	-- Keep the price as the visible button, with the rest of its column as a touch target.
	local target = Instance.new("TextButton")
	target.Name = "Upgrade"
	target.Text = ""
	target.BackgroundTransparency = 1
	target.Size = UDim2.fromOffset(246, 236)
	target.Position = UDim2.fromOffset(5, 96)
	target.Selectable = false
	target.Parent = col
	local known = 1
	local function refresh()
		local level = tonumber(player:GetAttribute(key)) or 1
		local cost: number? = upgrade.costs[level]
		local ready = cost ~= nil and wallet() >= cost
		levelText.Text = `LEVEL  {level - 1} / {#upgrade.costs}`
		local function value(n: number): string
			if key == "golden" then
				return `{math.round(n * 100)}%`
			elseif key == "rare" or key == "worth" or key == "badgeLuck" then
				return `×{n}`
			end
			return tostring(Perks.boardValue(key, n, Boosts.value))
		end
		local nextValue = upgrade.values[level + 1]
		effect.Text = value(upgrade.values[level])
			.. (if nextValue then " → " .. value(nextValue) else "")
			.. (if key == "speed" or key == "crank" or key == "rolls" then " s" else "")
		button.Text = if cost then `{Format.number(cost)} {money.word}` else "MAX"
		button.BackgroundColor3 = if ready then amber else rgb(54, 48, 41)
		button.TextColor3 = if ready then dark else muted
		button.AutoButtonColor = ready
		if level > known then
			Sounds.onFloor(number, "press")
		end
		known = level
	end
	table.insert(refreshers, refresh)
	local function purchase()
		local cost = upgrade.costs[known]
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not cost or not root or not root:IsA("BasePart") then
			return
		end
		local pos = root.Position
		if wallet() < cost or not inside(pos.X, pos.Y, pos.Z) then
			Sounds.play("deny")
			return
		end
		buy:FireServer(key, known)
	end
	button.Activated:Connect(purchase)
	target.Activated:Connect(purchase)
end

local function hang(
	number: number,
	part: BasePart,
	board: { name: string, items: { Balance.Upgrade } },
	inside: Inside,
	money: Money
)
	local gui = Instance.new("SurfaceGui")
	gui.Name = board.name
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Face = Enum.NormalId.Right
	gui.LightInfluence = 0.08
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local width = #board.items * 256 + 28
	gui.CanvasSize = Vector2.new(width, 420)
	local back = box(gui, 0, 0, width, 420, dark)
	for i, upgrade in board.items do
		column(number, back, i, upgrade, inside, money)
	end
	local border = box(back, 9, 9, width - 18, 402, dark)
	border.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(158, 122, 75)
	stroke.Thickness = 3
	stroke.Parent = border
	for _, x in { 9, width - 27 } do
		for _, y in { 9, 393 } do
			box(back, x, y, 18, 18, stroke.Color)
			box(back, x + 3, y + 3, 12, 12, dark)
		end
	end
	caption(back, 20, 60, 50, Enum.Font.Antique, string.upper(board.name), paper)
	box(back, 36, 87, width - 72, 2, rgb(158, 122, 75))
	gui.Parent = guiParent
	return gui
end
for _, board in Balance.boards do
	hang(1, wall:WaitForChild(board.name) :: BasePart, board, Balance.inBoardRange, COINS)
end

-- Floor two's board stays dark until the first bulb, so nothing glows in the arrival.
local two = Balance.floorTwo
local below = workspace:WaitForChild("FloorTwo"):WaitForChild("UpgradeBoard")
local lower = hang(
	2,
	below:WaitForChild("Panel") :: BasePart,
	{ name = two.upgradeBoard, items = two.upgrades },
	function(x, y, z)
		return FloorTwo.inRoom(two, x, y, z)
	end,
	COINS
)
table.insert(refreshers, function()
	lower.Enabled = player:GetAttribute("CanTravel") == true
end)

local three = Balance.floorThree
local deepest = workspace:WaitForChild("FloorThree"):WaitForChild("UpgradeBoard")
hang(
	3,
	deepest:WaitForChild("Panel") :: BasePart,
	{ name = three.upgradeBoard, items = three.upgrades },
	function(x, y, z)
		return FloorThree.inRoom(three, x, y, z)
	end,
	KEYS
)

local four = Balance.floorFour
local press = workspace:WaitForChild("FloorFour"):WaitForChild("UpgradeBoard")
hang(
	4,
	press:WaitForChild("Panel") :: BasePart,
	{ name = four.upgradeBoard, items = four.upgrades },
	function(x, y, z)
		return FloorFour.inRoom(four, x, y, z)
	end,
	KEYS
)

-- A sign with one big price: how close you are, and a bell once you can pay. The prompt beside it,
-- made by the server, takes the payment.
local function priceSign(
	number: number,
	plate: BasePart,
	prompt: ProximityPrompt,
	money: Money,
	price: number,
	words: { offer: string, problem: string, enough: string },
	forSale: () -> boolean,
	isPaid: () -> boolean
)
	prompt.ObjectText = `{Format.number(price)} {money.word}`
	local sign = surface(plate, Enum.NormalId.Front)
	local title = write(sign, 0.07, 0.2, Enum.Font.GothamBold)
	local repair = write(sign, 0.28, 0.42, Enum.Font.GothamBlack)
	repair.Text = words.offer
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
	player:GetAttributeChangedSignal("Run"):Connect(function()
		rang = false
	end)
	table.insert(refreshers, function()
		local share = math.min((tonumber(player:GetAttribute(money.attribute)) or 0) / price, 1)
		local shown = forSale() and not isPaid()
		prompt.Enabled = shown and share == 1 and not player:GetAttribute("InScene")
		sign.Visible = shown
		if not shown then
			return
		end
		bar.Size = UDim2.fromScale(share, 1)
		sign.BackgroundColor3 = if share == 1 then LIT else CREAM
		title.Text = if share == 1 then words.enough else words.problem
		if share == 1 and not rang then
			rang = true
			-- The gate only leads to the ghost. Its elevator rings after that scene.
			if money == COINS then
				Sounds.ready(number)
			else
				Sounds.onFloor(number, "bell")
			end
		end
	end)
end

local function repairSign(
	hall: Instance,
	price: number,
	problem: string,
	forSale: () -> boolean,
	isPaid: () -> boolean
)
	local call = hall:WaitForChild("Elevator"):WaitForChild("CallButton")
	priceSign(
		if hall == floor then 1 else 2,
		hall:WaitForChild("RepairSign"):WaitForChild("Plate") :: BasePart,
		call:WaitForChild("Repair") :: ProximityPrompt,
		COINS,
		price,
		{
			offer = `REPAIR {Format.number(price)}`,
			problem = problem,
			enough = "YOU CAN AFFORD THE",
		},
		forSale,
		isPaid
	)
end
repairSign(floor, Balance.repairCost, "ELEVATOR OUT OF ORDER", function()
	return true
end, function()
	return player:GetAttribute("RepairStarted") ~= nil or player:GetAttribute("Repaired") == true
end)
-- Floor two's sign stays dark until the first bulb, like its board.
repairSign(workspace:WaitForChild("FloorTwo"), two.repairCost, "IT WON'T GO ANY LOWER", function()
	return player:GetAttribute("CanTravel") == true
end, function()
	return player:GetAttribute("LaterRepairStarted") ~= nil
		or ((player:GetAttribute("Highest") :: number?) or 1) >= 3
end)

local cellar = workspace:WaitForChild("FloorThree")
local lock = cellar:WaitForChild("Cage"):WaitForChild("Gate"):WaitForChild("LockPlate")
priceSign(
	3,
	cellar:WaitForChild("GateSign"):WaitForChild("Plate") :: BasePart,
	lock:WaitForChild("Unlock") :: ProximityPrompt,
	KEYS,
	three.gateCost,
	{
		offer = `{Format.number(three.gateCost)} KEYS`,
		problem = "THE GATE IS LOCKED",
		enough = "YOU HAVE ENOUGH",
	},
	function()
		return true
	end,
	function()
		return player:GetAttribute("GateOpen") == true
	end
)

local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end
player.AttributeChanged:Connect(refreshAll)
refreshAll()
