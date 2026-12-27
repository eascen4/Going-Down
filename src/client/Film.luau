-- Unpresses a filmed cutscene and turns its numbers into places. src/shared/Shot.luau does the rest.
local EncodingService = game:GetService("EncodingService")
local Storage = game:GetService("ReplicatedStorage")
local Shot = require(Storage:WaitForChild("Shared"):WaitForChild("Shot"))

local Film = {}

function Film.load(film: Shot.Film): (number) -> Shot.Row
	local pressed = EncodingService:Base64Decode(buffer.fromstring(film.data))
	return Shot.read(
		film,
		EncodingService:DecompressBuffer(pressed, Enum.CompressionAlgorithm.Zstd)
	)
end

-- The place and turn a film keeps under a name.
function Film.place(row: Shot.Row, name: string): CFrame
	local at, turn = row[name], row[name .. "Turn"]
	return CFrame.new(at[1], at[2], at[3], turn[1], turn[2], turn[3], turn[4])
end

return Film
