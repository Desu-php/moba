--!nocheck
-- CLI fixture. Use the Studio branch of the real server queue. CFrames only
-- need their translation for testing server-side pad detection and release.
local studio = true
-- SHARED_BEGIN
local function attributes(obj)
	function obj:GetAttribute(key) return self[key] end
	function obj:SetAttribute(key, value) self[key] = value end
	return obj
end
local function signal()
	local callbacks = {}
	return {
		Connect=function(_,fn) table.insert(callbacks,fn) end,
		fire=function(...) for _,fn in callbacks do fn(...) end end,
	}
end
local now, serial = 0, 0
local workspace = {GetServerTimeNow=function() return now end}
local players = {PlayerRemoving=signal(), list={}}
function players:GetPlayers() return table.clone(self.list) end
local shared = {Config={MatchSizes=require("../src/shared/Config/MatchSizes")},
	Game={VillageQueue=require("../src/shared/Game/VillageQueue"), Matchmaking=require("../src/shared/Game/Matchmaking")}}
local game = {
	GameId=1, PlaceId=2, PrivateServerId="", Players=players, SocialService={}, MemoryStoreService={},
	ReplicatedStorage={WaitForChild=function() return shared end}, RunService={IsStudio=function() return studio end},
	PhysicsService={IsCollisionGroupRegistered=function() return true end,CollisionGroupSetCollidable=function() end},
	HttpService={GenerateGUID=function() serial+=1; return "seat-"..serial end},
}
function game:GetService(name) return assert(self[name],name) end
local V = vector.create
local Vector3 = {new=V,zero=vector.zero}
local CFrame = {Angles=function() return 1 end,lookAt=function(pos) return pos end}
local Color3 = {fromHex=tostring,fromRGB=tostring}
local Enum = {Material={SmoothPlastic=1},PartType={Cylinder=1}}
local remotes = {}
local Instance = {new=function(class)
	local obj = attributes({Position=vector.zero})
	if class=="RemoteEvent" then
		obj.OnServerEvent={Connect=function(_,fn) remotes[obj.Name]=fn end}
	end
	return setmetatable(obj,{
		__index=function(self,k) if k=="CFrame" then return self.Position end end,
		__newindex=function(self,k,v) rawset(self, if k=="CFrame" then "Position" else k, v) end,
	})
end}
local loadModule = require
local function require(m) return if m=="./MatchSizes" then shared.Config.MatchSizes else assert(m) end
local script = {Parent={RejoinDirectory={window=60},LobbyTransport={arrival=function() return nil end}}}
local paused=false
script.Parent.AccountService={canStartRewardedMatch=function() return not paused end}
shared.Config.VillageLobby = (function()
-- MODULE VillageLobby
end)()
script.Parent.VillageParty = (function()
-- MODULE VillageParty
end)()
script.Parent.CrossServerQueue = (function()
-- MODULE CrossServerQueue
end)()
local service = (function()
-- MODULE VillageService
end)()
local cfg, lobby = shared.Config.VillageLobby, attributes({})
-- CROWD_FIXTURE
loadModule("../tests/VillageArrivals")(cfg)
local started
service.init()
service.attach(lobby,function(mode,group,training,users)
	assert(not started,"duplicate draft")
	started = {mode=mode,group=group,training=training,users=users}
end)
local function step() now+=cfg.PollInterval*2; service.update(now) end
local function add(id,intent)
	local root = Instance.new("Part")
	function root:IsA(class) return class=="BasePart" end
	local hp = {Health=100, Move=function() end}
	local model = attributes({HumanoidRootPart=root,Humanoid=hp})
	function model:FindFirstChild(key) return self[key] end
	model.FindFirstChildOfClass=model.FindFirstChild
	function model:PivotTo(at) root.Position=at end
	local p = attributes({UserId=id,Parent=players,PartyId="",Character=model,HeroSpawnReady=true,root=root})
	function p:GetJoinData()
		return {SourceGameId=game.GameId,SourcePlaceId=game.PlaceId,TeleportData={intent=intent}}
	end
	table.insert(players.list,p)
	service.enter(p)
	service.place(p,model,p.RespawnLocation)
	return p
