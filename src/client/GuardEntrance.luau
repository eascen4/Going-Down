-- The Night Guard's entrance, animated in Blender: the hotel's elevator in the dark, a double of the
-- player who walks out of it, and the light of every shot. The fight's script moves the camera and him.
local RunService = game:GetService("RunService")
local GuardShot = require(script.Parent:WaitForChild("GuardShot"))
local rig = require(script.Parent:WaitForChild("Rig"))
local shot = require(script.Parent:WaitForChild("EntranceShot"))

export type Moment = {
	frame: GuardShot.Frame,
	camera: CFrame,
	view: number,
	-- How far the arena, the giant clock and the storeys of doors are lit.
	power: number,
	clock: number,
	storeys: number,
	-- 1 while the picture is black.
	black: number,
	-- Whether the double stands in for the player, and whether the fight's own light may be on them.
	double: boolean,
	last: boolean,
}
local GuardEntrance = {}

-- In Blender he faces the player's way; in the arena the giant clock is on the other side.
local ABOUT = CFrame.Angles(0, math.pi, 0)
local WARM, AMBER, COOL =
	Color3.new(1, 0.6, 0.27), Color3.new(1, 0.56, 0.2), Color3.new(0.8, 0.88, 1)
-- The elevator as saved on floor one, moved so its doors are where Blender had them.
local ELEVATOR = Vector3.new(0, 0, 31.77)
-- How far from the middle each door stands when open, and how far it slides.
local OPEN, SLIDE = 5.45, 3.25
-- The light inside it. Other scenes dim floor one's elevator, so its copy can't tell how bright it was.
local LAMP = 0.65
-- Where his eyes come to rest.
local EYES = Vector3.new(0, 13.8, -64)

