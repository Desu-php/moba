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
	game.remotes,game.rejoins={},{}
	local function signal() return {Connect=function(self,fn) self.callback=fn end} end
	local function attrib(object)
		object.SetAttribute = function(self,key,value) self[key]=value end
		object.GetAttribute = function(self,key) return self[key] end
		return object
	end
	game.GameId=456
	game.Players.PlayerRemoving=signal()
	game.PhysicsService={}
	local shared = {Config={VillageLobby={PollInterval=.1,arrival=function(i) return i end},MatchSizes=require("../src/shared/Config/MatchSizes")},
		Game={VillageQueue=require("../src/shared/Game/VillageQueue")}}
	game.ReplicatedStorage = {WaitForChild=function() return shared end}
	local script = {Parent={
		AccountService={canStartRewardedMatch=function() return not game.paused end},
		VillageParty=game.party,
		RejoinDirectory={window=60,lookup=function(p)
			p.reads=(p.reads or 0)+1
			if p.suspend then p.pending=coroutine.running();coroutine.yield() end
			if p.unavailable then return nil,"Unavailable" end
			if p.route and p.route.expires<=now then return nil,"Expired" end
			return p.route,if p.route then "Found" else "Missing"
		end},
		LobbyTransport={
			sameRoster=function(first,second) return table.concat(first,",")==table.concat(second,",") end,
			arrival=function(p)
				if p.ticket then return "Arena",2,nil,p.ticket,{p.UserId,9999} end
				return nil
			end,
			rejoin=function(p,route,fail) table.insert(game.rejoins,{p=p,route=route,fail=fail}) end,
			returnToVillage=function(group,fail,intent) table.insert(returns,{group=group,intent=intent,fail=fail}) end,
			toVillageInstance=function(group,job,fail,reserved,intent)
				table.insert(transitions,{group=group,job=job,fail=fail,reserved=reserved,intent=intent})
			end,
		},
		CrossServerQueue={new=function() return {step=function() end,leave=function() end} end},
	}}
	local Vector3 = {new=vector.create}
	local Instance = {new=function(class)
		local obj={OnServerEvent=signal()}
		if class=="RemoteEvent" then
			obj.OnServerEvent.Connect = function(_,fn) game.remotes[obj.Name]=fn end
		end
		return obj
	end}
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

-- Both arrival orders, 12 independent refreshes. Only a polling village can
-- nominate itself, not an arbitrary private JobId from SocialService.
for n=2,5 do
	for _,reverse in {true,false} do
		local id="private-"..n..tostring(reverse)
		local l,r=village("East","east-"..id),village("West","west-"..id)
		for i=1,n do (if i%2==1 then l else r):add(500+i,id) end
		view(id,l,r)
		local host,guest=if reverse then r else l,if reverse then l else r
		for i=1,12 do
			local h,g=host:poll(id),guest:poll(id)
			assert(h.reserved and h.target==host.PrivateServerId and g.reserved and g.target==h.target)
			assert(not h.ready and not g.ready)
			now+=5
		end
		-- Losing the host heartbeat must not pin an expired target forever.
		now+=13
		assert(guest:poll(id).target==guest.PrivateServerId)
		assert(host:poll(id).target==guest.PrivateServerId)
		while #host.Players.list>0 do
			guest:add(table.remove(host.Players.list).UserId,id)
		end
		view(id,guest)
		assert(guest:poll(id).ready and guest.party.valid(id,guest.Players.list))
	end
end
print("PASS reserved villages, both orders, parties 2..5, lease expiry and convergence")

local blocked,empty=village("blocked","small"),village("empty","large")
blocked:add(80,"capacity");empty:add(81,"capacity")
view("capacity",blocked,empty)
assert(blocked:poll("capacity").target=="small")
for i=1,9 do blocked:add(100+i) end
now+=4
local replacement=blocked:poll("capacity")
assert(replacement.reserved and replacement.target~="small" and empty:poll("capacity").target==replacement.target)
print("PASS newly full reserved host replaced atomically")

