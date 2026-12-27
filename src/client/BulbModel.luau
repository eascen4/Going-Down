-- Floor two's bulbs. A model is saved dark; the parts that change when it lights carry their lit look
-- as attributes. This blends between the two, and plays the small life inside some of the lit ones.
local Storage = game:GetService("ReplicatedStorage")
local Moves = require(Storage:WaitForChild("Shared"):WaitForChild("Moves"))
local recorded = require(script.Parent:WaitForChild("moves"):WaitForChild("BulbLoops"))
local models = Storage:WaitForChild("Bulbs")

type Look = {
	part: BasePart,
	dark: { color: Color3, material: Enum.Material, clear: number },
	lit: { color: Color3, material: Enum.Material, clear: number },
}
type Alive = { part: BasePart, offset: CFrame, track: Moves.Track, start: number, frames: number }
export type Bulb = { model: Model, seat: CFrame, looks: { Look }, alive: { Alive }, glow: number }

local BulbModel = {}
local FPS = recorded.fps

local loops: { [string]: { [string]: Moves.Track } } = {}
for name, loop in recorded.loops do
	loops[name] = {}
	for part, text in loop.tracks do
		loops[name][string.split(part, "_")[2]] = Moves.read(text, 7)
	end
end
local flicker = {
	glow = Moves.read(recorded.flicker.glow, 1),
	room = Moves.read(recorded.flicker.room, 1),
}

function BulbModel.place(row: { number }): CFrame
	return CFrame.new(row[1], row[2], row[3], row[4], row[5], row[6], row[7])
end

function BulbModel.wrap(name: string, model: Model): Bulb
	local seat = model:GetPivot()
	local looks: { Look }, alive: { Alive } = {}, {}
	for _, part in model:GetChildren() do
		local color = part:GetAttribute("LitColor")
		if part:IsA("BasePart") and typeof(color) == "Color3" then
			table.insert(looks, {
				part = part,
				dark = { color = part.Color, material = part.Material, clear = part.Transparency },
				lit = {
					color = color,
					material = (Enum.Material :: any)[part:GetAttribute("LitMaterial")],
					clear = part:GetAttribute("LitTransparency") :: number,
				},
			})
		end
		local track = loops[name] and loops[name][part.Name]
		if part:IsA("BasePart") and track then
			table.insert(alive, {
				part = part,
				offset = seat:ToObjectSpace(part.CFrame),
				track = track,
				start = recorded.loops[name].start,
				frames = recorded.loops[name].frames,
			})
		end
	end
	return { model = model, seat = seat, looks = looks, alive = alive, glow = 0 }
end

function BulbModel.make(name: string): Bulb
	return BulbModel.wrap(name, (models:WaitForChild(name) :: Model):Clone())
end

-- 0 is dark and 1 is lit. Things only a lit bulb shows come in at the first bit of light.
function BulbModel.glow(bulb: Bulb, glow: number)
	if glow == bulb.glow then
		return
	end
	bulb.glow = glow
	local share = math.clamp(glow, 0, 1)
	for _, look in bulb.looks do
		local dark, lit = look.dark, look.lit
		look.part.Color = dark.color:Lerp(lit.color, share)
		look.part.Material = if share > 0.02 then lit.material else dark.material
		look.part.Transparency = dark.clear + (lit.clear - dark.clear) * share
	end
	for _, item in bulb.model:GetDescendants() do
		if item:IsA("SpotLight") or item:IsA("Beam") then
			item.Enabled = share > 0.5
		end
	end
end

-- What moves inside a lit bulb, `t` seconds on the shared clock.
function BulbModel.live(bulb: Bulb, t: number)
	for _, item in bulb.alive do
		local frame = t * FPS % item.frames
		local row = if #item.track == item.frames
			then Moves.around(item.track, frame)
			else Moves.at(item.track, frame - item.start)
		item.part.CFrame = bulb.seat * BulbModel.place(row) * item.offset
	end
end

-- The Switchboard's lamp never holds still: its own glow, and its light on the room.
function BulbModel.flicker(t: number): (number, number)
	return Moves.around(flicker.glow, t * FPS)[1], Moves.around(flicker.room, t * FPS)[1]
end

return BulbModel
