--!nocheck
-- Two independent module instances represent the match and a public village.
-- Only Roblox services and the passage of time are simulated.
local Shared = {
	Config = {RoundConfig=require("../src/shared/Config/RoundConfig"), GameModeConfig={}},
	Game = {LobbyTicket=require("../src/shared/Game/LobbyTicket")},
}
local require = function(module) return assert(module) end
local now, serial, timers, writes = 100, 0, {}, {}
local directory, map = {}, {}
function map:UpdateAsync(id, update, ttl)
	local value=update(directory[id])
	if value then
		directory[id]=table.clone(value)
		table.insert(writes, ttl)
	end
end
function map:GetAsync(id) return directory[id] and table.clone(directory[id]) end
local workspace={GetServerTimeNow=function() return now end}
local task={
	spawn=function(cb) cb() end,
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
local lastOptions
local Teleport={TeleportInitFailed=signal(),TeleportAsync=function(_,_,_,options) lastOptions=options end}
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
	return {UserId=id,Parent=Players,GetJoinData=function(self) return self.join end}
end
local match=loadDirectory()
local other=loadDirectory()
local village=loadDirectory()
local p, stranger=player(123), player(124)
local function failed() error("stale failure") end
match.reserve(123,4,"SingleLane",160)
local route=assert(village.lookup(p))
assert(route.mode=="SingleLane" and route.server=="reserved-a" and writes[1]==60 and not village.lookup(stranger))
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
