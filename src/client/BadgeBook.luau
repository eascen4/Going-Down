-- What the player's badges are, read from the attributes the server publishes.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Balance = require(Storage:WaitForChild("Shared"):WaitForChild("Balance"))
local FloorFour = require(Storage.Shared:WaitForChild("FloorFour"))
local player = Players.LocalPlayer
local rules = Balance.floorFour

local BadgeBook = {}

function BadgeBook.count(key: string): number
	return tonumber(player:GetAttribute("badge_" .. key)) or 0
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
	return if typeof(worn) == "string" then worn else nil
end

-- The luck that the badges add to everything.
function BadgeBook.luck(): number
	return FloorFour.luck(rules, BadgeBook.worn(), BadgeBook.kinds())
end

return BadgeBook
