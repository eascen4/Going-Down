-- The GoingDownPlaytest plugin, saved on the user's computer and not part of the game. Its button
-- starts Play; when the panel in the game asks for a jump, it starts Play again at that moment.
local RunService = game:GetService("RunService")
local Tests: any = game:GetService("StudioTestService")
local PLACE = 122839479902519
local plugin: any = plugin

-- Studio also loads plugins inside the running game.
if not RunService:IsEdit() then
	return
end

local toolbar = plugin:CreateToolbar("Going Down")
local button =
	toolbar:CreateButton("Playtest", "Play Going Down with jumps. Press P in Play.", "", "Playtest")
button.ClickableWhenViewportHidden = true

local running = false
button.Click:Connect(function()
	button:SetActive(false)
	if running then
		return
	end
	if game.PlaceId ~= PLACE then
		warn("The Playtest button only works in Going Down.")
		return
	end
	running = true
	local moment: string? = nil
	repeat
		local ok, result = pcall(function()
			return Tests:ExecutePlayModeAsync({ playtest = true, moment = moment })
		end)
		if not ok then
			warn("Could not start Play:", result)
		end
		-- Nothing comes back when the user stops Play.
		moment = if ok and type(result) == "table" then result.jump else nil
	until not moment
	running = false
end)
