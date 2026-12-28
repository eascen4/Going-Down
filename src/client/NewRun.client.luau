-- After a win: out of the white light comes the very first view of the game again. Inside the elevator, as
-- when the opening began; a ding, and its doors open on the lobby. The Night Guard's script makes the
-- white, and this one takes it over.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Balance"))
local Shot = require(Shared:WaitForChild("Shot"))
local Client = script.Parent
local Cars = require(Client:WaitForChild("Cars"))
local Film = require(Client:WaitForChild("Film"))
local Kit = require(Client:WaitForChild("Kit"))
local Sounds = require(Client:WaitForChild("Sounds"))
local Stage = require(Client:WaitForChild("Stage"))
local opening = require(Client:WaitForChild("shots"):WaitForChild("Opening"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local T = Balance.newRun

-- How strong the elevator's lamps are in the opening, and as usual.
local DIM = 0.69

local function smooth(from: number, to: number, t: number): number
	local k = math.clamp((t - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

local function play(started: number)
	local car = Cars.get(workspace:WaitForChild("Lobby"))
	local screen = Kit.screen("RideCurtain", 60, Enum.ScreenInsets.None)
	local white = Kit.box(screen, Color3.fromRGB(255, 246, 224), UDim2.new(), UDim2.fromScale(1, 1))
	local first = Film.load(opening)(0)
	local eyes = Film.place(first, "camera")
	local rain = Sounds.voice("rain")
	local loud = 0.5
	rain.Looping, rain.Volume = true, 0
	rain:Play()

	local function elapsed(): number
		return workspace:GetServerTimeNow() - started
	end
	local leave = Stage.enter(function()
		local t = elapsed()
		white.BackgroundTransparency = smooth(T.white, T.clear, t)
		local opened = smooth(T.open, T.opened, t)
		Cars.setPower(car, first.power[1] * (DIM + (1 - DIM) * opened))
		Cars.setDoors(car, 1 - opened)
		-- Faint through the shut doors.
		rain.Volume = loud * (0.2 * smooth(T.white, T.clear, t) + 0.8 * opened)
		camera.CFrame = eyes
		local size = camera.ViewportSize
		camera.FieldOfView = Shot.wide(first.view[1], size.X, size.Y)
	end)

	local function at(moment: number, run: () -> ())
		while elapsed() < moment do
			RunService.PreRender:Wait()
		end
		run()
	end
	at(T.ding, function()
		Sounds.play("bell", 1, 0.8)
	end)
	at(T.open, function()
		Sounds.play("doors", 0.9, 0.8)
	end)
	at(T.opened + 0.2, function() end)
	screen:Destroy()
	Cars.reset(car)
	Cars.setDoors(car, 0)
	leave(math.max(started + T.seconds - workspace:GetServerTimeNow(), 0.3), true)
	-- The lobby has no rain of its own to hear yet, so it dies away.
	local left = os.clock()
	repeat
		RunService.PreRender:Wait()
		rain.Volume = loud * (1 - smooth(0, 5, os.clock() - left))
	until rain.Volume <= 0
	rain:Stop()
end

player:GetAttributeChangedSignal("NewRunStarted"):Connect(function()
	play(player:GetAttribute("NewRunStarted") :: number)
end)
