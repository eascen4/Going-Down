-- Puts the gate scene's broom and key into the place, once. Run it in Edit, in the window with the room:
-- paste it into Studio's Command Bar, or run it over the Studio connection. Then save the place.
-- It makes ReplicatedStorage.SceneProps, which Gate.client.luau clones from. Running it again replaces
-- that folder and touches nothing else.
local BROOM, KEY, KEY_SIZE, HINGE = 111074586352732, 110441213974893, 0.95, 0.8
local InsertService = game:GetService("InsertService")
local Storage = game:GetService("ReplicatedStorage")
local hex = Color3.fromHex
local wood, fabric, metal = Enum.Material.Wood, Enum.Material.Fabric, Enum.Material.Metal

-- Color, material, reflectance, and whether it turns with the handle.
local looks: { [string]: { any } } = {
	Block = { hex("78746c"), wood, 0 },
	BlockWorn = { hex("9a9384"), wood, 0 },
	Bristles = { hex("aaa084"), fabric, 0 },
	BristleTips = { hex("5f584a"), fabric, 0 },
	Bracket = { hex("4d5251"), metal, 0.05 },
	Screws = { hex("8b8f8c"), metal, 0.05 },
	Ferrule = { hex("5b605e"), metal, 0.05, true },
	Handle = { hex("96928a"), wood, 0, true },
	HandleWorn = { hex("6b5f50"), wood, 0, true },
	Tape = { hex("b9ae90"), fabric, 0, true },
	Loop = { hex("4a4238"), fabric, 0, true },
	Key = { hex("d6a048"), metal, 0.1 },
	KeyDark = { hex("6e4c1c"), metal, 0.1 },
}

-- A model whose pivot is the point the film moves it by. Meshes arrive turned half a circle.
local function take(
	name: string,
	from: Instance,
	size: number,
	pivot: number,
	handle: boolean?
): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, part in from:GetDescendants() do
		local look = looks[part.Name]
		if part:IsA("MeshPart") and look and (handle == nil or (look[4] == true) == handle) then
			local copy = part:Clone()
			copy.Color, copy.Material, copy.Reflectance = look[1], look[2], look[3]
			copy.Anchored = true
			copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false
			copy.Size *= size
			local at = CFrame.Angles(0, math.pi, 0) * part.CFrame
			copy.CFrame = CFrame.new(at.Position * size - Vector3.new(0, pivot, 0)) * at.Rotation
			copy.Parent = model
		end
	end
	model.WorldPivot = CFrame.identity
	return model
end

local broom, key = InsertService:LoadAsset(BROOM), InsertService:LoadAsset(KEY)
local props = Instance.new("Folder")
props.Name = "SceneProps"
take("BroomHead", broom, 1, 0, false).Parent = props
take("BroomHandle", broom, 1, HINGE, true).Parent = props
take("Key", key, KEY_SIZE, 0).Parent = props
local count = 0
for _, item in props:GetDescendants() do
	count += if item:IsA("MeshPart") then 1 else 0
end
assert(count == 13, `Expected 13 pieces, found {count}`)
local old = Storage:FindFirstChild("SceneProps")
if old then
	old:Destroy()
end
props.Parent = Storage
return "SceneProps is in ReplicatedStorage"
