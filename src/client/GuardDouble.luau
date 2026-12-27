-- A copy of a character that a scene can move and pose: the player's double, or somebody saved in the place.
local rig = require(script.Parent:WaitForChild("Rig"))

export type Double = {
	model: Model,
	root: BasePart,
	-- How high the root stands above the floor.
	ground: number,
	bend: (string, number, number, number, number?) -> (),
	-- One of the character's own animations, such as "walk".
	track: (string) -> AnimationTrack?,
}
local GuardDouble = {}

function GuardDouble.new(character: Model, parent: Instance): Double?
	character.Archivable = true
	local model = character:Clone()
	model.Name = "Double"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return nil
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
	model.Parent = parent

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function track(kind: string): AnimationTrack?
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
	local idle = track("idle")
	if idle then
		idle.Priority = Enum.AnimationPriority.Idle
		idle:Play(0)
	end
	return {
		model = model,
		root = root,
		ground = if humanoid.RigType == Enum.HumanoidRigType.R15
			then humanoid.HipHeight + root.Size.Y / 2
			else 3,
		bend = rig(model),
		track = track,
	}
end

return GuardDouble
