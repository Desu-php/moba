--!nocheck
-- Two independent module instances represent the match and a public village.
-- Only Roblox services and the passage of time are simulated.
local Shared = {
	Config = {RoundConfig=require("../src/shared/Config/RoundConfig"), GameModeConfig={TeamCapacity=5,Teams={"Blue","Red"}}},
	Game = {LobbyTicket=require("../src/shared/Game/LobbyTicket")},
}
local require = function(module) return assert(module) end
local now, serial, timers, writes = 100, 0, {}, {}
local directory, map = {}, {}
local writeErrors = 0
function map:UpdateAsync(id, update, ttl)
	if writeErrors > 0 then writeErrors-=1;error("MemoryStore write failed") end
	local value=update(directory[id])
	if value then
		directory[id]=table.clone(value)
		table.insert(writes, ttl)
	end
end
function map:GetAsync(id)
	if self.down then error("MemoryStore read failed") end
	return directory[id] and table.clone(directory[id])
end
local workspace={GetServerTimeNow=function() return now end}
local warnings=0
local function warn() warnings+=1 end
local task={
	spawn=function(cb) cb() end,
	wait=function(delay) now+=delay end,
	delay=function(_,cb,...)
		local args={...}
		local t=coroutine.create(function() cb(table.unpack(args)) end)
		timers[t]=true
		return t
	end,
	cancel=function(t) assert(timers[t]);timers[t]=nil end,
}
local function signal()
	return {Connect=function(self,cb) self.handler=cb end}
end
local Players={PlayerRemoving=signal()}
local lastOptions, lastPlayers
local Teleport={TeleportInitFailed=signal(),TeleportAsync=function(_,place,players,options)
	assert(place==1234)
	lastOptions, lastPlayers=options, players
end}
local game={
	PlaceId=1234, GameId=4321, PrivateServerId="reserved-a", PrivateServerOwnerId=0,
	ReplicatedStorage={Shared=Shared,WaitForChild=function(self,k) return self[k] end},
	HttpService={GenerateGUID=function() serial+=1;return tostring(serial) end},
	MemoryStoreService={GetHashMap=function() return map end},
	RunService={IsStudio=function() return false end},Players=Players,TeleportService=Teleport,
	GetService=function(self,k) return self[k] end,
}
local Instance={new=function(class)
	assert(class=="TeleportOptions")
	return {SetTeleportData=function(self,t) self.data=t end,GetTeleportData=function(self) return self.data end}
end}
local function loadDirectory()
-- MODULE RejoinDirectory
end
local transport=(function()
-- MODULE LobbyTransport
end)()
local function player(id)
	return {UserId=id,Parent=Players,GetAttribute=function(self,key) return self[key] end,GetJoinData=function(self) return self.join end}
end
local match=loadDirectory()
local other=loadDirectory()
local village=loadDirectory()
local p, stranger=player(123), player(124)
local function failed() error("stale failure") end
match.reserve(123,4,"SingleLane",160)
local route=assert(village.lookup(p))
assert(route.mode=="SingleLane" and route.server=="reserved-a" and writes[1]==60 and not village.lookup(stranger))
local direct=player(123)
direct.join={}
assert(match.accepts(direct,4,159.99) and not match.accepts(direct,4,160))
assert(not other.accepts(direct,4,110) and not match.accepts(direct,5,110))
direct.join={SourceGameId=game.GameId,SourcePlaceId=game.PlaceId}
assert(not match.accepts(direct,4,110),"incomplete teleport treated as a direct return")
direct.join={TeleportData={nonce="invalid"}}
assert(not match.accepts(direct,4,110),"invalid teleport treated as a direct return")
direct.join={}
transport.rejoin(p,route,failed)
local first=lastOptions
assert(first.ReservedServerId==route.server and not first.data.server and not first.data.users)
p.join={SourceGameId=game.GameId,SourcePlaceId=game.PlaceId,TeleportData=first.data}
stranger.join=p.join
assert(match.accepts(p,4,159.99))
assert(not match.accepts(stranger,4,101) and not match.accepts(p,5,101))
assert(not match.accepts(p,4,160) and not other.accepts(p,4,101))
p.join.SourceGameId=0
assert(not match.accepts(p,4,110))
p.join.SourceGameId=game.GameId
match.release(123)
assert(not match.accepts(direct,4,115))
assert(not match.accepts(p,4,115) and not village.lookup(p))
match.reserve(123,4,"SingleLane",175)
assert(not match.accepts(p,4,116))
local failures=0
transport.rejoin(p,assert(village.lookup(p)),function() failures+=1 end)
assert(lastOptions.data.nonce~=first.data.nonce)
Teleport.TeleportInitFailed.handler(p,nil,nil,game.PlaceId,first)
assert(failures==0)
Teleport.TeleportInitFailed.handler(p,nil,nil,game.PlaceId,lastOptions)
assert(failures==1 and not next(timers))
local previous=match.id()
match.reset()
assert(match.id()~=previous and not village.lookup(p))
match.reserve(123,5,"Arena",181)
assert(not match.accepts(direct,5,125))
other.reserve(123,1,"Arena",191)
match.clear()
assert(village.lookup(p).match==other.id(),"old clear removed newer reservation")
now=191
assert(not village.lookup(p))
transport.returnToVillage({p},failed,{action="ChangeMode",mode="Arena"})
assert(lastOptions.ForcePublicServer and lastOptions.data.intent.mode=="Arena")
Players.PlayerRemoving.handler(p)
assert(not next(timers))
print("PASS village rejoin route, deadline, nonce, server, UserId, stale removal, failure isolation and timeout cleanup")

