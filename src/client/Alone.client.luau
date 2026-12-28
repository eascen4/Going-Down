-- Everyone plays by themselves: this device keeps the bodies of the other players in the server out of the
-- world, and with them their names, sounds and collisions. Nobody can chat either.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local Storage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local localPlayer = Players.LocalPlayer

local shelf = Instance.new("Folder")
shelf.Name = "OtherPlayers"
shelf.Parent = Storage

local function putAway(character: Model)
	-- The server puts a new body in the world once more after this device first hears of it.
	local function check()
		if character:IsDescendantOf(workspace) then
			task.defer(function()
				if character:IsDescendantOf(workspace) then
					character.Parent = shelf
				end
			end)
		end
	end
	character.AncestryChanged:Connect(check)
	check()
end
local function meet(player: Player)
	if player == localPlayer then
		return
	end
	player.CharacterAdded:Connect(putAway)
	if player.Character then
		putAway(player.Character)
	end
end
Players.PlayerAdded:Connect(meet)
for _, player in Players:GetPlayers() do
	meet(player)
end

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
for _, name in { "ChatWindowConfiguration", "ChatInputBarConfiguration", "BubbleChatConfiguration" } do
	local settings: any = TextChatService:FindFirstChildOfClass(name)
	if settings then
		settings.Enabled = false
	end
end
