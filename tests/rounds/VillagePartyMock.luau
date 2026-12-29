--!nocheck
-- Independent live-server instances. Only the clock and Roblox services are fake.
local now, serial = 100, 0
local workspace = {GetServerTimeNow=function() return now end}
local views, routes, writes = {}, {}, 0
local function resume(thread)
	local ok, message = coroutine.resume(thread)
	assert(ok, message)
end
local task = {spawn=function(fn) resume(coroutine.create(fn)) end}
local function module(game)
-- MODULE VillageParty
end
local function village(job, private, owner)
	local room = {JobId=job, PlaceId=1234, PrivateServerId=private or "", PrivateServerOwnerId=owner or 0}
	local players = {MaxPlayers=10, list={}}
	function players:GetPlayers() return table.clone(self.list) end
	room.Players = players
	function room:GetService(key) return assert(self[key], key) end
	room.RunService = {IsStudio=function() return false end}
	room.HttpService = {GenerateGUID=function() serial+=1; return "hub-"..serial end}
	local function request(name)
		if room.failure == name then error(name.." unavailable") end
		if room.pause == name then
			room.pending = coroutine.running()
			coroutine.yield()
		end
	end
	room.SocialService = {GetPartyAsync=function(_, id)
		local result = assert(views[id])
		request("social")
		return result
	end}
	local map = {}
	function map:UpdateAsync(id, change, ttl)
		request("memory")
		local old = routes[id]
		local value = change(if old and old.expires > now then old.data else nil)
		if value then
			routes[id] = {data=value, expires=now+ttl}
			writes += 1
		end
		return value
	end
	room.MemoryStoreService = {GetHashMap=function() return map end}
	room.party = module(room)
	function room:add(id, partyId)
		local player = {UserId=id, PartyId=partyId or "", Parent=players, InVillage=true,
			GetAttribute=function(self,key) return self[key] end}
		table.insert(players.list,player)
		return player
	end
	function room:poll(id) return self.party.update(players:GetPlayers(), now)[id] end
	return room
end
local function view(id, ...)
	local data = {}
	for _, room in {...} do
		for _, p in room.Players.list do
			if p.PartyId == id then
				table.insert(data,{UserId=p.UserId, PlaceId=room.PlaceId, JobId=room.JobId, PrivateServerId=room.PrivateServerId})
			end
		end
	end
	views[id] = data
end

-- Split arrivals must converge before either half can be matched.
local a, b = village("A"), village("B")
local first, second = a:add(1,"duo"), b:add(2,"duo")
view("duo",a,b)
local left, right = a:poll("duo"), b:poll("duo")
assert(not left.ready and not right.ready and left.target == "A" and right.target == left.target)
assert(not a.party.valid("duo",{first}) and not b.party.valid("duo",{second}))
table.clear(b.Players.list)
assert(not b:poll("duo"))
second = a:add(2,"duo")
view("duo",a)
assert(a:poll("duo").ready and a.party.valid("duo",{second,first}) and not a.party.valid("duo",{first}))
second.PartyId = "other"
assert(not a.party.valid("duo",{first,second}))
view("duo",a)
view("other",a)
assert(a:poll("other").ready and a.party.valid("other",{second}))
assert(a.party.valid("duo",{first}) and not a.party.valid("duo",{second}))
print("PASS split arrivals, co-location, order-independent membership, party changes")

-- A server which can fit one more player cannot accept two missing members.
local tight, open, third = village("tight"), village("open"), village("third")
tight:add(10,"trio")
for i=1,8 do tight:add(300+i) end
open:add(11,"trio")
third:add(12,"trio")
view("trio",tight,open,third)
assert(not tight:poll("trio").target)
assert(open:poll("trio").target == open.JobId)
assert(third:poll("trio").target == open.JobId)
now += 4
assert(tight:poll("trio").target == open.JobId)
print("PASS three villages choose one public server with room for the entire party")

-- Two full servers race to allocate a fallback. Complete their pending atomic
-- transforms one at a time, as MemoryStore does when the same key is updated.
local x, y = village("X"), village("Y")
x:add(30,"full")
y:add(40,"full")
for i=1,9 do x:add(100+i); y:add(200+i) end
view("full",x,y)
x.pause, y.pause = "memory","memory"
local one, two = x:poll("full"), y:poll("full")
assert(one.busy and two.busy)
x.pause, y.pause = nil,nil
resume(y.pending)
assert(not two.target and not two.ready)
resume(x.pending)
assert(one.reserved and one.target and not one.ready)
now += 4
assert(y:poll("full").reserved and two.target == one.target and not two.ready)
local hub = village("fallback",one.target)
hub:add(30,"full")
table.remove(x.Players.list,1)
view("full",hub,y)
assert(hub:poll("full").target == one.target)
hub:add(40,"full")
table.remove(y.Players.list,1)
view("full",hub)
assert(hub:poll("full").ready and hub.party.valid("full",hub.Players.list))
print("PASS concurrent full villages, one reserved fallback and staggered arrivals")

-- A private fight is not a destination even when another member is in it.
local fight, public = village("battle-job","battle-id"), village("public")
fight:add(50,"playing").InVillage = false
public:add(51,"playing")
view("playing",fight,public)
assert(not fight:poll("playing"))
local spectator = public:poll("playing")
assert(not spectator.ready and spectator.target ~= fight.JobId and spectator.target ~= fight.PrivateServerId)
local vip = village("VIP","private",50)
vip:add(52,"playing")
view("playing",fight,public,vip)
local guest = vip:poll("playing")
assert(not guest.ready and not guest.target)
print("PASS private match excluded, VIP guests stay put")

