--!strict
local Match = require("../src/shared/Game/Matchmaking")
local Sizes = require("../src/shared/Config/MatchSizes")
local Rules = require("../src/shared/Game/VillageQueue")
type Request = Match.Request
local serial = 0
local function uuid(): string
	serial += 1
	return string.format("6d76c02e-1971-42bf-ab28-%012d", serial)
end
local function ticket(id: number, mode: string?, size: number?, side: Match.Side?, n: number?): Request
	local users, sides = {} :: {number}, {} :: {[number]: Match.Side}
	for i = id, id + (n or 1) - 1 do
		table.insert(users, i)
		if side then sides[i] = side end
	end
	return {mode = mode or "Any", size = size or 0, users = users, sides = sides, token = uuid()}
end
local function run(active: {Request}, state: Match.State?, t: number?, removed: {[string]: Match.Removal}?): Match.State
	return Match.reduce(state, t or 0, active, removed or {}, uuid)
end

assert(Rules.validSearch("Any", 0, 8) and not Rules.validSearch("Any", 0, 9))
assert(Rules.validSearch("Arena", 0, 8) and not Rules.validSearch("Arena", 0, 9))
assert(Rules.validSearch("SingleLane", 0, 5) and not Rules.validSearch("SingleLane", 0, 6))
assert(not Rules.validSearch("Classic", 0, 1) and not Rules.validSearch("Any", 2, 1))
assert(not Rules.validSearch("Any", 0, 0) and not Rules.validSearch("Any", 0, 0/0))
assert(not Match.valid(ticket(1, "Any", 0, "Blue", 6)))
local invalid = ticket(1, "SingleLane", 0, nil, 2)
invalid.sides = {[1] = "Red", [2] = "Blue"}
assert(not Match.valid(invalid))