end
local function stand(p,offset) p.root.Position=cfg.Origin+offset+V(0,3,0) end
local function enter(p,key) stand(p,assert(cfg.Pads[key],key).Offset+V(.5,0,0)) end
local function free(p)
	assert(not p.QueueStatus and not p.QueuePad and not p.QueueSide and not p.root.Anchored)
	assert(p.Character.Humanoid.WalkSpeed==cfg.WalkSpeed and not p.root.LobbyFrozen)
end
local function seated(p,key)
	local pad=cfg.Pads[key]
	assert(p.QueueStatus=="Searching" and p.QueueMode==pad.Mode and p.QueueSize==pad.Size,key)
	assert(p.QueuePad==key and p.QueueSide==pad.Side and lobby[key]==p.UserId,key)
	assert(p.root.Anchored and p.root.LobbyFrozen and p.Character.Humanoid.WalkSpeed==0)
	local d=p.root.Position-cfg.Origin-pad.Offset
	assert(math.abs(d.X)<.001 and math.abs(d.Z)<.001,"not centred")
end
local function reset()
	service.stop()
	for _,p in started.group do
		service.lock(p)
		service.exit(p,nil)
		service.place(p,p.Character,p.RespawnLocation)
	end
	for key in cfg.Pads do assert(not lobby[key],key.." still occupied after draft") end
	started=nil
end

local a,b=add(1),add(2)
for z=cfg.MinZ+1,cfg.MaxZ-1 do
	stand(a,V(-8,0,z)); stand(b,V(8,0,z)); step(); free(a); free(b)
end
local total=0
for key,pad in cfg.Pads do
	total+=1
	assert(math.abs(pad.Offset.X)-pad.Radius>=8 and math.abs(pad.Offset.X)+pad.Radius<cfg.MaxX)
	assert(pad.Offset.Z+pad.Radius<cfg.MaxZ and pad.Offset.Z-pad.Radius>cfg.MinZ)
	for _,garden in cfg.Gardens do
		assert(vector.magnitude(pad.Offset-garden)>cfg.GardenRadius+pad.Radius,key.." hits a garden")
	end
	for _,stall in cfg.Stalls do
		local d=pad.Offset-stall
		assert(math.abs(d.X)>5+pad.Radius or math.abs(d.Z)>7.5+pad.Radius,key.." hits a stall")
	end
	for other,q in cfg.Pads do
		if key<other then assert(vector.magnitude(pad.Offset-q.Offset)>pad.Radius+q.Radius,key.." overlaps "..other) end
	end
	if pad.Training then continue end
	enter(a,key); step(); seated(a,key)
	remotes.Leave(a); free(a); assert(not lobby[key])
