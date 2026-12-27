-- Floor three's cases: whole, broken open, and in pieces. The models are saved in ReplicatedStorage,
-- each standing on its own place with its front towards +Z. They move as lists of parts, all at once.
local Storage = game:GetService("ReplicatedStorage")
local whole, gaping, pieces =
	Storage:WaitForChild("Luggage"),
	Storage:WaitForChild("LuggageHurt"),
	Storage:WaitForChild("LuggagePieces")

type Item = {
	part: BasePart,
	-- Where it sits, from the case or, for a piece, from the piece's own middle.
	offset: CFrame,
	size: Vector3,
	piece: string,
	middle: Vector3,
}
export type Case = { model: Model, items: { Item }, stretch: Vector3 }

local CaseModel = {}

local function copy(folder: Instance, look: string): Case
	local model = (folder:WaitForChild(look) :: Model):Clone()
	local items: { Item } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local saved = part:GetAttribute("Middle")
			local middle = if typeof(saved) == "Vector3" then saved else Vector3.zero
			table.insert(items, {
				part = part,
				offset = part.CFrame - middle,
				size = part.Size,
				piece = part.Name,
				middle = middle,
			})
		end
	end
	return { model = model, items = items, stretch = Vector3.one }
end

function CaseModel.whole(look: string): Case
	return copy(whole, look)
end
function CaseModel.gaping(look: string): Case
	return copy(gaping, look)
end
function CaseModel.pieces(look: string): Case
	return copy(pieces, look)
end

local moving: { BasePart }, places: { CFrame } = {}, {}

-- Puts the case, or one of its pieces, somewhere, `stretch` times as wide, high and deep.
function CaseModel.put(case: Case, at: CFrame, stretch: Vector3, piece: string?)
	local resized = piece ~= nil or not stretch:FuzzyEq(case.stretch, 0.002)
	if resized and not piece then
		case.stretch = stretch
	end
	for _, item in case.items do
		if not piece or item.piece == piece then
			if resized then
				item.part.Size = item.size * stretch
			end
			local offset = item.offset
			table.insert(moving, item.part)
			table.insert(places, at * (offset.Rotation + offset.Position * stretch))
		end
	end
end

-- Moves everything that was put since the last time.
function CaseModel.flush()
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(places)
	end
end

return CaseModel