local counts = {1,2,3,4,5,6,8,10,20,30,60}
for _, n in counts do
	local burst: {Request} = {}
	for i = 1, n do table.insert(burst, ticket(i)) end
	local result = run(burst)
	local seen: {[number]: boolean} = {}
	assert(#result.waiting == n % 2)
	for _, batch in result.batches do
		assert(batch.committed and Sizes.valid(batch.mode, #batch.seats))
		if n == 2 then assert(batch.mode == "Arena" and #batch.seats == 2) end
		if n == 4 then assert(batch.mode == "SingleLane" and #batch.seats == 4) end
		for _, seat in batch.seats do
			assert(not seen[seat.user])
			seen[seat.user] = true
		end
	end
	for i = 1, n - n % 2 do assert(seen[i]) end
	if n % 2 == 1 then assert(result.waiting[1].user == n) end
end

-- Each of the nine exact queues can take the same kind of flexible
-- request. The two servers must resolve the same match and same ordering.
for mode, sizes in Sizes.Options do
	for _, size in sizes do
		local fixed: {Request} = {}
		for i = 1, size - 1 do
			table.insert(fixed, ticket(i, mode, size, if mode == "Arena" then nil elseif i % 2 == 1 then "Red" else "Blue"))
		end
		local base = run(fixed)
		local key = mode .. "/" .. size
		local view = Match.snapshot(base, 0)[key]
		assert(view.count == size - 1)
		if mode == "SingleLane" then assert(view.red == size / 2 and view.blue == size / 2 - 1) end
		local quick = ticket(size)
		local pending = run({quick}, base, 1)
		assert(#pending.waiting == 0 and #pending.batches == 1 and not pending.batches[1].committed)
		local reserved = pending.batches[1]
		assert(reserved.mode == mode and #reserved.seats == size)
		if mode == "SingleLane" then assert(reserved.seats[size-1].user == size) end
		local duplicate = run({ticket(size, "Arena", 2)}, pending, 1)
		assert(#duplicate.waiting == 0 and #duplicate.batches == 1)
		local confirm = run(fixed, duplicate, 2)
		assert(confirm.batches[1].committed and confirm.batches[1].id == reserved.id)
		local delivery = run({quick}, confirm, 3)
		assert(#delivery.batches == 1 and delivery.batches[1].id == reserved.id)
		assert(Match.snapshot(delivery, 3)[key].count == 0)
		local cancel = run({}, pending, 2, {[quick.token] = "Cancel"})
		assert(#cancel.waiting == size - 1 and #cancel.batches == 0)
		-- A disappeared host cannot authorize a dispatch. Its seats
		-- expire and the surviving quick request can use a different mode.
		local back = run({quick}, pending, Match.Timing.Lease)
		assert(#back.batches == 0 and #back.waiting == 1 and back.waiting[1].mode == "Any")
		local other = if mode == "Arena" then "SingleLane" else "Arena"
		local replacement = run({quick,ticket(-1,other)}, back, Match.Timing.Lease + 1)
		assert(replacement.batches[1].mode == other and replacement.batches[1].id ~= reserved.id)
	end
end

-- One flexible ticket, one sign, even if it could play every format.
local alone = run({ticket(1)})
local visible = 0
for key, row in Match.snapshot(alone, 0) do
	visible += row.count
	if row.count == 1 then assert(key == "Arena/2") end
end
assert(visible == 1)
for _, row in Match.snapshot(alone, Match.Timing.Lease) do assert(row.count == 0) end

-- A restricted request cannot satisfy an incompatible filter or side.
local locked = run({ticket(1,"Arena"), ticket(2,"SingleLane")})
assert(#locked.waiting == 2 and #locked.batches == 0)
local rivals: {Request} = {}
for i = 1, 60 do table.insert(rivals, ticket(i,"SingleLane",4,"Blue")) end
local blocked = run(rivals)
local row = Match.snapshot(blocked, 0)["SingleLane/4"]
assert(row.count == 2 and row.red == 0 and row.blue == 2)
assert(#blocked.waiting == 60 and #blocked.batches == 0)
local removed: {[string]: Match.Removal} = {}
for _, r in rivals do removed[r.token] = "Cancel" end
assert(#run({},blocked,1,removed).waiting == 0)

-- A near-full explicit group takes the final solo over a new duel, even
-- when that solo entered first. Visible near-full candidates win on fill.
local active = {ticket(1), ticket(2)}
for i = 3, 11 do table.insert(active, ticket(i,"SingleLane",10)) end
local full = run(active)
assert(#full.batches == 1 and full.batches[1].mode == "SingleLane" and #full.batches[1].seats == 10)
assert(#full.waiting == 1 and full.waiting[1].user == 2)
local mixed = run({ticket(1,"Arena",4), ticket(2,"SingleLane",4,"Red"), ticket(3)})
local snapshot = Match.snapshot(mixed, 0)
assert(snapshot["Arena/2"].count == 1 and snapshot["SingleLane/4"].red == 1 and snapshot["Arena/4"].count == 1)
local oldWins = run({ticket(1,"SingleLane",2,"Red"), ticket(2,"Arena",2), ticket(3)})
assert(oldWins.batches[1].mode == "SingleLane" and oldWins.waiting[1].user == 2)

local sharedOldest = run({ticket(3),ticket(1,"SingleLane",2,"Red"),ticket(2,"Arena",2)})
assert(sharedOldest.batches[1].mode == "SingleLane" and sharedOldest.waiting[1].user == 2)

-- Quick friends stay on one side. Three cannot join a 2v2. A group of
-- eight may play FFA, never an oversized team. No player is split off.
local restricted = run({ticket(1,"SingleLane",0,nil,3), ticket(4,"SingleLane",4,"Blue")})
assert(#restricted.batches == 0 and #restricted.waiting == 4)
local withParty = run({ticket(10,"SingleLane",0,nil,3)}, restricted, 1)
local sides = withParty.batches[1].seats
assert(#sides == 6 and #withParty.waiting == 1 and withParty.waiting[1].user == 4)
for i = 1, 6, 2 do assert(sides[i].user <= 3 and sides[i+1].user >= 10) end
local large = run({ticket(1,"Any",0,nil,8)})
assert(large.batches[1].mode == "Arena" and #large.batches[1].seats == 8)

-- Bound storage under maximum two-player fragmentation. This estimates
-- JSON bytes for generated ASCII-only keys, UUIDs, flags and numbers;
-- leave ample room for platform-specific number formatting.
local function bytes(value: any): number
	if type(value) ~= "table" then return #tostring(value) + (if type(value) == "string" then 2 else 0) end
	local length = 2
	for key, child in value do
		length += bytes(child) + 1
		if type(key) == "string" then length += #key + 3 end
	end
	return length
end
local dense: {Request} = {}
for i = 1, 128 do
	table.insert(dense, ticket(1000000000000 + i,"SingleLane",2,if i%2 == 0 then "Blue" else "Red"))
end
local packed = run(dense,nil,1800000000.123456)
assert(#packed.batches == 64 and bytes(packed) < 31 * 1024)
local oneSide, otherSide = {} :: {Request}, {} :: {Request}
-- Build a same-side backlog below the headroom threshold and fill it
-- from another host. Pending reservations also include confirmation flags.
for i, r in dense do table.insert(if i%2 == 0 then oneSide else otherSide, r) end
local awaiting = run(otherSide, run(oneSide,nil,1800000000.123456),1800000001.123456)
assert(#awaiting.batches == 64 and not awaiting.batches[1].committed and bytes(awaiting) < 31 * 1024)
print("PASS QuickMatchmaking | 11 populations, 9 mixed formats, strict filters, parties, duplicate users, crash, cancellation, snapshot | 128-seat JSON estimate committed/pending", bytes(packed),bytes(awaiting))