-- A failed read must invalidate readiness and never silently admit one member.
local r, s = village("R"), village("S")
local p = r:add(61,"retry")
view("retry",r)
assert(r:poll("retry").ready)
p.QueueStatus, r.failure = "Searching","social"
local retry = r:poll("retry")
assert(not retry.ready and retry.message and not r.party.valid("retry",{p}))
s:add(62,"retry")
view("retry",r,s)
now += 4
r.failure = "memory"
assert(not r:poll("retry").target and not retry.ready and not retry.busy)
r.failure = nil
now += 4
assert(r:poll("retry").target == r.JobId)
print("PASS service failures block search until refreshed")

-- Stale, duplicate or incomplete views must not generate destinations.
local partial = village("partial")
partial:add(80,"bad")
partial:add(81,"bad")
local before = writes
view("bad",partial)
local data = views.bad
views.bad = {data[1]}
assert(not partial:poll("bad").ready)
for _, bad in {data[1], {UserId=82, PlaceId=1234, JobId=""}, {UserId=82, PlaceId=99, JobId="other"}} do
	now += 4
	views.bad = {data[1],data[2],bad}
	local group = partial:poll("bad")
	assert(not group.ready and not group.target and writes == before)
end
print("PASS incomplete, duplicate, in-transit and wrong-place party views")

-- Late service responses cannot mutate a replacement group with the same ID.
for _, service in {"social","memory"} do
	local old, remote = village("old"), village("remote")
	local id = "paused-"..service
	local user = old:add(71,id)
	remote:add(72,id)
	view(id,old,remote)
	old.pause = service
	assert(old:poll(id).busy)
	old.party.clear()
	old.pause = nil
	view(id,old)
	local fresh = old:poll(id)
	local before = writes
	resume(old.pending)
	assert(writes == before and old:poll(id) == fresh and fresh.ready and not fresh.target)
	assert(old.party.valid(id,{user}))
	now += 13
	assert(not old.party.valid(id,{user}))
end
print("PASS stale SocialService and MemoryStore replies ignored after clear, cached membership expires")

-- Exercise the live VillageService adapter as well as the route election.
-- Simulate a user with a valid reconnect offer on the non-hosting server.
local function adapter(game)
	local transitions, returns, deferred = {}, {}, {}
	local function signal() return {Connect=function(self,fn) self.callback=fn end} end
	local function attrib(object)
		object.SetAttribute = function(self,key,value) self[key]=value end
		object.GetAttribute = function(self,key) return self[key] end
		return object
	end
	game.GameId=456
	game.Players.PlayerRemoving=signal()
	game.PhysicsService={}
	local shared = {Config={VillageLobby={PollInterval=.1,arrival=function(i) return i end},MatchSizes={}},Game={VillageQueue={}}}
	game.ReplicatedStorage = {WaitForChild=function() return shared end}
	local script = {Parent={
		VillageParty=game.party,
		RejoinDirectory={lookup=function(p) return p.route end},
		LobbyTransport={
			arrival=function() return nil end,
			returnToVillage=function(group,_,intent) table.insert(returns,{group=group,intent=intent}) end,
			toVillageInstance=function(group,job) table.insert(transitions,{group=group,job=job}) end,
		},
		CrossServerQueue={new=function() return {step=function() end,leave=function() end} end},
	}}
	local Vector3 = {new=vector.create}
	local Instance = {new=function() return {OnServerEvent=signal()} end}
	local task = {spawn=task.spawn,wait=function() end,defer=function(fn) table.insert(deferred,fn) end}
	local function require(m) return assert(m) end
	local service = (function()
-- MODULE VillageService
	end)()
	service.attach(attrib({}),function() error("stray draft") end)
	for _, p in game.Players.list do
		attrib(p)
		p.GetJoinData=function(self) return self.join or {} end
		service.enter(p)
	end
	return service, transitions, returns, function()
		local batch=deferred
		deferred={}
		for _,fn in batch do fn() end
	end
end

local home, away = village("home"), village("away")
home:add(101,"priority")
local u,v = away:add(102,"priority"),away:add(103,"priority")
u.route={mode="Arena",expires=now+60}
view("priority",home,away)
assert(home:poll("priority").target == home.JobId)
local service, transitions = adapter(away)
service.update(now)
assert(u.RejoinMode=="Arena" and #transitions==0)
now += 59
home:poll("priority")
service.update(now)
assert(#transitions==0)
now += 2
service.update(now)
assert(#transitions==1 and #transitions[1].group==2 and transitions[1].job=="home")
now += 1
service.update(now)
assert(#transitions==1)
print("PASS live reconnect takes priority over rendezvous and one group transfer follows expiry")

local match = village("match","battle")
local p1,p2,p3 = match:add(201,"return"),match:add(202,"return"),match:add(203,"another")
local server, _, returns, flush = adapter(match)
flush()
table.clear(returns)
for _, member in {p1,p2,p3} do
	server.exit(member,{action="Village",mode="SingleLane",size=4})
end
flush()
assert(#returns==2 and #returns[1].group==2 and returns[1].group[2]==p2 and returns[2].group[1]==p3)
server.exit(p1,{action="Search",mode="Arena",size=4})
server.exit(p2,{action="Village",mode="Arena",size=4})
flush()
assert(#returns==4 and #returns[3].group==1 and returns[3].intent.action=="Search" and returns[4].intent.action=="Village")
print("PASS compatible returns stay together, individual result choices remain independent")
