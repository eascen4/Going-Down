-- The playtest panel's server side, in Studio only. A jump ends Play; the GoingDownPlaytest plugin
-- (src/plugin) then starts it again and passes the chosen moment along.
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Moments = require(Storage.Shared.Moments)

-- `moment` is what this Play jumped to, if anything.
local Playtest = { moment = nil :: string? }
if not RunService:IsStudio() then
	return Playtest
end

local Tests: any = game:GetService("StudioTestService")
local args: any = Tests:GetTestArgs()
-- Only the plugin can start Play again, and only if it started this one.
local canJump = type(args) == "table" and args.playtest == true
if canJump and Moments.known(args.moment) then
	Playtest.moment = args.moment
	local win = args.moment == "win"
	workspace:SetAttribute("TestBoss", if win or args.moment == "boss" then true else nil)
	workspace:SetAttribute("TestEnding", if win then true else nil)
end
workspace:SetAttribute("PlaytestJumps", canJump)

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = Storage
	return event
end

remote("PlaytestJump").OnServerEvent:Connect(function(_, key: unknown)
	if canJump and Moments.known(key) then
		Tests:EndTest({ jump = key })
	end
end)

-- Printed to Studio's log, where scripts/playtest-notes.ps1 finds and keeps them.
local started = os.clock()
local note = remote("PlaytestNote")
note.OnServerEvent:Connect(function(player, text: unknown, inScene: unknown)
	if type(text) ~= "string" or not Moments.note(text) then
		note:FireClient(player, false)
		return
	end
	local character = player.Character
	local at = if character then character:GetPivot().Position else Vector3.zero
	local about: { [string]: any } = {
		text = text,
		when = DateTime.now():ToIsoDate(),
		playedSeconds = math.round(os.clock() - started),
		startedAt = Playtest.moment or "ordinary start",
		inScene = inScene == true,
		position = { math.round(at.X), math.round(at.Y), math.round(at.Z) },
		-- Floor, coins, keys, upgrade levels and bulbs.
		player = player:GetAttributes(),
	}
	print("[NOTE] " .. game:GetService("HttpService"):JSONEncode(about))
	note:FireClient(player, true)
end)

return Playtest
