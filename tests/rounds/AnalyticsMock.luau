--!nocheck
-- Executes the actual gateway with two isolated servers, their real session
-- handoff, and the in-memory Studio adapter. No Roblox endpoints involved.
local Core=require("../src/server/Services/AnalyticsCore")
local Combat=require("../src/server/Services/CombatMetrics")
local clock=100000
local workspace={GetServerTimeNow=function() return clock end}
local function signal()
	local s={}
	function s:Connect(fn) assert(not self.callback);self.callback=fn end
	function s:fire(...) self.callback(...) end
	return s
end
local ticket="3F8BA2A4-DA6A-4FED-999C-13B70542FA44"
local serial=0
local function guid()
	serial+=1
	return string.format("%08X-DA6A-4FED-999C-13B70542FA44",serial)
end
local user=82345678
local function server(data,live,healthy)
	local os={clock=function() return clock end}
	local remote={OnServerEvent=signal()}
	local Instance={new=function(kind) assert(kind=="RemoteEvent");return remote end}
	local script={Parent={AnalyticsCore=Core,CombatMetrics=Combat},SetAttribute=function() end}
	local require=function(m) return m end
	local task={spawn=function() end}
	local player={UserId=user,Name="PrivateName",PartyId="",GetJoinData=function()
		return if data then {SourceGameId=111,SourcePlaceId=222,TeleportData=data} else {}
	end,GetAttribute=function(_,key) return ({HeroId="Guy",InVillage=true})[key] end,GetNetworkPing=function() return .123 end}
	local players={PlayerAdded=signal(),PlayerRemoving=signal(),GetPlayers=function() return {player} end,
		GetPlayerByUserId=function(_,id) return if id==user then player else nil end}
	local Enum={AnalyticsCustomFieldKeys={CustomField01={Name="A"},CustomField02={Name="B"},CustomField03={Name="C"}},
		AnalyticsEconomyFlowType={Sink=1,Source=2},AnalyticsEconomyTransactionType={Shop={Name="Shop"},Gameplay={Name="Gameplay"}}}
	local liveCalls,ends=0,0
	local function deliver(_,_,name)
		liveCalls+=1
		if name=="MatchEnd" then ends+=1 end
		if not healthy then error("no analytics") end
	end
	local game={Players=players,GameId=111,PlaceId=222,PlaceVersion=77,HttpService={GenerateGUID=guid},
		ReplicatedStorage={Shared={Config={HeroConfig={Heroes={Guy=true}}}}},
		RunService={IsStudio=function() return not live end},
		AnalyticsService={LogCustomEvent=deliver,LogEconomyEvent=deliver,LogOnboardingFunnelStepEvent=deliver,LogFunnelStepEvent=deliver}}
	function game:GetService(key) assert(live or key~="AnalyticsService");return assert(self[key],key) end
	function game:BindToClose(fn) self.close=fn end
	local service=(function()
-- LOAD GameAnalytics
	end)()
	service.start()
	service.start()
	local function event(key,payload) service.event(player,key,payload) end
	local function report(key,value,epoch) remote.OnServerEvent:fire(player,key,value,epoch) end
	local function count(name,kind)
		local n=0
		for _,e in service.inspect().events do
			assert(#e.fields==3)
			for _,v in e.fields do assert(not v:find(player.Name) and not v:find(tostring(user)) and not v:find(ticket)) end
			if e.name==name and (not kind or e.fields[3]==kind) then n+=1 end
		end
		return n
	end
	return {api=service,event=event,client=report,count=count,p=player,close=game.close,
		join=function() local p=table.clone(player);p.UserId+=1;players.PlayerAdded:fire(p);return p end,
		leave=function() players.PlayerRemoving:fire(player) end,requests=function() return liveCalls end,
		completed=function() return ends end}
end

local early=server()
early.event("Loaded",{new=true,games=0})
assert(early.count("Onboarding")==0)
early.client("Device","Phone")
early.client("Village")
assert(early.count("Onboarding")==3 and early.api.inspect().events[1].fields[2]=="Phone-v77")
local quick=server()
quick.client("Village")
quick.event("Queue",{mode="Any",size=0,bots=false,source="Quick"})
clock+=30
quick.event("Switch","Training")
quick.event("Queue",{mode="Arena",size=4,bots=true,source="Practice"})
quick.leave()
assert(quick.count("SearchSource","Quick")==1 and quick.count("SearchEnd","Training")==1)
assert(quick.count("NoBattle","Waiting")==1 and quick.count("SearchSource","Practice")==1)
local missed=server()
missed.event("Loaded",{new=true,games=0})
missed.leave()
assert(missed.count("Onboarding")==2)
local a=server()
a.client("Device","Tablet")
a.client("Village")
a.event("Loaded",{new=true,games=0})
a.event("Queue",{mode="SingleLane",size=6,side="Red",bots=false})
a.event("Queue",{mode="SingleLane",size=6,side="Red",bots=false})
clock+=15
a.event("Matched")
a.event("Matched")
local transfer={ticket=ticket,mode="SingleLane"}
transfer.traces=a.api.pack({a.p},transfer)
a.leave()
assert(a.count("Onboarding")==6 and a.count("Search","Solo-Red")==1 and a.count("SearchEnd","Matched")==1)
assert(a.count("Transfer","Match")==1 and a.count("Departure")==0 and a.api.inspect().online==0)
local b=server(transfer)
b.event("Loaded",{new=false,games=0})
assert(b.count("Transfer","Match")==1)
local row={GetAttribute=function(_,key) return ({TeamId="Red",Won=true,Assists=2,Kills=3,Deaths=1,Damage=315})[key] end}
local function round(s,n,bots)
	clock+=10
	s.event("Draft",{round=n,mode=if bots then "Arena" else "SingleLane",size=if bots then 4 else 6,bots=bots})
	s.event("Chosen")
	s.event("Chosen")
	s.event("Spawn")
	s.api.begin(n,if bots then "Arena" else "SingleLane",clock)
	s.event("Battle")
	s.client("Results",nil,n)
	s.client("Lesson",0,n)
	if bots then s.client("Lesson",2,n);s.client("Lesson",5,n) end
	clock+=50
	for _=1,1000 do Combat.attack(user,clock);Combat.received(user,1,0) end
	Combat.death(user,clock,false)
	s.event("Finish",{seconds=50,reason=if bots then "Time" else "Throne",row=row})
	s.api.finish(n,user)
	s.client("Results",nil,n-1)
	s.client("Results",nil,n)
	s.client("Results",nil,n)
	s.event("Voted");s.event("Voted")
	s.api.reset()
end
round(b,1,false)
assert(b.count("Onboarding")==5 and b.count("FirstAttack")==1 and b.count("DamageTaken")==1)
assert(b.count("Lesson")==0 and b.count("ResultsViewed")==1 and b.count("Replay")==1)
local grant={id=ticket.."/1",hero="Guy",daily=1,achievements=1,cosmetics=1,
	before={xp=400,level=2,coins=45,rank=1,mastery=1},after={xp=560,level=3,coins=120,rank=1,mastery=2}}
for _,kind in {"Queued","Saved","Saved","Duplicate","Duplicate"} do b.event(kind,grant) end
b.event("Cosmetic",{spent=60,balance=60})
b.event("Failure",{stage="Profile",attempt=10})
b.event("Memory","Route")
b.client("Health",{1.4,5})
assert(b.count("Save")==3 and b.count("Reward")==1 and b.count("Tokens")==2 and b.count("Progress")==6)
assert(b.count("Storage")==2 and b.count("NetworkMs")==1 and b.count("AssetErrors")==1)
round(b,2,true)
round(b,3,false)
assert(b.count("FirstBattleSeconds")==1 and b.count("NextBattleSeconds")==1)
assert(b.count("Battles")==3 and b.count("MatchStart")==3 and b.count("MatchEnd")==3)
assert(b.count("Lesson")==6 and b.count("FightDelay")==1 and b.count("Win")==3)
assert(b.api.inspect().errors==0 and b.api.inspect().dropped==0)
local c=server()
c.event("Loaded",{new=false,games=0})
round(c,1,true)
round(c,2,false)
assert(c.count("TrainingToPvP")==2 and c.count("FirstPvP","Trained")==1)
c.event("Draft",{round=3,mode="Arena",size=2,bots=false})
c.event("Battle")
c.api.begin(3,"Arena",clock)
Combat.death(user,clock+2,false)
c.leave()
assert(c.count("AfterDeath")==1 and c.count("Departure","Battle")==1)
local multi=server()
local second=multi.join()
local group={multi.p,second}
multi.api.begin(1,"Arena",clock)
for _,p in group do
	multi.api.event(p,"Draft",{round=1,mode="Arena",size=2,bots=false})
	multi.api.event(p,"Battle")
end
for _,p in group do multi.api.event(p,"Finish",{seconds=50,reason="Time",row=row}) end
multi.api.finish(1,user)
assert(multi.count("RoundStart")==1 and multi.count("RoundEnd","Time")==1)
assert(multi.count("MatchStart")==2 and multi.count("MatchEnd")==2)
local d=server()
d.event("Queue",{mode="Arena",size=8,bots=false})
d.leave()
assert(d.count("SearchEnd","Left")==1)
local e=server(nil,true)
e.event("Loaded",{new=true,games=0})
e.event("Queued",grant);e.event("Saved",grant)
e.event("Draft",{round=4,mode="SingleLane",size=10,bots=false})
e.event("Battle")
e.close()
assert(e.requests()>=7 and e.api.inspect()==nil)
print("PASS analytics Studio-only sink, two servers, three rounds, lesson, death, disconnect, receipt replay, API outage")

-- Each mock minute has 1,000 contacts. The sink and limiter use virtual
-- time, while the caller times the full observation path with the CLI clock.
local function load(healthy)
	local s=server(nil,true,healthy)
	local elapsed={}
	for n=1,30 do
		local start=os.clock()
		round(s,n,false)
		elapsed[n]=(os.clock()-start)*1000
	end
	assert(s.completed()==30 and s.api.inspect()==nil)
	local count=s.requests()
	clock+=61
	for _=1,10000 do s.event("ReturnAttempt") end
	assert(s.requests()-count==140,"single-player rolling send cap")
	clock+=60
	s.event("ReturnAttempt")
	assert(s.requests()-count==141,"limiter failed to reopen")
	table.sort(elapsed)
	print("PASS analytics load",healthy,count,s.completed(),elapsed[15],elapsed[29],elapsed[30])
	return count
end
print("analytics columns: healthy attempts match_end_attempts p50_ms p95_ms max_ms")
assert(load(true)==load(false))
