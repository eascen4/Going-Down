local Format = {}

-- 12500 becomes 12,500.
function Format.number(value: number): string
	local digits = tostring(math.floor(value + 0.5))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (grouped:gsub("^,", ""))
end

return Format
