--!nocheck
-- Two game servers share the same in-memory map and a controllable clock.
local now, serial = 0, 0
local records, calls = {}, {}
local beforeRetry, beforeReply, beforeRead
local reads,writes,warnings = 0,0,0
local failRead,failWrite,lostReply
local map = {}
function map:GetAsync(key)
	assert(key == "All")
	reads += 1
	if failRead then failRead = false; error("read outage") end
	local captured = records[key]
	if beforeRead then beforeRead(); beforeRead = nil end
	return captured
end
function map:UpdateAsync(key, transform, ttl)
	assert(key == "All" and ttl == 60)
	writes += 1
	if failWrite then failWrite = false; error("write outage") end
	transform(records[key])
	if beforeRetry then beforeRetry(); beforeRetry = nil end
	records[key] = transform(records[key])
	if lostReply then lostReply = false; error("reply lost") end
	if beforeReply then beforeReply(); beforeReply = nil end
	return records[key]
end
local function server(onSnapshot)
	local players = {GetPlayers=function() return {true} end}
	local warn = function() warnings += 1 end
	local services = {
		Players = players,
		ReplicatedStorage = {WaitForChild = function()
			return {Config={MatchSizes="../src/shared/Config/MatchSizes"}, Game={Matchmaking="../src/shared/Game/Matchmaking"}}
		end},
		HttpService = {GenerateGUID = function() serial += 1; return "token-" .. serial end},
		MemoryStoreService = {GetHashMap = function(_, key) assert(key == "VillageMatchV4/123"); return map end},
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
	local coordinator = queue.new(function(mode, group, users, id, deadline)
		table.insert(calls, {mode=mode, group=group, users=users, id=id, deadline=deadline})
	end, function(p, count, message) p.count,p.message = count,message end, function(members)
		for _, p in members do if p.invalid then return false end end
		return true
	end,onSnapshot)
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
	assert(call.deadline==38) -- committed at t=3, observed by the other host at t=7
	assert(call.mode == lane and #call.group == 2)
	assert(table.concat(call.users, ",") == "1,3,2,4")
	assert(call.group[1].UserId == call.users[i] and call.group[2].UserId == call.users[i+2])
end
poll(b,10)
assert(#records.All.batches == 0 and #calls == 2)

-- Cancellation after a committed write must not dispatch the surviving
-- local pair alone. It retries as a unit against another pair.
assert(a:joinGroup({one,two},lane,4) and a:joinGroup({five,six},lane,4))
beforeReply = function() a:leave(two) end
poll(a,13)
assert(#calls == 2)
poll(a,16)
assert(#records.All.waiting == 2)
assert(b:joinGroup({three,four},lane,4))
poll(b,17)
poll(a,19)
poll(b,20)
assert(#calls == 4 and calls[3].id == calls[4].id and calls[3].id ~= calls[1].id)
assert(table.concat(calls[3].users, ",") == "5,3,6,4")

-- Re-check both during UpdateAsync retries and after a successful reply.
assert(a:joinGroup({one,two},"Arena",2))
poll(b,22) -- acknowledge the previous Valley manifest on the shared record
beforeRetry = function() two.invalid = true end
poll(a,22)
assert(#calls == 4 and #records.All.batches == 0)
a:leave(two)
two.invalid = nil
assert(a:joinGroup({one,two},"Arena",2))
beforeReply = function() one.invalid = true end
poll(a,25)
assert(#calls == 4)
a:leave(one)
one.invalid = nil
poll(a,28)
assert(#records.All.batches == 0)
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
east:leave(extra)
poll(east,49)
local challenger, rival = left(8,"Red"), left(9,"Blue")
assert(west:join(challenger,lane,2) and west:join(rival,lane,2))
beforeRetry = function() rival.QueueSide = "Red" end
poll(west,50)
assert(#calls == 2 and #records.All.waiting == 1)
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
			local state = records.All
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
	local committed=records.All.batches[1].id
	poll(delayed,t+15)
	assert(#calls==1 and calls[1].id==committed and calls[1].deadline==t+35)
end
poll(delayed,t)
assert(#calls==1)
poll(delayed,t+18)
assert(#calls==1 and #records.All.batches==0)
print("PASS stalled queue poll recovers the same reservation exactly once")

-- Reading the shared summary must neither renew dead tickets nor consume
-- a player's queue position. A read failure hides data until recovery.
records, calls = {}, {}
local displays = {}
local watcher = server(function(snapshot) table.insert(displays,snapshot or false) end)
local source, make = server()
local guest = make(1200,"Blue")
local start = t+30
assert(source:join(guest,"SingleLane",4))
poll(source,start)
local readsBefore, writesBefore = reads,writes
for i=0,100 do poll(watcher,start+i*.01) end
assert(reads == readsBefore+1 and writes == writesBefore)
assert(#displays==1 and displays[1]["SingleLane/4"].blue==1)
failRead = true
poll(watcher,start+6)
assert(#displays==2 and displays[2]==false)
poll(watcher,start+9)
assert(#displays==3 and displays[3]["SingleLane/4"].blue==1)
poll(watcher,start+16)
assert(#displays==4 and displays[4]["SingleLane/4"].count==0)
assert(writes==writesBefore)

-- An outstanding sign read must neither stall a new search nor overwrite
-- its fresh counts with a late empty response.
records, calls, displays = {}, {}, {}
local quick, newcomer = server(function(snapshot) table.insert(displays,snapshot or false) end)
beforeRead = function()
	beforeRead=nil
	assert(quick:join(newcomer(601),"Any",0))
	poll(quick,start+17.1)
end
poll(quick,start+17)
assert(#displays==1 and displays[1]["Arena/2"].count==1 and records.All.waiting[1].user==601)

-- The first UpdateAsync fails before a write, the second loses a successful
-- commit. The next poll delivers the original manifest once and only once.
records, calls, displays = {}, {}, {}
local resilience, new = server(function(snapshot) table.insert(displays,snapshot or false) end)
local solo, rival = new(501),new(502)
assert(resilience:join(solo,"Any",0) and resilience:join(rival,"Arena",0))
failWrite = true
poll(resilience,start+20)
assert(not records.All and #calls==0 and solo.message and displays[1]==false)
lostReply = true
poll(resilience,start+23)
local original = assert(records.All.batches[1].id)
assert(#calls==0 and #displays==1)
poll(resilience,start+28)
assert(#calls==1 and calls[1].id==original and calls[1].mode=="Arena" and not solo.message)
poll(resilience,start+31)
assert(#calls==1 and #records.All.batches==0 and #records.All.waiting==0)
assert(warnings == 2)

-- Cancellation while a quick party's reservation is waiting for the other
-- host. Replacing the party must preserve the side of the surviving group.
records, calls = {}, {}
local top, makeTop = server()
local bottom, makeBottom = server()
local friends = {makeTop(1),makeTop(2),makeTop(3)}
local enemy = {makeBottom(4,"Red"),makeBottom(5,"Red"),makeBottom(6,"Red")}
assert(top:joinGroup(friends,"SingleLane",0))
assert(bottom:joinGroup(enemy,"SingleLane",6))
poll(top,start+40)
poll(bottom,start+41)
local abandoned = records.All.batches[1].id
top:leave(friends[2])
poll(top,start+43)
assert(#records.All.waiting==3 and #records.All.batches==0)
assert(top:joinGroup(friends,"Any",0))
poll(top,start+46)
poll(bottom,start+47)
poll(top,start+49)
assert(#calls==2 and calls[1].id==calls[2].id and calls[1].id~=abandoned)
for _, call in calls do
	assert(#call.group==3 and call.mode=="SingleLane" and table.concat(call.users,",")=="1,4,2,5,3,6")
end

-- A cancellation racing the final response is not a delivery receipt.
-- Notify the other village before its next read. It must retain the quick
-- request but may no longer send anyone to the invalidated destination.
records,calls = {},{}
local w, createW = server()
local e, createE = server()
local quitter, waiting = createW(501), createE(502)
assert(w:join(quitter,lane,2) and e:join(waiting,"Any",0))
poll(w,start+50)
poll(e,start+51)
beforeReply = function() w:leave(quitter) end
poll(w,start+53)
assert(records.All.batches[1].committed and #calls==0)
poll(w,start+55)
poll(e,start+56)
assert(#calls==0 and #records.All.batches==0 and records.All.waiting[1].user==502)
assert(e:join(createE(503),"Arena",2))
poll(e,start+59)
assert(#calls==1 and calls[1].mode=="Arena")

start += 10
-- Two hosts both read the same waiting user and attempt to claim that
-- user in different formats. Re-running one transform uses the winner.
records,calls = {},{}
local firstHub, firstUser = server()
local secondHub, secondUser = server()
local thirdHub, thirdUser = server()
assert(firstHub:join(firstUser(100),"Any",0))
assert(secondHub:join(secondUser(200),"Arena",2))
assert(thirdHub:join(thirdUser(300,"Red"),lane,2))
poll(firstHub,start+50)
beforeRetry = function()
	beforeRetry = nil
	poll(thirdHub,start+51)
end
poll(secondHub,start+51)
assert(#records.All.batches==1 and #records.All.waiting==1 and records.All.waiting[1].user==200)
poll(firstHub,start+53)
poll(thirdHub,start+54)
assert(#calls==2 and calls[1].id==calls[2].id and calls[1].mode==lane)
assert(table.concat(calls[1].users,",")=="100,300")

-- Sixty entrants across three independent coordinators. Each transform
-- executes twice. The first two villages own opposite Valley sides, the
-- third has only quick searches. No local village can fill every roster.
records, calls = {}, {}
local villages = {}
for i=1,3 do
	local hub, add = server()
	villages[i]=hub
	for j=1,20 do
		local id = if j <= 15 then (j-1)*4+i else ((i-1)*5+j-15)*4
		if id%4==1 then assert(hub:join(add(id,"Blue"),"SingleLane",4))
		elseif id%4==2 then assert(hub:join(add(id,"Red"),"SingleLane",4))
		elseif id%4==3 then assert(hub:join(add(id),"SingleLane",0))
		else assert(hub:join(add(id),"Any",0)) end
	end
end
for round=0,4 do
	for _, hub in villages do poll(hub,start+60+round*3) end
end
local seen, manifests, shared = {},{},false
for _, call in calls do
	local signature = call.mode..table.concat(call.users,",")
	assert(not manifests[call.id] or manifests[call.id]==signature)
	if manifests[call.id] then shared=true end
	manifests[call.id]=signature
	for _, p in call.group do
		local id = p.UserId
		assert(not seen[id] and table.find(call.users,id))
		if id%4 == 1 or id%4 == 2 then
			assert(call.mode=="SingleLane" and #call.users==4 and table.find(call.users,id)%2==id%2)
		end
		seen[id]=true
	end
end
assert(shared)
for id=1,60 do assert(seen[id]) end
assert(#records.All.waiting==0 and #records.All.batches==0)
print("PASS summaries, MemoryStore outage and lost commit, cancelled party, 60 exact + quick players on three servers")

-- Thirty simultaneous visitors in each village. Every five friends hold a
-- side, so the six 5v5 manifests all require both servers and a second poll.
records,calls={},{}
local function fullVillage(side,firstId)
	local queue, create=server()
	for i=0,5 do
		local party={}
		for j=1,5 do party[j]=create(firstId+5*i+j,side) end
		assert(queue:joinGroup(party,lane,10))
	end
	return queue
end
local red, blue=fullVillage("Red",0),fullVillage("Blue",30)
for i=0,4 do
	poll(red,2*i)
	poll(blue,2*i)
end
local assigned,signatures={},{}
assert(#calls==12 and #records.All.waiting==0 and #records.All.batches==0)
for _,call in calls do
	assert(call.mode==lane and #call.users==10 and #call.group==5)
	local signature=table.concat(call.users,",")
	assert(not signatures[call.id] or signatures[call.id]==signature)
	signatures[call.id]=signature
	for _,p in call.group do
		local id=p.UserId
		assert(not assigned[id] and table.find(call.users,id)%2==(if id<=30 then 0 else 1))
		assigned[id]=call.id
	end
end
for id=1,60 do assert(assigned[id] and assigned[id]==assigned[id-(id-1)%5]) end
print("PASS 30+30 entrants, 12 parties, six cross-village 5v5 matches, no extra leases")

-- One arrival per second, alternating villages, both polling every two
-- seconds. Waiting players cancel after 30 s, including a solo with no rival.
local formats={}
for _,mode in {lane,"Arena"} do
	for _,size in require("../src/shared/Config/MatchSizes").Options[mode] do
		table.insert(formats,{mode,size})
	end
end
local function flow(n,policy)
	records,calls={},{}
	local hubs,create={},{}
	for i=1,2 do hubs[i],create[i]=server() end
	local visitors,waits,cancelled={},{},{}
	local cursor,total,matched,cancels=0,0,0,0
	for tick=0,n+36 do
		now=tick
		if tick<n then
			local hub=tick%2+1
			local mode,size=table.unpack(formats[tick%#formats+1])
			local side=if mode==lane then (if tick<#formats then "Blue" else "Red") else nil
			if policy=="Quick" then mode,size,side="Any",0,nil end
			if policy=="Duel" then mode,size,side="Arena",2,nil end
			local p=create[hub](tick+1,side)
			visitors[tick+1]=p
			assert(hubs[hub]:join(p,mode,size))
		end
		local id=tick-29
		if visitors[id] and not waits[id] then
			hubs[(id-1)%2+1]:leave(visitors[id])
			cancelled[id]=true
			cancels+=1
		end
		if tick%2==0 then
			for _,hub in hubs do poll(hub,tick) end
			while cursor<#calls do
				cursor+=1
				local call=calls[cursor]
				for _,p in call.group do
					local uid=p.UserId
					assert(not waits[uid] and not cancelled[uid])
					local slot=assert(table.find(call.users,uid))
					if p.QueueSide then assert(call.mode==lane and slot%2==(if p.QueueSide=="Blue" then 1 else 0)) end
					waits[uid]=tick-uid+1
					total+=waits[uid]
					matched+=1
				end
			end
		end
	end
	assert(#records.All.waiting==0 and #records.All.batches==0)
	assert(matched+cancels==n and matched%2==0)
	if policy~="Exact" then assert(matched==n-n%2) end
	print("PASS flow",policy,n,matched,cancels,total)
end
print("flow columns: policy visitors matched cancelled total_wait_of_matched_s")
for n=1,10 do
	for _,policy in {"Exact","Duel","Quick"} do flow(n,policy) end
end
