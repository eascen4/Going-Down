-- The lost luggage: what the wrench hits, what bursts, what it pays and what the board sells.
local Balance = require("../src/shared/Balance")
local FloorThree = require("../src/shared/FloorThree")
local rules = Balance.floorThree

local failures = 0
local function test(name: string, check: () -> ())
	local ok, message = pcall(check)
	if not ok then
		failures += 1
		print(`FAIL {name}: {message}`)
	end
end

local Y = Balance.floors[3].arrive.y
local function rolling(): typeof(math.random)
	-- The same rolls every time, without repeating for longer than any test runs.
	local seed = 1
	return function(): number
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end :: any
end
local function new()
	return FloorThree.new(rules, rolling())
end
type Room = typeof(new())

local function ordinary(room: Room): FloorThree.Case
	for _, case in room.cases do
		if case.kind == "case" then
			return case
		end
	end
	error("no ordinary case")
end
local function trunkOf(room: Room): FloorThree.Case
	for _, case in room.cases do
		if case.kind == "trunk" then
			return case
		end
	end
	error("no trunk")
end
-- Leaves only this case, so nothing else is in the circle.
local function alone(room: Room, case: FloorThree.Case)
	for id in room.cases do
		if id ~= case.id then
			room.cases[id] = nil
		end
	end
end
-- One swing at a time, standing on the case. Returns the swings it took to burst.
local function burst(room: Room, case: FloorThree.Case): number
	for count = 1, 500 do
		assert(room:swing(case.x, Y, case.z), "nothing was hit")
		if not room.cases[case.id] then
			return count
		end
	end
	error("never burst")
end
local function setLevel(room: Room, key: string, level: number)
	while room:level(key) < level do
		room.keys = room:cost(key) :: number
		assert(room:buyAt(key, room:level(key), 0, Y, 0), "could not buy")
	end
	room.keys = 0
end

test("The room starts with cases to hit and one heavy trunk", function()
	local room = new()
	local cases, trunks = 0, 0
	for _, case in room.cases do
		cases += if case.kind == "case" or case.kind == "big" then 1 else 0
		trunks += if case.kind == "trunk" then 1 else 0
	end
	assert(cases == rules.startCases and trunks == 1, `{cases} cases, {trunks} trunks`)
	assert(room.keys == 0, "started with keys")
end)

test("An ordinary case takes five hits and pays two keys", function()
	local room = new()
	assert(burst(room, ordinary(room)) == 5, "wrong number of hits")
	assert(room.keys >= 2, "the keys were not paid")
end)

test("Harder swings need fewer hits, down to one", function()
	local last = math.huge
	for level = 1, 4 do
		local room = new()
		setLevel(room, "swing", level)
		local case = ordinary(room)
		alone(room, case)
		local hits = burst(room, case)
		assert(hits < last, `level {level} is no better`)
		last = hits
	end
	assert(last == 1, "the best swing doesn't burst a case in one hit")
end)