local a, b = player(1), player(2)
local c, d = player(3), player(4)
local partyFailures = 0
transport.toVillageInstance({a,b},"job-a",function() partyFailures += 1 end)
local villageTransfer = lastOptions
assert(lastOptions.ServerInstanceId=="job-a" and not lastOptions.ForcePublicServer and not lastOptions.ReservedServerId)
assert(lastOptions.data.partyVillage and not lastOptions.data.jobId and not lastOptions.data.intent and not lastOptions.data.users)
assert(#lastPlayers==2 and lastPlayers[1]==a and lastPlayers[2]==b)
Teleport.TeleportInitFailed.handler(b,nil,nil,game.PlaceId,villageTransfer)
Teleport.TeleportInitFailed.handler(b,nil,nil,game.PlaceId,villageTransfer)
assert(partyFailures==1)
transport.toVillageInstance({a,b},"fallback",failed,true,{action="Search",mode="SingleLane",size=4})
assert(lastOptions.ReservedServerId=="fallback" and not lastOptions.ServerInstanceId and not lastOptions.ForcePublicServer)
assert(lastOptions.data.partyVillage and not lastOptions.data.jobId and not lastOptions.data.server and not lastOptions.data.users)
assert(lastOptions.data.intent.action=="Search" and lastOptions.data.intent.size==4)
a.join={SourceGameId=game.GameId,SourcePlaceId=game.PlaceId,TeleportData=lastOptions.data}
assert(not transport.arrival(a), "Reserved party village must not be a match")
local roster = {1,3,2,4}
local function dispatch(players)
	transport.depart("SingleLane",players,failed,roster,game.PrivateServerId)
	assert(lastOptions.ReservedServerId==game.PrivateServerId and not lastOptions.data.server)
	assert(#lastPlayers==2 and lastPlayers[1]==players[1] and lastPlayers[2]==players[2])
	for _,member in players do
		member.join={SourceGameId=game.GameId,SourcePlaceId=game.PlaceId,TeleportData=lastOptions.data}
	end
end
dispatch({b,a})
dispatch({d,c})
Teleport.TeleportInitFailed.handler(a,nil,nil,game.PlaceId,villageTransfer)
assert(partyFailures==1 and b.join.TeleportData.ticket~=d.join.TeleportData.ticket)
for _, member in {b,a,d,c} do
	local mode, count, bots, ticket, users = transport.arrival(member)
	assert(mode=="SingleLane" and count==4 and bots==nil and ticket==game.PrivateServerId)
	assert(transport.sameRoster(users,roster))
	assert(not transport.sameRoster(users,{1,2,3,4}) and not transport.sameRoster(users,{1,3,2,5}))
	assert(not transport.sameRoster(users,{1,3}))
	Players.PlayerRemoving.handler(member)
end
stranger.join=b.join
assert(not transport.arrival(stranger) and not next(timers))
print("PASS public/reserved party transfer, late failure isolation and ordered manifests from two villages")

local start=now
writeErrors=4
match.reserve(123,6,"Arena",start+60)
local late,status=village.lookup(p)
assert(now==start+15 and late.expires==start+60 and writes[#writes]==45 and warnings==1 and status=="Found")
map.down=true
assert(select(2,village.lookup(p))=="Unavailable")
map.down=false
assert(select(2,village.lookup(stranger))=="Missing")
now=start+60
assert(select(2,village.lookup(p))=="Expired" and not match.accepts(p,6,now))
match.clear()
local before=#writes
writeErrors=25
match.reserve(123,7,"SingleLane",now+60)
assert(#writes==before and now<start+120 and warnings==2)
print("PASS delayed write, absolute TTL, API error, missing, expired and bounded outage")

a.PreviousFilter="Any"
b.PreviousFilter="Arena"
transport.depart("Arena",{a,b},failed,{1,2},"reserved-a",nil,now+1)
assert(lastOptions.data.filters["1"]=="Any" and lastOptions.data.filters["2"]=="Arena")
a.join={SourceGameId=game.GameId,SourcePlaceId=game.PlaceId,TeleportData=lastOptions.data}
assert(transport.arrival(a)=="Arena")
now+=1
assert(not transport.arrival(a))
Players.PlayerRemoving.handler(a)
Players.PlayerRemoving.handler(b)
assert(not next(timers))
local n=0
transport.returnToVillage({a},function() n+=1 end)
local timeout=next(timers)
timers[timeout]=nil
assert(coroutine.resume(timeout))
Teleport.TeleportInitFailed.handler(a,nil,nil,game.PlaceId,lastOptions)
assert(n==1 and not next(timers))
print("PASS delivery deadline, transfer timeout and duplicate failure after timeout")