function GuardEntrance.new(parent: Instance, center: Vector3)
	local at = GuardShot.new(shot)
	local marks = shot.marks
	local function starts(index: number): number
		return if index == 0 then 0 else (shot.cuts[index] + 1) / shot.fps
	end

	-- The elevator, and a piece of floor in front of it as high as the arena's.
	local set = Instance.new("Folder")
	set.Name = "Entrance"
	local elevator = (workspace:WaitForChild("FloorOne"):WaitForChild("Elevator") :: Model):Clone()
	local lamps: { Light } = {}
	local doors: { { model: Model, open: CFrame, side: number } } = {}
	elevator:PivotTo(elevator:GetPivot() + center + ELEVATOR)
	for name, side in { DoorLeft = 1, DoorRight = -1 } :: { [string]: number } do
		local model = elevator:WaitForChild(name) :: Model
		-- Floor one's own doors may be anywhere on their way.
		local pivot = model:GetPivot()
		local open = pivot + Vector3.new(center.X - OPEN * side - pivot.X, 0, 0)
		table.insert(doors, { model = model, open = open, side = side })
	end
	for _, item in elevator:GetDescendants() do
		if item:IsA("Light") then
			-- Only the inside is lit, so nothing is left once the doors shut.
			if item.Name == "CarLight" then
				table.insert(lamps, item)
			else
				item.Brightness = 0
			end
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			if item.Name == "LampGlow" then
				item.Color = Color3.new()
			end
		elseif item:IsA("ProximityPrompt") then
			item.Enabled = false
		end
	end
	elevator.Parent = set
	local landing = Instance.new("Part")
	landing.Name = "Landing"
	landing.Size = Vector3.new(40, 1, 13)
	landing.Position = center + Vector3.new(0, -0.53, 45.5)
	landing.Anchored = true
	landing.CanCollide, landing.CanTouch, landing.CanQuery = false, false, false
	landing.Color, landing.Material = Color3.fromRGB(44, 52, 58), Enum.Material.Slate
	landing.Parent = set

	local function spot(color: Color3, angle: number, range: number, shadows: boolean): SpotLight
		local place = Instance.new("Attachment")
		place.Name = "EntranceLight"
		place.Parent = workspace.Terrain
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color, light.Angle, light.Range, light.Shadows = color, angle, range, shadows
		light.Brightness = 0
		light.Parent = place
		return light
	end
	local function aim(light: SpotLight, from: Vector3, to: Vector3)
		local place = light.Parent :: Attachment
		place.WorldCFrame = CFrame.lookAt(center + from, center + to)
	end
	-- Out of the elevator, so the doors cut it into a strip and the player's shadow lies in it.
	local strip = spot(WARM, 82, 90, true)
	aim(strip, Vector3.new(0, 7.4, 59.4), Vector3.new(0, 2, 36))
	local face = spot(Color3.new(0.75, 0.82, 1), 56, 14, false)
	-- The giant clock's light on the floor, which throws his shadow.
	local sun = spot(AMBER, 62, 120, true)
	aim(sun, Vector3.new(-10, 30, -34), Vector3.new(1.5, 0, 26))
	-- The pale light on his face, from the side and from the front, and from far away in the last shot.
	local side, front = spot(COOL, 38, 22, false), spot(COOL, 40, 26, false)
	aim(side, EYES + Vector3.new(-5.5, 1.5, 8), EYES - Vector3.yAxis * 0.1)
	aim(front, EYES + Vector3.new(3, -1.5, 13), EYES - Vector3.yAxis)
	local far = spot(COOL, 16, 40, false)
	aim(far, EYES + Vector3.new(-7, -1, 22), EYES - Vector3.yAxis * 0.6)
	local lights = { strip, face, sun, side, front, far }

	-- The player's double, and how they and the player hold their heads.
	local double: Model? = nil
	local ground = 3
	local walk: AnimationTrack? = nil
	local bends: { (string, number, number, number, number?) -> () } = {}
	local headTurn, headUp, playing = 0, 0, false

	local function clear()
		if double then
			double:Destroy()
		end
		double, walk = nil, nil
		table.clear(bends)
	end
	local function track(animator: Animator, character: Model, kind: string): AnimationTrack?
		local script = character:FindFirstChild("Animate")
		local group = script and script:FindFirstChild(kind)
		local animation = group and group:FindFirstChildOfClass("Animation")
		if not animation or animation.AnimationId == "" then
			return nil
		end
		local found = animator:LoadAnimation(animation)
		found.Looped = true
		return found
	end
	local function copy(character: Model)
		clear()
		character.Archivable = true
		local model = character:Clone()
		model.Name = "Double"
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root then
			return
		end
		for _, item in model:GetDescendants() do
			if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("BillboardGui") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.LocalTransparencyModifier = 0
				item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			elseif item:IsA("Decal") then
				item.LocalTransparencyModifier = 0
			end
		end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.EvaluateStateMachine = false
		root.Anchored = true
		ground = if humanoid.RigType == Enum.HumanoidRigType.R15
			then humanoid.HipHeight + root.Size.Y / 2
			else 3
		model.Parent = set
		double = model
		bends = { rig(model), rig(character) }
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		local idle = track(animator, character, "idle")
		if idle then
			idle.Priority = Enum.AnimationPriority.Idle
			idle:Play(0)
		end
		walk = track(animator, character, "walk")
		if walk then
			walk.Priority = Enum.AnimationPriority.Movement
			walk:Play(0, 0.01, 0)
		end
	end
	RunService.PreSimulation:Connect(function()
		if playing then
			for _, bend in bends do
				-- The shoulders come along a little.
				bend("Waist", 0, headTurn * 0.25, 0)
				bend("Neck", headUp, headTurn * 0.75, 0)
			end
		end
	end)

	local entrance = { marks = marks }
	-- Where the camera ends up, for a player who skips the rest.
	entrance.ending = CFrame.new(center) * ABOUT * at(math.huge).places.camera

	function entrance.start(character: Model)
		copy(character)
	end
	function entrance.show(t: number): Moment
		playing = true
		local frame = at(t)
		local n = frame.numbers
		local index = 0
		while index < #shot.cuts and t >= starts(index + 1) do
			index += 1
		end
		-- The first three shots are at the elevator. It is gone when the light comes back.
		local outside = index <= 2
		set.Parent = if outside then parent else nil
		headTurn, headUp = n.headTurn, n.headUp
		if outside then
			for _, door in doors do
				door.model:PivotTo(door.open + Vector3.new(SLIDE * door.side * (1 - n.open), 0, 0))
			end
			for _, lamp in lamps do
				lamp.Brightness = LAMP * n.elevatorLight
			end
			local root = double and double.PrimaryPart
			if root then
				root.CFrame = CFrame.new(center + Vector3.new(0, ground, n.away))
			end
			if walk then
				walk:AdjustWeight(math.max(0.01, math.min(1, n.speed / 1.5)), 0)
				walk:AdjustSpeed(n.speed / 6.4)
			end
		end
		strip.Brightness = if outside
			then n.elevatorLight * (if index == 2 then 11 elseif index == 1 then 5 else 1.8)
			else 0
		face.Brightness = if index == 1 then 1.2 else 0
		aim(face, Vector3.new(1.2, 4.6, n.away - 8), Vector3.new(0, 4.3, n.away))
		sun.Brightness = if index == 4 then 5 * n.clockLight else 0
		side.Brightness = if index == 5 then 1.1 * n.faceLight else 0
		front.Brightness = if index == 5 then 0.7 * n.faceLight else 0
		far.Brightness = if index == 6 then 1.8 * n.faceLight else 0
		return {
			frame = frame,
			camera = CFrame.new(center) * ABOUT * frame.places.camera,
			view = n.view,
			power = if index == 6 then 0.5 + 0.5 * n.wallLight else 0,
			clock = n.clockLight,
			storeys = 6 * n.wallLight,
			black = if index == 3 then 1 else 1 - math.clamp(t / 0.4, 0, 1),
			double = outside,
			last = index == 6,
		}
	end
	-- Says whether it was playing.
	function entrance.stop(): boolean
		if not playing then
			return false
		end
		playing = false
		set.Parent = nil
		for _, light in lights do
			light.Brightness = 0
		end
		clear()
		return true
	end
	return entrance
end

return GuardEntrance
