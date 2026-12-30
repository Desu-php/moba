--!nocheck
-- Two game servers share the same in-memory map and a controllable clock.
local now, serial = 0, 0
local records, calls = {}, {}
local beforeRetry, beforeReply
local map = {}
function map:UpdateAsync(key, transform, ttl)
	assert(ttl == 60)
	transform(records[key])
	if beforeRetry then beforeRetry(); beforeRetry = nil end
	records[key] = transform(records[key])
	if beforeReply then beforeReply(); beforeReply = nil end
	return records[key]
end
local function server()
	local players = {}
	local services = {
		Players = players,
		ReplicatedStorage = {WaitForChild = function()
			return {Config={MatchSizes="../src/shared/Config/MatchSizes"}, Game={Matchmaking="../src/shared/Game/Matchmaking"}}
		end},
		HttpService = {GenerateGUID = function() serial += 1; return "token-" .. serial end},
		MemoryStoreService = {GetHashMap = function(_, key) assert(key == "VillageMatchV3/123"); return map end},
		RunService = {IsStudio = function() return false end},
	}
	local game = {PlaceId = 123, GetService = function(_, name) return services[name] end}
	local workspace = {GetServerTimeNow = function() return now end}
	local task = {spawn = function(fn, ...) fn(...) end}
	local queue = (function()
		-- MODULE CrossServerQueue
	end)()
	local function player(id, side)
		return {Parent = players, UserId = id, QueueSide = side, GetAttribute = function(self, key) return self[key] end}
	end
	local coordinator = queue.new(function(mode, group, users, id)
		table.insert(calls, {mode=mode, group=group, users=users, id=id})
	end, function(p, count) p.count = count end, function(members)
		for _, p in members do if p.invalid then return false end end
		return true
	end)
	return coordinator, player