test("A swing hits everything in the circle and nothing outside it", function()
	local room = new()
	local reach = rules.circle
	local first = ordinary(room)
	alone(room, first)
	first.x, first.z = 0, 0
	local near = table.clone(first)
	near.id, near.x = 9001, reach - 0.1
	local far = table.clone(first)
	far.id, far.x = 9002, reach + rules.caseSize + 0.1
	room.cases[near.id], room.cases[far.id] = near, far
	local swing = assert(room:swing(0, Y, 0))
	assert(#swing.hits == 2, `hit {#swing.hits}`)
	assert(near.left < near.tough and far.left == far.tough, "hit the wrong ones")
	assert(not room:swing(0, 3, 0), "hit luggage from another floor")
end)

test("The wrench swings at a steady pace, and only when something is in reach", function()
	local room = new()
	local case = ordinary(room)
	alone(room, case)
	case.left, case.tough = 1000, 1000
	assert(not room:advance(5, { x = case.x + 20, y = Y, z = case.z }).swing, "hit thin air")
	local at = { x = case.x, y = Y, z = case.z }
	local swings = 0
	for _ = 1, 100 do
		swings += if room:advance(rules.swingSeconds / 10, at).swing then 1 else 0
	end
	assert(swings >= 9 and swings <= 11, `{swings} swings in ten`)
end)

test("Patience breaks the trunk slowly, and damage stays", function()
	local room = new()
	local trunk = trunkOf(room)
	alone(room, trunk)
	room:swing(trunk.x, Y, trunk.z)
	local left = trunk.left
	assert(left == trunk.tough - 1, "the weakest wrench does nothing to the trunk")
	room:advance(60, { x = trunk.x + 25, y = Y, z = trunk.z })
	assert(trunk.left == left, "the trunk healed")
	local seconds = (burst(room, trunk) + 1) * rules.swingSeconds
	assert(seconds >= 55 and seconds <= 120, `took {seconds} seconds`)
	assert(room.keys == rules.kinds.trunk.keys, "wrong payment")
end)

test("Trunks and golden cases only come after the first trunk bursts", function()
	local room = new()
	local function arrivals(seconds: number): { [string]: number }
		local seen: { [string]: number } = {}
		for _ = 1, seconds do
			for _, case in room:advance(1).arrived do
				seen[case.kind] = (seen[case.kind] or 0) + 1
				room.cases[case.id] = nil
			end
		end
		return seen
	end
	local before = arrivals(600)
	assert(before.case and not before.trunk and not before.golden, "came too early")
	burst(room, trunkOf(room))
	local after = arrivals(1200)
	assert(after.trunk and after.golden, "never came")
	assert(before.big and before.case > before.big * 2, "big cases are not the exception")
	assert(after.case > (after.golden :: number) * 5, "golden cases are not rare")
end)

test("A big case takes longer than an ordinary one and pays more for each hit", function()
	local small, big, trunk = rules.kinds.case, rules.kinds.big, rules.kinds.trunk
	assert(big.tough > small.tough * 2 and big.tough < trunk.tough / 2, "not in the middle")
	assert(big.keys / big.tough > small.keys / small.tough, "not worth stopping for")
	local room = new()
	local case = ordinary(room)
	case.kind, case.tough, case.left = "big", big.tough, big.tough
	alone(room, case)
	burst(room, case)
	assert(room.keys == big.keys, "wrong payment")
end)

test("More keys raises what every kind of luggage pays, in whole keys", function()
	for _, kind in { "case", "big", "golden", "trunk" } do
		local last = 0
		for level = 1, 4 do
			local room = new()
			setLevel(room, "swing", 4)
			setLevel(room, "worth", level)
			local case = ordinary(room)
			case.kind, case.left = kind :: FloorThree.Kind, 1
			alone(room, case)
			local paid = assert(room:swing(case.x, Y, case.z)).hits[1].keys :: number
			assert(paid == room.keys and paid % 1 == 0, `{kind} says {paid}, pays {room.keys}`)
			assert(paid > last, `{kind} level {level} is no better`)
			last = paid
		end
		assert(last == rules.kinds[kind].keys * 4, `{kind} ends at {last}`)
	end
end)

test("More luggage drops more cases at once, close enough for one swing", function()
	for level = 1, 4 do
		local room = new()
		table.clear(room.cases)
		setLevel(room, "luggage", level)
		local drop = room:advance(0.1).arrived
		assert(#drop == level, `{#drop} cases at level {level}`)
		room:advance(rules.slideSeconds + 1)
		for _, case in drop do
			local x, z = case.x - drop[1].x, case.z - drop[1].z
			assert(math.sqrt(x * x + z * z) <= rules.circle, "landed out of reach of the first")
		end
	end
end)

test("New cases slide in until the floor is full, then wait", function()
	local room = new()
	for _ = 1, 600 do
		room:advance(1)
	end
	local count = 0
	for _, case in room.cases do
		count += 1
		assert(FloorThree.inRoom(rules, case.x, Y, case.z), "landed outside the room")
	end
	assert(count == rules.limits[1] + 1, `{count} on the floor`)
	setLevel(room, "luggage", 4)
	for _ = 1, 600 do
		room:advance(1)
	end
	count = 0
	for _ in room.cases do
		count += 1
	end
	assert(count == rules.limits[4] + 1, "More luggage doesn't hold more")
end)

test("A case can't be hit while it is still sliding", function()
	local room = new()
	table.clear(room.cases)
	local case
	repeat
		case = room:advance(0.1).arrived[1]
	until case
	assert(not room:swing(case.x, Y, case.z), "hit in the air")
	room:advance(rules.slideSeconds)
	assert(room:swing(case.x, Y, case.z), "never landed")
end)

test("A case stays where it is until it bursts, and pays once", function()
	local room = new()
	setLevel(room, "swing", 4)
	local case = ordinary(room)
	alone(room, case)
	local swing = assert(room:swing(case.x, Y, case.z))
	assert(swing.hits[1].keys == rules.kinds.case.keys, "the burst doesn't say what it pays")
	assert(not room:swing(case.x, Y, case.z), "burst twice")
	assert(room.keys == rules.kinds.case.keys, "paid twice")
end)

test("The board works in the far corner, and luggage stays clear of the walls", function()
	local room = new()
	room.keys = 1000
	assert(room:buyAt("swing", 1, 22, Y, -33), "refused in the far corner")
	local floor, chute, inside = rules.floor, rules.chute, rules.room
	assert(floor.left + inside.halfX > 3 and inside.halfX - floor.right > 3, "too near a wall")
	assert(floor.back - inside.back > 4, "too near the gate")
	assert(math.abs(rules.chuteEnd.z - (chute.back + chute.front) / 2) < 0.01, "chute not clear")
	assert(rules.chuteEnd.x > chute.left, "cases may land on the chute")
	local stand = Balance.gate.stand
	assert(FloorThree.inRoom(rules, stand.x, stand.y, stand.z), "the scene ends outside the room")
	assert(math.abs(stand.z - inside.back) < rules.gateDistance, "the scene ends far from the gate")
end)

test("The board takes keys, from anywhere in the room", function()
	local room = new()
	local cost = room:cost("swing") :: number
	room.keys = cost
	assert(not room:buyAt("swing", 1, 0, -37, 0), "bought from floor two")
	assert(not room:buyAt("swing", 2, 0, Y, 0), "a stale click was charged")
	assert(not room:buyAt("nothing", 1, 0, Y, 0), "bought nonsense")
	assert(room:buyAt("swing", 1, 0, Y, 0) and room.keys == 0, "could not buy")
	assert(not room:buyAt("worth", 1, 0, Y, 0), "bought without keys")
	setLevel(room, "swing", 4)
	assert(room:cost("swing") == nil, "sells past the end")
end)

-- Pacing: a player who walks to the nearest case and buys the cheapest upgrade.
local function play(speed: number): { [string]: number }
	local room = FloorThree.new(rules, math.random)
	local x, z, t = 0, 12, 0
	local times: { [string]: number } = {}
	while t < 1200 and not times.saved do
		t += 0.05
		local best: FloorThree.Case?, gap = nil, math.huge
		for _, case in room.cases do
			local away = math.sqrt((case.x - x) ^ 2 + (case.z - z) ^ 2)
			if case.kind == "trunk" and room:level("swing") < 3 then
				away += 100
			elseif case.kind == "trunk" or case.kind == "golden" then
				away -= 12
			end
			if away < gap then
				best, gap = case, away
			end
		end
		if best then
			local dx, dz = best.x - x, best.z - z
			local away = math.sqrt(dx * dx + dz * dz)
			if away > rules.circle * 0.8 then
				x += dx / away * speed * 0.05
				z += dz / away * speed * 0.05
			end
		end
		local swing = room:advance(0.05, { x = x, y = Y, z = z }).swing
		for _, hit in if swing then swing.hits else {} do
			if hit.kind == "trunk" and hit.keys then
				times.trunk = times.trunk or t
			end
		end
		local cheapest: string?, price = nil, math.huge
		for _, upgrade in rules.upgrades do
			local cost = room:cost(upgrade.key)
			if cost and cost < price then
				cheapest, price = upgrade.key, cost
			end
		end
		if cheapest and room.keys >= price then
			room:buyAt(cheapest, room:level(cheapest), x, Y, z)
			times.first = times.first or t
		elseif not cheapest then
			times.all = times.all or t
			if room.keys >= rules.gateCost then
				times.saved = t
			end
		end
	end
	return times
end

test("The floor takes about ten minutes, with a first upgrade in the first minute", function()
	for _, speed in { 11, 6 } do
		local sum: { [string]: number } = { first = 0, trunk = 0, all = 0, saved = 0 }
		for _ = 1, 5 do
			local times = play(speed)
			for key in sum do
				sum[key] += (times[key] or 1200) / 5
			end
		end
		local text = ""
		for _, key in { "first", "trunk", "all", "saved" } do
			text ..= ` {key} {math.floor(sum[key] / 60)}:{string.format("%02d", sum[key] % 60)}`
		end
		print(`floor three at speed {speed}:{text}`)
		assert(sum.first < 60, "the first upgrade is late")
		assert(sum.trunk > 120 and sum.trunk < 300, "the trunk is off its beat")
		assert(sum.saved > 480 and sum.saved < 720, "the floor is too short or too long")
	end
end)

assert(failures == 0, `{failures} failed`)