local function lateRoute(mode, publication)
	local room=village("Late")
	local p=room:add(801)
	local service=adapter(room)
	local start=now
	assert(p.reads==1 and not p.RejoinEnds)
	for t=1,53 do
		now=start+t
		if t==publication then p.route={mode=mode,expires=start+60,nonce="one"} end
		service.update(now)
		local visible=if publication==3 then 3 else 7
		if t>=visible then assert(p.RejoinMode==mode and p.RejoinEnds==start+60)
		else assert(not p.RejoinEnds) end
	end
	assert(p.reads<=12)
	p.unavailable=true
	room.remotes.Rejoin(p)
	assert(p.RejoinEnds==start+60 and not p.RejoinBusy and p.QueueMessage and #room.rejoins==0)
	p.unavailable=nil
	room.remotes.Rejoin(p)
	assert(#room.rejoins==0,"repeated click bypassed throttling")
	now+=1
	room.remotes.Rejoin(p)
	assert(#room.rejoins==1 and p.RejoinBusy and room.rejoins[1].route.nonce=="one")
	room.rejoins[1].fail(p)
	assert(not p.RejoinBusy and p.RejoinEnds==start+60)
	now+=1
	p.route=nil
	room.remotes.Rejoin(p)
	assert(not p.RejoinEnds and not p.RejoinMode and #room.rejoins==1)
	now=start+60
	service.update(now)
	local reads=p.reads
	now+=30
	service.update(now)
	assert(p.reads==reads)
end
for _,mode in {"SingleLane","Arena"} do
	for t=3,5 do lateRoute(mode,t) end
end
print("PASS route published at 3/4/5s, visible at 3/7/7s, failed click, retry, revocation and bounded polls in both modes")

local loading=village("Loading")
local slow=loading:add(80)
slow.route={mode="Arena",expires=now+60,nonce="valid"}
local svc=adapter(loading)
slow.suspend=true
loading.remotes.Rejoin(slow)
assert(slow.RejoinBusy)
now+=8
svc.update(now)
assert(not slow.RejoinBusy and slow.RejoinEnds)
slow.suspend=nil
resume(slow.pending)
assert(#loading.rejoins==0)
slow.unavailable=true
now+=52
svc.update(now)
assert(not slow.RejoinEnds and not slow.RejoinMode)
local other=loading:add(99)
other.suspend=true
other.route={mode="Arena",expires=now+60}
other.GetJoinData=function() return {} end
other.SetAttribute=slow.SetAttribute
svc.enter(other)
other.Parent=nil
loading.Players.PlayerRemoving.callback(other)
resume(other.pending)
assert(not other.RejoinEnds)
print("PASS stale read after timeout, exact 60s cutoff, disconnect cleanup")

local final=village("Finished","battle")
local left,right=final:add(901,"after"),final:add(902,"after")
local lobby,_,outgoing,drain=adapter(final)
drain()
table.clear(outgoing)
for i,p in {left,right} do
	lobby.exit(p,{action="Search",mode="SingleLane",size=6,side=if i==1 then "Red" else "Blue"})
end
drain()
assert(#outgoing==1 and #outgoing[1].group==2)
outgoing[1].fail(left)
local token=assert(left.QueueRetry)
assert(left.QueueStatus=="Retry" and right.QueueStatus=="Departing")
lobby.enter(left) -- TeamService.Reset can run after the last results vote
assert(left.QueueStatus=="Retry" and left.QueueRetry==token)
final.remotes.Leave(left,"Retry",token)
final.remotes.Leave(left,"Retry",token)
drain()
assert(#outgoing==2 and #outgoing[2].group==1 and outgoing[2].group[1]==left)
local kept=outgoing[2].intent
assert(kept.action=="Search" and kept.mode=="SingleLane" and kept.size==6)
assert(kept.sides["901"]=="Red" and kept.sides["902"]=="Blue" and #kept.roster==2)
outgoing[2].fail(left)
final.remotes.Leave(left,"Cancel",token)
assert(left.QueueStatus=="Retry" and left.QueueRetry~=token)
final.remotes.Leave(left,"Cancel",left.QueueRetry)
drain()
assert(#outgoing==3 and outgoing[3].intent==nil and not left.QueueMode and not left.QueueSide)
outgoing[1].fail(right)
right.PartyId=""
final.remotes.Leave(right,"Retry",right.QueueRetry)
assert(#outgoing==4 and outgoing[4].intent==nil)
print("PASS partial transfer, results reset, retry Valley 3v3 Red + roster, stale prompt, cancellation and changed party")

local waitRoom=village("In transit","match-1")
local alone=waitRoom:add(801)
alone.ticket="match-1"
local gather,_,sent=adapter(waitRoom)
assert(alone.QueueStatus=="Gathering")
now+=35
gather.update(now)
assert(#sent==1 and alone.QueueStatus=="Departing")
alone.ArrivalUsed=nil
gather.enter(alone)
assert(alone.QueueStatus=="Departing" and #sent==2)
now+=36
gather.update(now)
assert(#sent==2)
print("PASS missing arrival stops gathering, same reservation cannot start a second lobby")

do
	local reserved=village("Paused","match-2")
	local first=reserved:add(821)
	first.ticket="match-2"
	local receiver,_,back=adapter(reserved)
	assert(first.QueueStatus=="Gathering")
	reserved.paused=true
	receiver.update(now)
	assert(#back==1 and not back[1].intent and first.QueueStatus=="Departing")
	reserved.paused=false
	local late=reserved:add(9999)
	late.ticket="match-2"
	late.GetJoinData=first.GetJoinData
	late.SetAttribute=first.SetAttribute
	receiver.enter(late)
	assert(late.QueueStatus=="Departing" and #back==2 and not back[2].intent)
	local hub=village("PausedHub")
	hub.paused=true
	local visitor=hub:add(822)
	visitor.route={mode="Arena",expires=now+60,nonce="live"}
	local returnService=adapter(hub)
	returnService.update(now)
	hub.remotes.Rejoin(visitor)
	assert(#hub.rejoins==1 and hub.rejoins[1].route.nonce=="live")
	print("PASS storage pause closes gathering ticket, returns late arrival without search and preserves live reconnect")
end

local leader,remote=village("Local"),village("Other")
local owner=leader:add(99,"retryParty")
local moving=remote:add(100,"retryParty")
view("retryParty",leader,remote)
assert(leader:poll("retryParty").target==leader.JobId)
local join,transfers=adapter(remote)
for i=1,4 do now+=1;join.update(now) end
assert(#transfers==1 and transfers[1].job==leader.JobId)
transfers[1].fail(moving)
remote.remotes.Leave(moving,"Retry",moving.QueueRetry)
now+=1
join.update(now)
assert(#transfers==2 and transfers[2].job==leader.JobId)
transfers[2].fail(moving)
remote.remotes.Leave(moving,"Cancel",moving.QueueRetry)
now+=5
join.update(now)
assert(#transfers==2 and not moving.QueueStatus)
print("PASS party transfer retry and explicit cancel without looping")

for _, dependency in {"social","memory"} do
	local id = "timeout-"..dependency
	local x,y=village("x"),village("y")
	x:add(601,id);y:add(602,id)
	view(id,x,y)
	x.pause=dependency
	local stale=x:poll(id)
	assert(stale.busy)
	local pending=x.pending
	x.pause=nil
	now+=12
	local fresh=x:poll(id)
	assert(not fresh.busy and fresh~=stale and fresh.target=="x")
	local before=writes
	resume(pending)
	assert(writes==before and x:poll(id)==fresh)
end
print("PASS stalled party membership and destination lookups recover, stale replies ignored")

local root,branch=village("root"),village("branch")
root:add(70,"split")
local opted,idle=branch:add(71,"split"),branch:add(72,"split")
opted.join={SourceGameId=456,SourcePlaceId=1234,TeleportData={intent={action="Search",mode="SingleLane",size=6,sides={["71"]="Red"}}}}
view("split",root,branch)
root:poll("split")
local split,moves=adapter(branch)
for i=1,3 do now+=1; split.update(now) end
local moved=assert(moves[1])
local action=assert(moved.intent.choices["71"])
assert(action.sides["71"]=="Red" and action.size==6 and #action.roster==3 and not moved.intent.choices["72"])
moved.fail(opted)
branch.remotes.Leave(opted,"Retry",opted.QueueRetry)
assert(opted.SearchAfterLoad=="SingleLane" and opted.SearchSize==6 and opted.SearchSide=="Red" and not idle.SearchAfterLoad)
print("PASS split arrival preserves individual search intent without enrolling idle party members")
