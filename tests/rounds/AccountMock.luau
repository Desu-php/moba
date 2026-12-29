--!nocheck
-- Execute the real session worker against a deterministic Roblox API double.
local Shared={Game={
	AccountProfile=require("../src/shared/Game/AccountProfile"),
	AccountProgress=require("../src/shared/Game/AccountProgress"),
	AccountPreferences=require("../src/shared/Game/AccountPreferences"),
}}
local script={Parent={RoundContribution=require("../src/server/Services/RoundContribution")}}
local function require(v) return assert(v) end
local function signal()
	local s={}
	function s:Connect(f) s.run=f end
	return s
end
local players={PlayerAdded=signal(),PlayerRemoving=signal()}
local function player(id)
	return {UserId=id,Parent=players,GetAttribute=function(_,name) return name=="InVillage" end,
		GetJoinData=function() return {} end}
end
local user=player(17)
function players:GetPlayers() return {user} end
local remote={OnServerEvent=signal()}
local messages={}
function remote:FireClient(p,view) assert(p==user); table.insert(messages,view) end
local Instance={new=function(class)
	if class=="DataStoreGetOptions" then return {} end
	assert(class=="RemoteEvent"); return remote
end}
local studio=false
local db={reads=0,writes=0,failedReads=4,failedWrites=0}
function db:GetAsync(key,opt)
	assert(key=="User_17" and opt.UseCache==false)
	self.reads+=1
	if self.failedReads>0 then self.failedReads-=1;error("read outage") end
	return self.data
end
function db:UpdateAsync(key,transform)
	assert(key=="User_17")
	self.writes+=1
	if self.failedWrites>0 then self.failedWrites-=1;error("write outage") end
	local nextData,ids,meta=transform(self.data,{GetMetadata=function() return {keep=true} end})
	assert(#ids==1 and ids[1]==17 and meta.keep)
	self.data=nextData
	if self.lost then self.lost=false;error("commit ACK lost") end
	return self.data
end
local services={Players=players,ReplicatedStorage={Shared=Shared},RunService={IsStudio=function() return studio end},
	DataStoreService={GetDataStore=function(_,name) assert(name=="ShinobiProfiles" and not studio);return db end}}
local game={GameId=10,GetService=function(_,id) return assert(services[id]) end}
function game:BindToClose(f) game.close=f end
local now=0
local os={clock=function() return now end,time=function() return 1798761600+math.floor(now) end}
local workspace={GetServerTimeNow=function() return 1798761600+now end,GetAttribute=function() return nil end}
local queue={}
local task={}
function task.defer(f,s) table.insert(queue,function() f(s) end) end
function task.wait(t)
	now+=t
	if #queue>0 then table.remove(queue,1)() end
end
local function drain() while #queue>0 do table.remove(queue,1)() end end
local function warn(_message) end
local function build()
-- MODULE AccountService
end
local service=build()
db.data={version=1,accountXP=400,coins=45}
service.start()
drain()
assert(messages[#messages].status=="Unavailable" and db.writes==0 and db.data.coins==45)
local function send(...) remote.OnServerEvent.run(user,...) end
send("Equip","Wind")
send("Preference","FavoriteHero","Neji",true)
drain()
assert(db.writes==0)
send("Read")
drain()
assert(messages[#messages].status=="Ready" and messages[#messages].coins==45 and db.writes==0)
for _=1,50 do send("Read") end
assert(db.reads==5)
print("PASS failed loading, no default overwrite, user retry and throttled reads")

local folder={MatchId="m1",RoundId=1,GetAttribute=function(self,key) return self[key] end}
local board={{userId=17,hero="Neji",won=true,kills=0,deaths=1,assists=5,damage=100,
	draw=false,objectives=1,defense=1,distinct=1,eligible=true}}
local sent=#messages
for mode,size in {SingleLane=2,Arena=4} do
	workspace.GetAttribute=function(_,key) return if key=="TrainingSize" then size else nil end
	service.finish(folder,mode,if mode=="Arena" then "Time" else "Throne",board)
	drain()
	assert(db.writes==0 and #messages==sent and db.data.coins==45)
end
workspace.GetAttribute=function() return nil end
print("PASS no competitive settlement for training, including a valid winning score")
db.failedWrites=2
db.lost=true
service.finish(folder,"SingleLane","Throne",board)
service.finish(folder,"SingleLane","Throne",board)
assert(db.writes==0)
drain()
local m=messages[#messages]
assert(db.writes==4 and m.status=="Ready" and m.result.accountXP==160 and m.coins==120 and m.modes.SingleLane.games==1)
assert(m.result.roundId==1 and #m.history==1 and #m.result.milestones==1)
service.finish(folder,"SingleLane","Throne",board)
drain()
assert(messages[#messages].coins==120 and db.data.progress.xp==560)
print("PASS asynchronous save, errors before and after commit, duplicate calls, private receipt after persistence")

local before=db.writes
for _=1,10 do send("Claim",9999); send("Equip","Neji/30"); send("Preference","Gold","",40000) end
drain()
assert(db.writes==before and db.data.progress.coins==120)
now+=2
send("Preference","FavoriteHero","Guy",true)
send("Preference","FavoriteHero","Neji",true)
send("Preference","Pin1","Neji","NejiSpin")
send("Preference","Reset","Neji",true)
send("Preference","Pin2","Neji","NejiPalm")
send("Equip","Wind")
players.PlayerRemoving.run(user)
user.Parent=nil
user=player(17)
players.PlayerAdded.run(user)
drain()
assert(db.writes==before+1 and db.data.preferences.favoriteHero=="Neji")
assert(db.data.preferences.loadouts.Neji.Pin1==nil and db.data.preferences.loadouts.Neji.Pin2=="NejiPalm")
assert(messages[#messages].coins==60 and messages[#messages].equipped=="Wind")
print("PASS remote validation, merged layout/reset and cosmetic change across quick reconnect")
now+=2
send("Preference","MeleeButtonSize","","Large")
game.close()
assert(db.data.preferences.settings.MeleeButtonSize=="Large")
local stored=db.data
studio=true
service=build()
service.start()
drain()
assert(messages[#messages].coins==0)
service.finish(folder,"SingleLane","Throne",board)
drain()
assert(messages[#messages].coins==75 and db.data==stored and db.data.progress.coins==60)
print("PASS shutdown flush and isolated Studio backend")
