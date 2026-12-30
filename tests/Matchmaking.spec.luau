--!strict
local Queue = require("../src/shared/Game/Matchmaking")
local Roster = require("../src/shared/Game/MatchRoster")
local Sizes = require("../src/shared/Config/MatchSizes")
type Request = {users: {number}, token: string, sides: {[number]: Queue.Side}?}
local serial = 0
local function allocate(): string
	serial += 1
	return "match-" .. serial
end
local function request(id: number, suffix: string?): Request
	return {users = {id}, token = "s" .. id .. (suffix or "")}
end
local function step(state: Queue.State?, n: number, now: number, active: {Request}, removed: {[string]: Queue.Removal}?, mode: string?): Queue.State
	local requests: {Queue.Request} = {}
	for i, r in active do
		requests[i] = {mode = mode or "SingleLane", size = n, users = r.users, token = r.token, sides = r.sides}
	end
	return Queue.reduce(state, now, requests, removed or {}, allocate)
end

assert(not Sizes.valid("Classic", 2) and not Sizes.valid("Arena", 10))
assert(not Sizes.valid("SingleLane", 3) and not Sizes.valid("Arena", 0))
for mode, options in Sizes.Options do
	for _, size in options do
		assert(Sizes.valid(mode, size))
		local players: {Request} = {}
		for i = 1, size do table.insert(players, request(-i)) end
		-- Studio uses the same reducer and one local snapshot.
		local ready = step(nil, size, 0, players)
		assert(#ready.batches == 1 and ready.batches[1].committed and #ready.waiting == 0)
		local state: Queue.State = {waiting = {}, batches = {}}
		for i, player in players do
			-- Each participant is in a separate server.
			state = step(state, size, 1, {player})
			if i < size then assert(#state.batches == 0 and #state.waiting == i) end
		end
		local id = state.batches[1].id
		assert(not state.batches[1].committed)
		for i = 1, size - 1 do
			state = step(state, size, 2, {players[i]})
			assert(state.batches[1].id == id)
			if i < size - 1 then assert(not state.batches[1].committed) end
		end
		assert(state.batches[1].committed)
		for _, player in players do
			-- Acknowledging delivery must not shorten the manifest for later servers.
			assert(state.batches[1].id == id and #state.batches[1].seats == size)
			for i, seat in state.batches[1].seats do assert(seat.user == -i) end
			state = step(state, size, 3, {}, {[player.token] = "Ack"})
		end
		assert(#state.batches == 0 and #state.waiting == 0)
	end
end

local a, b, c = request(1), request(2), request(3)
local first = step(nil, 2, 0, {a})
local pair = step(first, 2, 1, {b})
local original = pair.batches[1].id
local cancel = step(pair, 2, 2, {}, {[b.token] = "Cancel"})
assert(#cancel.batches == 0 and cancel.waiting[1].user == 1)
local replaced = step(cancel, 2, 3, {c})
assert(replaced.batches[1].id ~= original and not replaced.batches[1].committed)
assert(step(replaced, 2, 4, {a}).batches[1].committed)
assert(pair.batches[1].id == original and #pair.batches[1].seats == 2) -- no mutation if UpdateAsync retries
local duplicate = step(first, 2, 1, {request(1, "new")})
assert(#duplicate.waiting == 1 and #duplicate.batches == 0)
local again = step(first, 2, 1, {request(1, "new")}, {[a.token] = "Cancel"})
assert(again.waiting[1].token == "s1new")
local stale = step(pair, 2, 9, {a})
assert(not stale.batches[1].committed) -- unresponsive peer cannot confirm
local expired = step(stale, 2, 17, {a})
assert(#expired.batches == 0 and expired.waiting[1].user == 1)
local confirmed = step(pair, 2, 3, {a})
local retried = step(confirmed, 2, 4, {a})
assert(#retried.batches == 1 and retried.batches[1].id == original)
assert(#step(retried, 2, 44, {}).batches == 0)
local surge: {Request} = {}
for i = 1, 200 do table.insert(surge, request(i)) end
local bounded = step(nil, 10, 1, surge)
assert(#bounded.batches == 12 and #bounded.waiting == 8)
local used: {[number]: boolean} = {}
for _, batch in bounded.batches do
	assert(#batch.seats == 10 and batch.committed)
	for _, seat in batch.seats do
		assert(not used[seat.user])
		used[seat.user] = true
	end
end
-- The next poll retries every local token not delivered, including all
-- players whose first attempt was outside the record's memory budget.
local received: {[string]: Queue.Removal} = {}
local overflow: {Request} = {}
for i, player in surge do
	if i <= 120 then received[player.token] = "Ack" else table.insert(overflow, player) end
end
local retry = step(bounded, 10, 3, overflow, received)
assert(#retry.batches == 8 and #retry.waiting == 0)
for _, batch in retry.batches do
	assert(batch.committed)
	for _, seat in batch.seats do
		assert(not used[seat.user])
		used[seat.user] = true
	end
end
for i = 1, 200 do assert(used[i]) end

local function party(...: number): Request
	local users = {...}
	return {users = users, token = "p" .. table.concat(users, "-")}
end

local function together(seats: {Queue.Seat}, members: Request, sameTeam: boolean)
	local side: number? = nil
	local count = 0
	for index, seat in seats do
		if seat.token ~= members.token then continue end
		assert(table.find(members.users, seat.user))
		if sameTeam and side ~= nil then assert(side == index % 2) end
		side = index % 2
		count += 1
	end
	assert(count == #members.users)
end

local duo, opponents, third = party(10,11), party(20,21), party(30,31)
-- Three people ahead of the duo. Do not take its first member as the
-- fourth player. A compatible solo completes that match instead.
local queued = step(nil, 4, 0, {a,b,c,duo,request(4),opponents})
assert(#queued.batches == 2 and #queued.waiting == 0)
together(queued.batches[2].seats, duo, true)
together(queued.batches[2].seats, opponents, true)
local trio = party(5,6,7)
local bypassed = step(nil, 4, 0, {trio,duo,opponents})
assert(#bypassed.batches == 1 and #bypassed.waiting == 3)
together(bypassed.waiting, trio, false)
local complete = step(bypassed, 4, 1, {trio,a})
assert(#complete.batches == 2 and #complete.waiting == 0)
together(complete.batches[2].seats, trio, false)
together(step(nil, 2, 0, {duo}).batches[1].seats, duo, false)

-- 3x3 needs two solos to play alongside two pairs. On Arena the same
-- six players can immediately start a free-for-all.
local friends = {duo,opponents,third}
local incompatible = step(nil, 6, 0, friends)
assert(#incompatible.batches == 0 and #incompatible.waiting == 6)
local balanced = step(incompatible, 6, 1, {duo,opponents,third,a,b})
assert(#balanced.batches == 1 and #balanced.waiting == 2)
together(balanced.batches[1].seats, duo, true)
together(balanced.batches[1].seats, opponents, true)
together(balanced.waiting, third, false)
local arena = step(nil, 6, 0, friends, {}, "Arena")
assert(#arena.batches == 1 and arena.batches[1].committed)
for _, p in friends do together(arena.batches[1].seats, p, false) end

-- One token per party across two servers. Cancellation, lease expiry,
-- re-reservation and delivery leave no orphan seats.
local localPair = step(nil, 4, 0, {duo})
local pending = step(localPair, 4, 1, {opponents})
assert(not pending.batches[1].committed)
local abandoned = step(pending, 4, 2, {}, {[duo.token] = "Cancel"})
local stalePair = step(pending, 4, 15, {opponents})
for _, state in {abandoned,stalePair} do
	assert(#state.batches == 0 and #state.waiting == 2)
	together(state.waiting, opponents, false)
end
local committed = step(pending, 4, 2, {duo})
local delivered = step(committed, 4, 3, {opponents}, {[duo.token] = "Ack"})
assert(delivered.batches[1].committed and delivered.batches[1].id == pending.batches[1].id)
together(delivered.batches[1].seats, duo, true)
together(delivered.batches[1].seats, opponents, true)
assert(#step(delivered, 4, 4, {}, {[opponents.token] = "Ack"}).batches == 0)
assert(not pending.batches[1].committed)

-- A conflicting stale seat, a duplicate, an over-size party or a full
-- MemoryStore record cannot silently turn a group request into a solo.
local conflict = step(nil, 4, 0, {request(11),duo,party(3,3),party(4,5,6,7,8)})
assert(#conflict.batches == 0 and #conflict.waiting == 1 and conflict.waiting[1].user == 11)
local crowd: {Request} = {}
for i = 1,127 do table.insert(crowd, request(i)) end
table.insert(crowd, party(128,129))
local limited = step(nil, 10, 0, crowd)
assert(#limited.batches == 12 and #limited.waiting == 7)
for _, seat in limited.waiting do assert(seat.user <= 127) end
local pairsOnly: {Request} = {}
for i = 1, 128, 2 do table.insert(pairsOnly, party(i,i+1)) end
local jammed = step(nil, 6, 0, pairsOnly)
assert(#jammed.batches == 0 and #jammed.waiting % 2 == 0 and #jammed.waiting <= 122)
local opened = step(jammed, 6, 1, {request(129),request(130)})
assert(#opened.batches == 1)
together(opened.batches[1].seats, pairsOnly[1], true)
together(opened.batches[1].seats, pairsOnly[2], true)

-- Red arrives first, including one surplus player. Choosing Blue or Red on
-- another server always wins over arrival order, through to the real draft.
local function choose(id: number, side: Queue.Side): Request
	local player = request(id)
	player.sides = {[id] = side}
	return player
end
for _, size in Sizes.Options.SingleLane do
	local side = size / 2
	local red, blue = {} :: {Request}, {} :: {Request}
	for i = 1, side do
		table.insert(red, choose(i, "Red"))
		table.insert(blue, choose(-i, "Blue"))
	end
	table.insert(red, choose(99, "Red"))
	local waiting = step(nil, size, 0, red)
	assert(#waiting.batches == 0)
	for _, seat in waiting.waiting do assert(seat.filled == side) end
	local proposed = step(waiting, size, 1, blue)
	assert(#proposed.batches == 1 and not proposed.batches[1].committed)
	local locked = step(proposed, size, 2, red)
	assert(locked.batches[1].committed and #locked.waiting == 1 and locked.waiting[1].user == 99)
	local roster = Roster.new({"Blue","Red"})
	for _, seat in locked.batches[1].seats do
		local expected = if seat.user < 0 then "Blue" else "Red"
		assert(seat.side == expected and Roster.join(roster, seat.user) == expected)
	end
	assert(Roster.ready(roster, side))
end

-- One party can explicitly play on opposite sides. Cancelling another
-- party's pair leaves both friends in the queue with their choices intact.
local function duoOn(id: number, firstSide: Queue.Side, secondSide: Queue.Side): Request
	local members = party(id, id + 1)
	members.sides = {[id] = firstSide, [id + 1] = secondSide}
	return members
end
local split = duoOn(10,"Red","Blue")
local other = duoOn(20,"Blue","Red")
local proposed = step(step(nil, 4, 0, {split}), 4, 1, {other})
local back = step(proposed, 4, 2, {}, {[other.token] = "Cancel"})
assert(#back.batches == 0 and #back.waiting == 2)
local reformed = step(back, 4, 3, {split,choose(22, "Red"),choose(23, "Blue")})
local seats = reformed.batches[1].seats
assert(seats[1].user == 11 and seats[2].user == 10 and seats[3].user == 23 and seats[4].user == 22)
assert(reformed.batches[1].committed and reformed.batches[1].id ~= proposed.batches[1].id)
local sameSide = duoOn(40,"Blue","Blue")
local invalid = step(nil, 2, 0, {sameSide})
assert(#invalid.waiting == 0 and #invalid.batches == 0)
local ffa = step(nil, 2, 0, {sameSide}, {}, "Arena")
assert(ffa.batches[1].committed and not ffa.batches[1].seats[1].side)

-- A pair of allies cannot play with one Blue and one Red in 2v2.
-- Progress is counted separately for each compatible group.
local blocked = step(nil, 4, 0, {sameSide,split,choose(42,"Red")})
assert(#blocked.batches == 0)
for _, seat in blocked.waiting do assert(seat.filled == 3) end
local unblocked = step(blocked, 4, 1, {choose(43, "Red")})
assert(#unblocked.batches == 1 and #unblocked.waiting == 2)
together(unblocked.batches[1].seats, sameSide, true)
together(unblocked.waiting, split, false)

-- A red player at the back of a full record must survive eviction of
-- surplus blue players, even when their parties have the same size.
local imbalance: {Request} = {}
for i = 1,127 do table.insert(imbalance, choose(i, "Blue")) end
table.insert(imbalance, choose(128, "Red"))
local saturated = step(nil, 10, 0, imbalance)
assert(#saturated.batches == 0 and #saturated.waiting <= 118 and saturated.waiting[#saturated.waiting].user == 128)
for _, seat in saturated.waiting do assert(seat.filled == 6) end
local finish = step(saturated, 10, 1, {choose(129,"Red"), choose(130,"Red"), choose(131,"Red"), choose(132,"Red")})
assert(#finish.batches == 1 and finish.batches[1].seats[2].user == 128)

-- A diverse set of parties larger than one whole side cannot fit together.
-- Preserve capacity for the first complementary party to appear.
local largeParties: {Request} = {}
local uid = 0
for count = 6, 9 do
	for blue = count - 5, 5 do
		local users: {number}, sides: {[number]: Queue.Side} = {}, {}
		for index = 1, count do
			uid += 1
			users[index] = uid
			sides[uid] = if index <= blue then "Blue" else "Red"
		end
		table.insert(largeParties, {users = users, token = "large-" .. uid, sides = sides})
	end
end
for i = 1, 4 do
	local members = party(uid+1, uid+2, uid+3, uid+4, uid+5, uid+6)
	local sides: {[number]: Queue.Side} = {[uid+6] = "Red"}
	for j = 1, i do sides[uid+j] = "Blue" end
	members.sides = sides
	table.insert(largeParties, members)
	uid += 6
end
local overflowed = step(nil, 10, 0, largeParties)
assert(#overflowed.batches == 0 and #overflowed.waiting <= 118)
print("PASS Matchmaking (9 formats, 1v1-5v5 selected draft sides, mixed parties, cancellation, leases, contention)")
