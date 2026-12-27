-- What the player's badges are, read from the attributes the server publishes. A badge that was just
-- rolled stays out of it until its name has stopped at the marker, so nothing gives it away.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local FloorTwo = require(Storage.Shared:WaitForChild("FloorTwo"))
local Luck = require(Storage.Shared:WaitForChild("Luck"))
local player = Players.LocalPlayer
local rules = Balance.floorFour

local BadgeBook = {}

-- From plain paper and leather to colors that don't belong in a hotel.
local hex = Color3.fromHex
local colors: { [string]: Color3 } = {
	trainee = hex("d8cdb4"),
	porter = hex("c9a27a"),
	sweeper = hex("b9c4a0"),
	bellhop = hex("e08a78"),
	housekeeper = hex("8fd0a0"),
	luggageHandler = hex("d9b36a"),
	doorman = hex("76c5cf"),
	phoneOperator = hex("c7a0e8"),
	headPorter = hex("8fa4f0"),
	nightManager = hex("5f86ff"),
	nightPorter = hex("8b6cff"),
	lampLighter = hex("ffb648"),
	keyKeeper = hex("ffe04a"),
	floor13Porter = hex("ff8a3c"),
	nobodysBellhop = hex("a9b4c8"),
	roomZero = hex("ff5a4a"),
	wrongFloor = hex("ff4f9a"),
	notOnFile = hex("3ff0a8"),
	neverClockedOut = hex("d24bff"),
	stillHere = hex("f4ffff"),
}
function BadgeBook.color(key: string): Color3
	return colors[key]
end

-- Only the rarest badge glows: a light passes over its letters without end.
local GLOW = "Glow"
local glows: { [UIGradient]: boolean } = {}
function BadgeBook.paint(label: TextLabel, key: string?)
	label.TextColor3 = if key then colors[key] else label.TextColor3
	local glow = label:FindFirstChild(GLOW) :: UIGradient?
	if key == "stillHere" and not glow then
		local new = Instance.new("UIGradient")
		new.Name = GLOW
		new.Rotation = 20
		new.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("4fd8e8")),
			ColorSequenceKeypoint.new(0.4, hex("8ff0f4")),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.6, hex("8ff0f4")),
			ColorSequenceKeypoint.new(1, hex("4fd8e8")),
		})
		new.Parent = label
		glows[new] = true
	elseif key ~= "stillHere" and glow then
		glows[glow] = nil
		glow:Destroy()
	end
end
RunService.PreRender:Connect(function()
	local at = (os.clock() * 0.6) % 2 - 1
	for glow in glows do
		glow.Offset = Vector2.new(at, 0)
	end
end)

-- The roll whose names are still sliding.
local sliding: { key: string, new: boolean }? = nil
-- Kinds found since the player last looked at their badges.
local fresh: { [string]: boolean } = {}

function BadgeBook.count(key: string): number
	local count = tonumber(player:GetAttribute("badge_" .. key)) or 0
	return if sliding and sliding.key == key then math.max(count - 1, 0) else count
end

function BadgeBook.kinds(): number
	local total = 0
	for _, badge in rules.badges do
		total += if BadgeBook.count(badge.key) > 0 then 1 else 0
	end
	return total
end

function BadgeBook.worn(): string?
	local worn = player:GetAttribute("Badge")
	return if typeof(worn) == "string" and BadgeBook.count(worn) > 0 then worn else nil
end

-- The luck that the badges add to everything.
function BadgeBook.luck(): number
	return FloorFour.luck(rules, BadgeBook.worn(), BadgeBook.kinds())
end

-- All the luck a roll has.
function BadgeBook.rollLuck(): number
	local level = tonumber(player:GetAttribute("badgeLuck")) or 1
	local bulbs = FloorTwo.boost(Balance.floorTwo, function(key)
		return tonumber(player:GetAttribute("bulb_" .. key)) or 0
	end, "luck")
	return bulbs * BadgeBook.luck() * rules.upgrades[1].values[level]
end

local oneIn: { number } = {}
for index, badge in rules.badges do
	oneIn[index] = badge.oneIn
end
-- Each badge's true chance right now.
function BadgeBook.chances(): { number }
	return Luck.chances(oneIn, BadgeBook.rollLuck())
end

function BadgeBook.fresh(key: string?): boolean
	if key then
		return fresh[key] == true
	end
	return next(fresh) ~= nil
end
function BadgeBook.looked()
	table.clear(fresh)
end

local changed = Instance.new("BindableEvent")
BadgeBook.changed = changed.Event :: RBXScriptSignal
local waiting = false
local function tell()
	if not waiting then
		waiting = true
		-- One roll changes several attributes. Tell everyone once.
		task.defer(function()
			waiting = false
			changed:Fire()
		end)
	end
end
player.AttributeChanged:Connect(function(name)
	if string.find(name, "^[bB]adge") or string.find(name, "^bulb_") then
		tell()
	end
end)

-- For the roll menu: the names start sliding, and the badge is shown.
function BadgeBook.start(key: string, new: boolean)
	sliding = { key = key, new = new }
end
function BadgeBook.land()
	local done = sliding
	sliding = nil
	if done and done.new then
		fresh[done.key] = true
	end
	tell()
end

return BadgeBook