end
local a, first = server()
local b, second = server()
local one, two, three, four = first(1), first(2), second(3), second(4)
local five, six = first(5), first(6)
local function poll(queue, t) now = t; queue:step(now) end
local lane = "SingleLane"
assert(not a:joinGroup({},lane,4) and not a:joinGroup({one,one},lane,4))
assert(not a:joinGroup({one,three},lane,4) and not a:joinGroup({one,two,five},lane,2))
assert(a:joinGroup({one,two},lane,4) and b:joinGroup({three,four},lane,4))
poll(a,0)
assert(a:joinGroup({two,one},lane,4)) -- idempotent even if GetPlayers changed order
poll(b,1)
assert(#calls == 0 and one.count == 2 and two.count == 2)
poll(a,3)
assert(#calls == 1 and one.count == 4 and two.count == 4)
poll(a,6) -- ack receipt before the other server reads its reservation
poll(b,7)
assert(#calls == 2 and calls[1].id == calls[2].id)
for i, call in calls do
	assert(call.mode == lane and #call.group == 2)
	assert(table.concat(call.users, ",") == "1,3,2,4")
	assert(call.group[1].UserId == call.users[i] and call.group[2].UserId == call.users[i+2])
end
poll(b,10)
assert(#records["SingleLane/4"].batches == 0 and #calls == 2)

-- Cancellation after a committed write must not dispatch the surviving
-- local pair alone. It retries as a unit against another pair.
assert(a:joinGroup({one,two},lane,4) and a:joinGroup({five,six},lane,4))
beforeReply = function() a:leave(two) end
poll(a,13)
assert(#calls == 2)
poll(a,16)
assert(#records["SingleLane/4"].waiting == 2)
assert(b:joinGroup({three,four},lane,4))
poll(b,17)
poll(a,19)
poll(b,20)
assert(#calls == 4 and calls[3].id == calls[4].id and calls[3].id ~= calls[1].id)
assert(table.concat(calls[3].users, ",") == "5,3,6,4")

-- Re-check both during UpdateAsync retries and after a successful reply.
assert(a:joinGroup({one,two},"Arena",2))
beforeRetry = function() two.invalid = true end
poll(a,22)
assert(#calls == 4 and #records["Arena/2"].batches == 0)
a:leave(two)
two.invalid = nil
assert(a:joinGroup({one,two},"Arena",2))
beforeReply = function() one.invalid = true end
poll(a,25)
assert(#calls == 4)
a:leave(one)
one.invalid = nil
poll(a,28)
assert(#records["Arena/2"].batches == 0)
assert(a:join(one,"Arena",2) and a:join(two,"Arena",2))
poll(a,31)
assert(#calls == 5 and #calls[5].group == 2 and calls[5].mode == "Arena")

records, calls = {}, {}
local west, left = server()
local east, right = server()
local r1, r2, r3 = left(1,"Red"), left(2,"Red"), left(3,"Red")
local b1, b2, b3 = right(4,"Blue"), right(5,"Blue"), right(6,"Blue")
assert(not west:joinGroup({r1,r2,r3}, lane, 4))
assert(not west:join(left(99,"invalid"), lane, 6))
assert(west:joinGroup({r1,r2},lane,6) and west:join(r3,lane,6))
poll(west,40)
local extra = right(7,"Red")
assert(east:join(extra,lane,6))
poll(east,41)
assert(#calls == 0 and extra.count == 3)
assert(east:joinGroup({b1,b2},lane,6) and east:join(b3,lane,6))
assert(west:joinGroup({r2,r1},lane,6))
poll(east,44)
poll(west,45)
poll(east,47)
assert(#calls == 2 and calls[1].id == calls[2].id and extra.count == 1)
for _, call in calls do
	assert(table.concat(call.users, ",") == "4,1,5,2,6,3")
	assert(#call.group == 3)
end

-- A change during UpdateAsync invalidates the previous token. Never commit
-- Red/Red as a duel, even when a player changed pads during a retry.
local challenger, rival = left(8,"Red"), left(9,"Blue")
assert(west:join(challenger,lane,2) and west:join(rival,lane,2))
beforeRetry = function() rival.QueueSide = "Red" end
poll(west,50)
assert(#calls == 2 and #records["SingleLane/2"].waiting == 1)
assert(west:join(rival,lane,2))
poll(west,53)
assert(#calls == 2 and challenger.count == 1 and rival.count == 1)
challenger.QueueSide = "Blue"
assert(west:join(challenger,lane,2))
poll(west,56)
assert(#calls == 3 and table.concat(calls[3].users, ",") == "8,9")

-- Explicit mixed parties get a single lease even if their player order
-- changes. Each village sees the same alternating roster.
local p, q = left(10,"Red"), left(11,"Blue")
local x, y = right(12,"Red"), right(13,"Blue")
assert(west:joinGroup({p,q},lane,4) and east:joinGroup({x,y},lane,4))
poll(west,59)
assert(west:joinGroup({q,p},lane,4))
poll(east,60)
poll(west,62)
poll(east,64)
assert(#calls == 5 and calls[4].id == calls[5].id)
assert(table.concat(calls[4].users, ",") == "11,10,13,12")
assert(table.concat(calls[5].users, ",") == "11,10,13,12")
print("PASS CrossServerQueue (two villages, selected sides, full manifest, membership changes, cancellation, retries)")

-- The same two coordinators and map survive repeat searches, including
-- acknowledgement cleanup. Simulated time advances past poll jitter.
records, calls = {}, {}
local redServer, redPlayer = server()
local blueServer, bluePlayer = server()
local previous, started = nil, os.clock()
local t = 100
for _ = 1, 3 do
	for _, mode in {"SingleLane", "Arena"} do
		for _, size in require("../src/shared/Config/MatchSizes").Options[mode] do
			local red, blue = {}, {}
			for i = 1, size / 2 do
				red[i] = redPlayer(i*2, if mode == lane then "Red" else nil)
				blue[i] = bluePlayer(i*2-1, if mode == lane then "Blue" else nil)
			end
			assert(redServer:joinGroup(red, mode, size))
			assert(blueServer:joinGroup(blue, mode, size))
			poll(redServer, t)
			poll(blueServer, t+1)
			assert(#calls == 0, "dispatch before confirmation")
			poll(redServer, t+3)
			poll(blueServer, t+4)
			assert(#calls == 2 and calls[1].id == calls[2].id and calls[1].id ~= previous)
			previous = calls[1].id
			local seen = {}
			for _, call in calls do
				assert(call.mode == mode and #call.users == size and #call.group == size / 2)
				assert(table.concat(call.users, ",") == table.concat(calls[1].users, ","))
				for _, p in call.group do
					assert(not seen[p.UserId] and table.find(call.users, p.UserId))
					seen[p.UserId] = true
				end
			end
			for i, uid in calls[1].users do
				assert(seen[uid] and (mode ~= lane or uid % 2 == i % 2))
			end
			poll(redServer, t+6)
			poll(blueServer, t+7)
			local state = records[mode.."/"..size]
			assert(#state.waiting == 0 and #state.batches == 0 and #calls == 2)
			table.clear(calls)
			t += 10
		end
	end
end
print("PASS two-village matrix | 3 x 9 reservations, retries and cleanup, simulated seconds", t-100,
	"CLI ms", (os.clock()-started)*1000)

-- First request has committed but its response is held beyond the lease.
-- Polling must recover that exact manifest, then ignore the stale success.
local delayed, makePlayer = server()
local firstParty={makePlayer(810),makePlayer(820)}
assert(delayed:joinGroup(firstParty,"Arena",2))
beforeReply = function()
	beforeReply = nil
	poll(delayed,t+14)
	assert(#calls==0)
	local committed=records["Arena/2"].batches[1].id
	poll(delayed,t+15)
	assert(#calls==1 and calls[1].id==committed)
end
poll(delayed,t)
assert(#calls==1)
poll(delayed,t+18)
assert(#calls==1 and #records["Arena/2"].batches==0)
print("PASS stalled queue poll recovers the same reservation exactly once")