end
assert(total==52 and not started)
print("PASS clear street, 52 non-overlapping seats, every public circle locks and releases")
for mode,size in shared.Config.MatchSizes.Training do
	enter(a,mode.."Training"); step()
	assert(started.mode==mode and started.training==size and #started.group==1 and started.group[1]==a and not a.QueueSide)
	reset()
end
print("PASS both training circles launch one human with the correct training size")

local red="SingleLane4_2"
enter(a,red); enter(b,red); step()
seated(a,red); free(b)
remotes.Leave(a); step(); free(a); free(b); assert(not lobby[red])
stand(b,cfg.Spawn); step(); enter(b,red); step(); seated(b,red)
b.Parent=nil; table.remove(players.list); players.PlayerRemoving.fire(b)
assert(not lobby[red])
enter(a,red); step(); seated(a,red); assert(a.QueueCount==1)
print("PASS simultaneous entry, no involuntary claim on release, disconnect and reuse")

local intent={action="Search",mode="SingleLane",size=4,sides={["1"]="Blue",["2"]="Red",["3"]="Red"}}
b=add(2,intent); step(); seated(b,"SingleLane4_4")
local c=add(3,intent); step(); free(c); assert(c.QueueMessage and not c.SearchAfterLoad)
remotes.Leave(a); remotes.Leave(b)
local retry={action="Search",mode="SingleLane",size=2,side="Red"}
service.exit(a,retry); step()
assert(retry.sides["1"]=="Red"); seated(a,"SingleLane2_2")
remotes.Leave(a)
print("PASS returning players keep their own side, full sides never spill into the other team")

a.PartyId,b.PartyId="duo","duo"
enter(a,"SingleLane6_1"); enter(b,"SingleLane6_3"); step()
assert(a.QueueCount==2 and b.QueueCount==2)
remotes.Leave(b); free(a); free(b)
assert(not lobby.SingleLane6_1 and not lobby.SingleLane6_3)
for id=4,10 do add(id) end
for mode,sizes in shared.Config.MatchSizes.Options do
	for _,size in sizes do
		-- Fill red first. Odd roster positions must still be blue.
		for _,first in {2,1} do
			for i=first,size,2 do
				local key=mode..size.."_"..i
				local pad=cfg.Pads[key]
				assert((pad.Offset.X<0)==(i%2==1) and pad.Offset.Z==cfg.Pads[mode..size.."_1"].Offset.Z)
				enter(players.list[i],key); step()
				if i~=size-1 then assert(not started) end
			end
		end
		assert(started.mode==mode and #started.users==size and not started.training)
		for i,id in started.users do
			local p=players.list[id]
			assert(started.group[i]==p)
			local side=if mode=="Arena" then nil elseif i%2==1 then "Blue" else "Red"
			assert(p.QueueSide==side)
		end
		reset()
	end
end
print("PASS party cancellation and all 9 full rosters, including 3+3 and 5+5")

-- Keep the same ten visitors (including the duo) and lobby across searches.
-- Exercise the whole 52-pad scan, then all ten arrivals in a single poll.
local samples = table.create(1000)
local startedAt = os.clock()
for i=1,1000 do
	for id,p in players.list do
		stand(p,V(if id%2==0 then 9.1 else -9.1,0,cfg.MinZ+(i+id)%(cfg.MaxZ-cfg.MinZ)))
	end
	local before = os.clock()
	step()
	samples[i] = (os.clock()-before)*1000
	assert(lobby.Visitors==10 and not started)
	for _,p in players.list do free(p) end
end
local heap={}
for cycle=1,3 do
	for i,p in players.list do enter(p,"SingleLane10_"..i) end
	step()
	assert(started and started.mode=="SingleLane" and #started.users==10 and #started.group==10)
	for i,uid in started.users do
		assert(uid%2==i%2 and started.group[i]==players.list[uid])
	end
	reset()
	for _,p in players.list do free(p) end
	collectgarbage("collect")
	heap[cycle]=gcinfo()
end
local elapsed=(os.clock()-startedAt)*1000
table.sort(samples)
print("PASS village | 10 visitors, 1000 scans, 3 simultaneous 5v5 drafts | simulated s",1003*cfg.PollInterval*2,
	"CLI ms",elapsed,"scan p50/p95/p99 ms",samples[500],samples[950],samples[990],"post-GC KiB",table.unpack(heap))

-- Exercise the same remotes used by the button and the waiting screen.
local d=players.list[4]
for _,p in players.list do p.PartyId="" end
now+=1
local quick=remotes.QuickPlay
quick(a,"Quick","Classic",0)
quick(a,"Quick",{},0)
quick(a,"Practice","Arena",0,0)
free(a)
quick(a,"Quick","Any")
local old=a.QueueSince
quick(a,"Quick","SingleLane")
quick(a,"Practice","Arena",0,old)
step()
assert(a.QueueSize==0 and a.QueueMode=="Any" and a.QueueCount==1 and not a.QueuePad)
assert(lobby.WaitingArena2==1 and lobby.WaitingSingleLane2==0)
quick(b,"Quick","Any")
step()
assert(started and started.mode=="Arena" and #started.users==2 and a.PreviousFilter=="Any")
reset()
now+=1
service.exit(a,{action="Search",mode="Arena",size=2})
step()
assert(a.QueueMode=="Any" and a.QueueSize==0)
remotes.Leave(a)
now+=1
for _,p in {a,b,c,d} do quick(p,"Quick","Any") end
step()
assert(started and started.mode=="SingleLane" and #started.users==4)
reset()
now+=1
enter(b,"SingleLane2_2")
quick(a,"Quick","SingleLane")
step()
assert(started and started.mode=="SingleLane" and started.users[2]==2 and started.users[1]==1)
reset()
now+=1
enter(a,"SingleLane6_2")
enter(b,"Arena4_1")
step()
local since=a.QueueSince
assert(lobby.WaitingSingleLane6Red==1 and lobby.WaitingArena4==1)
quick(a,"Alternative","Arena",4,since)
seated(a,"SingleLane6_2")
now+=16
quick(a,"Alternative","Arena",4,old)
quick(a,"Alternative","Arena",8,since)
seated(a,"SingleLane6_2")
quick(a,"Alternative","Arena",4,since)
step()
assert(not a.QueuePad and not a.QueueSide and not lobby.SingleLane6_2 and a.QueueMode=="Arena" and a.QueueCount==2)
now+=31
quick(a,"Expand","Any",0,since)
assert(a.QueueSize==4)
quick(a,"Expand","Any",0,a.QueueSince)
step()
assert(a.QueueSize==0 and a.QueueMode=="Any" and not started)
remotes.Leave(a)
remotes.Leave(b)
now+=1
a.PartyId,b.PartyId,c.PartyId="trio","trio","trio"
quick(a,"Quick","SingleLane")
step()
assert(a.PartyReady==1 and a.PartyTotal==3 and a.QueueMessage and b.PartyHint)
quick(b,"Quick","Any")
enter(c,"SingleLane4_1")
step()
assert(not started and a.QueueMessage=="Выберите формат с большим числом мест")
now+=31
quick(a,"Practice","SingleLane",0,a.QueueSince)
assert(not started and a.QueueStatus=="Searching")
remotes.Leave(b)
free(a);free(b);free(c)
for _,p in {a,b,c} do p.PartyId="" end
for _,mode in {"SingleLane","Arena"} do
	now+=1
	quick(a,"Quick","Any")
	step()
	now+=31
	quick(a,"Practice",mode,0,a.QueueSince)
	assert(started and started.training==shared.Config.MatchSizes.Training[mode] and #started.group==1)
	reset()
end
print("PASS quick remotes: 2 and 4 solo, repeat, circle mix, stale actions, expansion, trio, both practice offers")

-- Fail while a party is waiting. A delayed client request cannot mask the
-- failure, pin the avatars, or enroll the group when storage recovers.
a.PartyId,b.PartyId="duo","duo"
enter(a,"SingleLane6_1"); enter(b,"SingleLane6_3"); step()
assert(a.QueueCount==2 and b.QueueCount==2)
paused=true
step()
assert(lobby.RewardsPaused and not lobby.SingleLane6_1 and not lobby.SingleLane6_3)
free(a); free(b)
a.PartyId,b.PartyId="",""
now+=1
for _,mode in {"Any","Arena","SingleLane"} do
	quick(a,"Quick",mode)
	free(a)
end
for _,seat in {"Arena2_1","SingleLane2_1"} do
	enter(a,seat); step(); free(a); assert(not lobby[seat])
end
service.exit(b,{action="Quick",mode="Arena",size=2})
service.exit(c,{action="Search",mode="SingleLane",size=2,side="Red"})
step()
assert(not b.SearchAfterLoad and not c.SearchAfterLoad and not started)
free(a);free(b);free(c)
for mode,size in shared.Config.MatchSizes.Training do
	enter(d,mode.."Training"); step()
	assert(started and started.mode==mode and started.training==size and started.group[1]==d)
	reset()
end
enter(a,"Arena2_1");step();free(a)
paused=false
step();free(a)
assert(not lobby.RewardsPaused and not started)
quick(a,"Quick","Any"); quick(b,"Quick","Any"); step()
assert(started and started.mode=="Arena" and not started.training)
reset()
print("PASS storage pause releases party seats, blocks circles, quick and repeated searches, allows training and explicit resumption")
