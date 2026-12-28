-- The token's picture: a blue-green brass disc with an arrow down.
local Kit = require(script.Parent:WaitForChild("Kit"))
local rgb = Color3.fromRGB

local Token = {}

function Token.draw(parent: Instance, position: UDim2, size: number): Frame
	local disc = Kit.box(parent, rgb(47, 156, 134), position, UDim2.fromOffset(size, size))
	disc.Name = "Token"
	Kit.round(disc, UDim.new(0.5, 0))
	Kit.outline(disc, rgb(15, 59, 52), size * 0.07)
	local ring =
		Kit.box(disc, Color3.new(), UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.68, 0.68))
	ring.BackgroundTransparency = 1
	Kit.round(ring, UDim.new(0.5, 0))
	Kit.outline(ring, rgb(201, 240, 226), size * 0.05)
	local function bar(x: number, y: number, w: number, h: number, turn: number)
		local part = Kit.box(disc, rgb(240, 255, 248), UDim2.fromScale(x, y), UDim2.fromScale(w, h))
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Rotation = turn
	end
	bar(0.5, 0.46, 0.09, 0.36, 0)
	bar(0.42, 0.58, 0.09, 0.26, -45)
	bar(0.58, 0.58, 0.09, 0.26, 45)
	return disc
end

return Token
