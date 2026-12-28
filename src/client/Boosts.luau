-- What the restocker's upgrades do for this player, read from the attributes the server publishes.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Perks = require(Storage:WaitForChild("Shared"):WaitForChild("Perks"))
local player = Players.LocalPlayer

local Boosts = {}

function Boosts.level(key: string): number
	return tonumber(player:GetAttribute(key)) or 1
end

function Boosts.value(key: string): number
	return Perks.value({ [key] = Boosts.level(key) }, key)
end

return Boosts
