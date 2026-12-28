-- A repair as it was filmed: the player at the open hatch, the knock, the ride down in first person, and
-- the doors opening on the next floor. The step back into the normal view is left to whoever plays it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shot = require(Storage:WaitForChild("Shared"):WaitForChild("Shot"))
local Cars = require(script.Parent:WaitForChild("Cars"))
local Film = require(script.Parent:WaitForChild("Film"))
local FilmBody = require(script.Parent:WaitForChild("FilmBody"))
local RepairWrench = require(script.Parent:WaitForChild("RepairWrench"))
local ScenePieces = require(script.Parent:WaitForChild("ScenePieces"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

export type Ride = {
	film: Shot.Film,
	from: Cars.Car,
	-- Nil when the ride goes dark before it gets there: the next scene shows the arrival.
	read to: Cars.Car?,
}
local WRENCH = "RepairWrench"
-- How long the picture takes to go black, for a ride that ends in the dark.
local DARKEN = 0.5

-- How firmly a hand holds the wrench in the film: fully with the palm on its handle, not at all once it
-- has let go.
local function grip(row: Shot.Row, wrench: CFrame, side: string): number
	local at = wrench:PointToObjectSpace(FilmBody.palm(row, "body", side).Position)
	local along = at - Vector3.new(0, 0, math.clamp(at.Z, -2, 0.7))
	return math.clamp((0.95 - along.Magnitude) / 0.4, 0, 1)
end

local RepairRide = {}

-- Runs from the payment, `started` on the server's clock, until the player steps back.
-- `curtain` goes black as the ride ends.
function RepairRide.play(ride: Ride, started: number, curtain: Frame?)
	local film, from, to = ride.film, ride.from, ride.to
	local at, M = Film.load(film), film.marks
	local seconds = if to then film.frames / film.fps else M.arrive
	-- The films stand on floor one.
	local offset = Vector3.new(0, from.height, 0)
	local function elapsed(): number
		return workspace:GetServerTimeNow() - started
	end

	local set = Instance.new("Folder")
	set.Name = "RepairScene"
	set.Parent = workspace
	local hatch = ScenePieces.hatch(set, from.height)
	local passing = ScenePieces.passing(set, from.height, 0.5)
	local wrench = RepairWrench.build()
	wrench.Name = WRENCH
	-- The shot of the dial needs a little light of its own.
	local dial = ScenePieces.lamp(
		set,
		Vector3.new(0.6, 12.6, 15.5) + offset,
		Color3.fromRGB(255, 200, 130),
		9,
		Vector3.new(0, 12.7, 19) + offset,
		60
	)

	-- When the scene starts late, or the server is about to take the character to the next floor, the
	-- body is left alone.
	local last = if M.glance then 10.2 else M.firstPerson
	local bodyNow = FilmBody.follow(player)
	local posing = RunService.PreSimulation:Connect(function()
		local body, t = bodyNow(), elapsed()
		if not body or t >= last then
			return
		end
		local row = at(t)
		local held = row.wrenchSeen[1] == 1
		local place = Film.place(row, "wrench")
		local grips = {
			left = if held then grip(row, place, "Left") else 0,
			right = if held then grip(row, place, "Right") else 0,
		}
		local inside = row.shown[1] ~= 1
		body.pose(row, "body", {
			ground = 0,
			offset = offset,
			grips = grips,
			eyes = if inside then 1 else 0,
		})
	end)

	-- The work starts in shadow on floor two. A warm reflection off the doorway picks up
	-- the wrench and the player's face until the cut to first person.
	local fill =
		ScenePieces.lamp(set, Vector3.new(3, 7, 15) + offset, Color3.fromRGB(255, 216, 171), 17)
	local track = if M.glance then "firstFilm" else "laterFilm"
	local sound = Sounds.film(track)
	local grade = ScenePieces.grade()
	-- Match the car light across the cut. As the doors open, let the light spill onto
	-- the landing again, then finish the transition when the camera pulls back.
	local cabin = 0.29
	local function restoreLight(k: number)
		grade(1 - k)
		if to then
			Cars.setPower(to, cabin + (1 - cabin) * k)
		end
	end
	restoreLight(0)
	local view = RunService.PreRender:Connect(function()
		local t = elapsed()
		local row = at(t)
		local size = camera.ViewportSize
		local place = Film.place(row, "camera") + offset
		-- Straight from the front, the whole entrance stays in view on a narrow screen as well.
		if math.abs(row.cameraTurn[2]) > 0.9995 and math.abs(row.camera[1] - 0.7) < 0.3 then
			local wide, back = Shot.entrance(size.X, size.Y)
			camera.CFrame = place * CFrame.new(0, 0, back)
			camera.FieldOfView = if wide > Shot.entrance(1920, 1080) then wide else row.view[1]
		else
			-- A tall player's face would be out of the close view over the wrench.
			local body = bodyNow()
			local tall = if body
					and M.glance
					and t < film.cuts[2] / film.fps
				then math.max(0, body.rise)
				else 0
			camera.CFrame = place + Vector3.new(0, 0.4 * tall, 0)
			camera.FieldOfView = Shot.wide(row.view[1] * (1 + 0.2 * tall), size.X, size.Y)
		end
		camera.Focus = camera.CFrame * CFrame.new(0, 0, -10)

		Cars.setDoors(from, row.doors[1])
		if to then
			Cars.setDoors(to, row.doorsNext[1])
		end
		if t >= M.open then
			restoreLight(0.5 * (1 - row.doorsNext[1]))
		end
		local outside = t < M.firstPerson
		fill.Brightness = if outside then (if M.glance then 0.28 else 0.85) else 0
		Cars.setPower(from, row.power[1] * (if outside then 0.62 else cabin))
		Cars.setNeedle(from, row.needle[1])
		Cars.setInner(from, from.rest + row.needle[1] * Cars.STEP / 24)
		local swing = row.chandelier[1] * 0.45
		Cars.sway(from, row.cabin[1], swing, swing * 0.4)
		hatch.set(row.cabin[1], row.nut[1])
		passing.set(row.passing[1], row.passingLight[1] * math.sin(row.passing[1] % 1 * math.pi))
		dial.Brightness = if M.needle and t >= 4.46 and t < 5.06 and M.glance then 0.42 else 0

		if row.wrenchSeen[1] == 1 then
			wrench:PivotTo(Film.place(row, "wrench") + offset)
			wrench.Parent = set
		else
			wrench.Parent = nil
		end
		local body = bodyNow()
		if body then
			local shown = row.shown[1]
			body.show(if shown == 1 then "all" elseif shown == 2 then "arm" else "none")
		end
	end)

	local parked = false
	repeat
		local t = elapsed()
		sound(t)
		if curtain then
			local dark = math.clamp((t - (seconds - DARKEN)) / DARKEN, 0, 1)
			curtain.BackgroundTransparency = 1 - dark
			if dark > 0 then
				Sounds.voice(track).Volume = 1 - dark
			end
		end
		-- Out of sight, back to where the server has the character, until it moves on.
		if t >= last and not parked then
			parked = true
			posing:Disconnect()
			local body = bodyNow()
			if body and t < M.arrive then
				body.root.CFrame = CFrame.new(0, 3, 26.6) + offset
			end
		end
		RunService.PreRender:Wait()
	until elapsed() >= seconds

	view:Disconnect()
	posing:Disconnect()
	Sounds.stop(track)
	set:Destroy()
	wrench:Destroy()
	Cars.reset(from)
	-- The repaired elevator stands open on both floors from now on.
	Cars.setDoors(from, 0)
	if to then
		Cars.setDoors(to, 0)
	end

	return function(k: number)
		restoreLight(0.5 + 0.5 * k)
	end
end

return RepairRide
