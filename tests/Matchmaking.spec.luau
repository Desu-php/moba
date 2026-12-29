--!strict
local Queue = require("../src/shared/Game/Matchmaking")
local Sizes = require("../src/shared/Config/MatchSizes")
type Request = Queue.Request
local serial = 0
local function allocate(): string
	serial += 1
	return "match-" .. serial
end
local function request(id: number, suffix: string?): Request
	return {user = id, token = "s" .. id .. (suffix or "")}
end
local function step(state: Queue.State?, n: number, now: number, active: {Request}, removed: {[string]: boolean}?): Queue.State
	return Queue.reduce(state, n, now, active, removed or {}, allocate)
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
			state = step(state, size, 3, {}, {[player.token] = true})
		end
		assert(#state.batches == 0 and #state.waiting == 0)
	end
end

local a, b, c = request(1), request(2), request(3)
local first = step(nil, 2, 0, {a})
local pair = step(first, 2, 1, {b})
local original = pair.batches[1].id
local cancel = step(pair, 2, 2, {}, {[b.token] = true})
assert(#cancel.batches == 0 and cancel.waiting[1].user == 1)
local replaced = step(cancel, 2, 3, {c})
assert(replaced.batches[1].id ~= original and not replaced.batches[1].committed)
assert(step(replaced, 2, 4, {a}).batches[1].committed)
assert(pair.batches[1].id == original and #pair.batches[1].seats == 2) -- no mutation if UpdateAsync retries
local duplicate = step(first, 2, 1, {request(1, "new")})
assert(#duplicate.waiting == 1 and #duplicate.batches == 0)
local again = step(first, 2, 1, {request(1, "new")}, {[a.token] = true})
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
local received: {[string]: boolean} = {}
local overflow: {Request} = {}
for i, player in surge do
	if i <= 120 then received[player.token] = true else table.insert(overflow, player) end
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
print("PASS Matchmaking (9 pools, multi-server, cancellations, leases, delivery, contention)")
