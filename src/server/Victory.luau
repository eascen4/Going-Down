-- Between the Night Guard's fight and the rest of the game. Main fills these in.
local Victory = {}

-- The clock struck: the win is paid and saved, and the new run is ready behind the ending. False when
-- there was nothing to win, as in a test start without badges; then the fight simply starts again.
function Victory.beaten(_player: Player): boolean
	return false
end

-- The ending is over, or was skipped: up to the lobby.
function Victory.over(_player: Player) end

return Victory
