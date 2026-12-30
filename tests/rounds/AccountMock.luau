--!nocheck
-- Real service and storage adapter with virtual time, isolated server processes,
-- and shared fake services. No Roblox API or live player records are touched.
local Shared={Game={
	AccountProfile=require("../src/shared/Game/AccountProfile"),
	AccountProgress=require("../src/shared/Game/AccountProgress"),
	AccountPreferences=require("../src/shared/Game/AccountPreferences"),
}}
local Profile=Shared.Game.AccountProfile
local completion=require("../src/server/Services/RoundContribution")
local function require(v) return assert(v) end
local function signal()
	local s={}
	function s:Connect(f) self.run=f end
	return s
end
local now=0
local os={clock=function() return now end,time=function() return 1798761600+math.floor(now) end}
local workspace={GetServerTimeNow=function() return 1798761600+now end,GetAttribute=function() return nil end}
local jobs={}
local task={}
local function enqueue(f,delay,timer,...)
	local args=table.pack(...)
	local co=coroutine.create(function() f(table.unpack(args,1,args.n)) end)
	jobs[co]={at=now+delay,timer=timer}
	return co
end
function task.defer(f,...) return enqueue(f,0,false,...) end
function task.delay(t,f,...) return enqueue(f,t,true,...) end
function task.cancel(co) jobs[co]=nil end
function task.wait(t) return coroutine.yield(t) end
local function pump(untilTime)
	local steps=0
	while true do
		local earliest,worker=nil,false
		for co,job in jobs do
			if not job.timer then worker=true end
			if not earliest or jobs[earliest].at>job.at then earliest=co end
		end
		if not earliest or (not untilTime and not worker) or (untilTime and jobs[earliest].at>untilTime) then break end
		now=jobs[earliest].at
		jobs[earliest]=nil
		local ok,dt=coroutine.resume(earliest)
		assert(ok,if not ok then tostring(dt).."\n"..debug.traceback(earliest) else nil)
		if coroutine.status(earliest)~="dead" then jobs[earliest]={at=now+dt} end
		steps+=1
		assert(steps<200000,"worker stuck")
	end
	if untilTime then now=untilTime end
end
local function advance(dt) pump(now+dt) end
local function drain() pump(nil) end
local function warn(_) end
local Enum={DataStoreRequestType={StandardRead="Read",StandardWrite="Write"}}
local function storage()
	table.clear(jobs)
	now=0
	local db={reads=0,writes=0,commits=0,failedReads=0,failedWrites=0,failedCommits=0,
		budget=100, data={version=1,accountXP=400,coins=45}}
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
		local function calculate()
			local value,ids,meta=transform(self.data,{GetMetadata=function() return {keep=true} end})
			assert(#ids==1 and ids[1]==17 and meta.keep)
			return value
		end
		local nextData=calculate()
		if self.interleave and not nextData.pending then
			local hook=self.interleave; self.interleave=nil
			local previous=self.data
			hook()
			if self.data~=previous then nextData=calculate() end
		end
		if not nextData.pending and self.failedCommits>0 then
			self.failedCommits-=1
			error("commit outage")
		end
		self.data=nextData
		if not nextData.pending then self.commits+=1 end
		if (self.lostCommit and not nextData.pending) or (self.lostStage and nextData.pending) then
			self.lostCommit,self.lostStage=false,false
			error("ACK lost")
		end
		return self.data
	end
	local map={}
	function map:GetAsync(key)
		assert(key=="User_17")
		if self.offline then error("relay offline") end
		return if self.expiration and now<self.expiration then self.data else nil
	end
	function map:UpdateAsync(key,transform,ttl)
		assert(ttl>0 and ttl<=3888000)
		local result=transform(self:GetAsync(key))
		if result then self.data,self.expiration=result,now+ttl end
		return result
	end
	db.map=map
	return db
end
local function server(db,studio)
	local s={messages={},events={},studio=studio}
	local players={PlayerAdded=signal(),PlayerRemoving=signal()}
	function players:GetPlayers() return if s.user then {s.user} else {} end
	local remote={OnServerEvent=signal()}
	function remote:FireClient(p,view)
		assert(p==s.user)
		assert(view.receipts==nil and view.pending==nil)
		table.insert(s.messages,view)
	end
	local Instance={new=function(class)
		if class=="DataStoreGetOptions" then return {} end
		assert(class=="RemoteEvent");return remote
	end}
	local services={Players=players,ReplicatedStorage={Shared=Shared},RunService={IsStudio=function() return studio end},
		MemoryStoreService={GetHashMap=function(_,name) assert(not studio and name=="ShinobiProfileRelay/v1");return db.map end},
		DataStoreService={
			GetDataStore=function(_,name) assert(name=="ShinobiProfiles" and not studio);return db end,
			GetRequestBudgetForRequestType=function(_,kind) assert(kind=="Read" or kind=="Write");return db.budget end,
		}}
	local game={GameId=10,GetService=function(_,id) return assert(services[id]) end}
	function game:BindToClose(f) self.shutdown=f end
	local script={Parent={RoundContribution=completion}}
	script.Parent.AccountStore=(function()
-- MODULE AccountStore
	end)()
	local service=(function()
-- MODULE AccountService
	end)()
	s.service=service
	function s:join()
		self.user={UserId=17,Parent=players,GetAttribute=function(_,name) return name=="InVillage" end}
		players.PlayerAdded.run(self.user)
	end
	function s:leave()
		players.PlayerRemoving.run(self.user)
		self.user.Parent=nil
		self.user=nil
	end
	function s:close() task.defer(game.shutdown) end
	function s:send(...) remote.OnServerEvent.run(self.user,...) end
	function s:view() return self.messages[#self.messages] end
	function s:event(name)
		local n,payload=0,nil
		for _,e in self.events do if e.name==name then n+=1;payload=e.payload end end
		return n,payload
	end
	service.start(function(p,event,payload)
		assert(p==s.user)
		table.insert(s.events,{name=event,payload=payload})
		if s.brokenObserver then error("telemetry offline") end
	end)
	s:join()
	return s
end
local folder={MatchId="m1",RoundId=1,GetAttribute=function(self,key) return self[key] end}
local board={{userId=17,hero="Neji",won=true,kills=0,deaths=1,assists=5,damage=100,
	draw=false,objectives=1,defense=1,distinct=1,eligible=true}}
local function finish(s,match,round,mode)
	folder.MatchId,folder.RoundId=match or "m1",round or 1
	s.service.finish(folder,mode or "SingleLane",if mode=="Arena" then "Time" else "Throne",board)
end
local function verify(db)
	local p=db.data
	assert(not p.pending and p.progress.xp==560 and p.progress.coins==120 and p.modes.SingleLane.games==1)
	assert(#p.history==1 and p.history[1].id=="m1/1" and p.receipts["m1/1"]==1798761600)
	assert(p.progress.mastery.Neji==80 and p.progress.achievements.sentinel==2 and p.progress.achievements.support==3)
	assert(p.progress.days[tostring(math.floor(1798761600/86400))].values.play==1)
end
do
	local db=storage()
	db.failedReads=4
	local s=server(db)
	drain()
	assert(s:view().status=="Unavailable" and db.writes==0 and db.data.coins==45)
	s:send("Equip","Wind")
	s:send("Preference","FavoriteHero","Neji",true)
	drain()
	assert(db.writes==0)
	s:send("Read");drain()
	assert(s:view().status=="Ready" and s:view().coins==45 and db.writes==0)
	for _=1,50 do s:send("Read") end
	assert(db.reads==5)
	print("PASS failed loading, no default overwrite, user retry and throttled reads")
	local sent=#s.messages
	for mode,size in {SingleLane=2,Arena=4} do
		workspace.GetAttribute=function(_,key) return if key=="TrainingSize" then size else nil end
		finish(s,"m1",1,mode);drain()
		assert(db.writes==0 and #s.messages==sent and db.data.coins==45)
	end
	workspace.GetAttribute=function() return nil end
	print("PASS no competitive settlement for training, including a valid winning score")
	db.failedWrites,db.lostCommit=2,true
	finish(s);finish(s)
	assert(db.writes==0 and s:view().saving)
	drain()
	local m=s:view()
	assert(db.writes==5 and m.status=="Ready" and m.result.accountXP==160 and m.coins==120 and m.modes.SingleLane.games==1)
	assert(m.result.roundId==1 and #m.history==1 and #m.result.milestones==1)
	finish(s);drain()
	assert(s:view().coins==120 and db.data.progress.xp==560 and s:event("Duplicate")==3)
	assert(s:event("Queued")==1 and db.writes==5)
	print("PASS async save, errors before and after commit, duplicate calls, private receipt after persistence")
	local before=db.writes
	for _=1,10 do s:send("Claim",9999);s:send("Equip","Neji/30");s:send("Preference","Gold","",40000) end
	drain()
	assert(db.writes==before and db.data.progress.coins==120)
	advance(2)
	s:send("Preference","FavoriteHero","Guy",true)
	s:send("Preference","FavoriteHero","Neji",true)
	s:send("Preference","Pin1","Neji","NejiSpin")
	s:send("Preference","Reset","Neji",true)
	s:send("Preference","Pin2","Neji","NejiPalm")
	s:send("Equip","Wind")
	s:leave();s:join();drain()
	assert(db.writes==before+2 and db.data.preferences.favoriteHero=="Neji")
	assert(db.data.preferences.loadouts.Neji.Pin1==nil and db.data.preferences.loadouts.Neji.Pin2=="NejiPalm")
	assert(s:view().coins==60 and s:view().equipped=="Wind")
	print("PASS remote validation, merged layout/reset and cosmetic change across quick reconnect")
	advance(2)
	s:send("Preference","MeleeButtonSize","","Large")
	s:close();drain()
	assert(db.data.preferences.settings.MeleeButtonSize=="Large")
	local stored=db.data
	local isolated=server(db,true)
	drain()
	assert(isolated:view().coins==0)
	finish(isolated);drain()
	assert(isolated:view().coins==75 and db.data==stored and db.data.progress.coins==60)
	print("PASS shutdown flush and isolated Studio backend")
end
do
	local db=storage()
	local home=server(db);drain()
	home:send("Preference","Language","","unknown")
	home:send("Preference","Language","Neji","fr")
	drain()
	assert(db.writes==0 and home:view().preferences.settings.Language==nil)
	home:send("Preference","Language","","fr")
	home:send("Preference","Language","","zh-tw")
	home:send("Preference","MeleeButtonHeight","","Middle")
	home:send("Preference","ReplayTutorialArena","",true)
	db.failedWrites=2
	home:leave()
	drain()
	local away=server(db);drain()
	local p=away:view().preferences.settings
	assert(p.Language=="zh-tw" and p.MeleeButtonHeight=="Middle" and p.ReplayTutorialArena==true)
	away:send("Preference","Language","","auto")
	away:leave();drain()
	local returned=server(db);drain()
	assert(returned:view().preferences.settings.Language=="auto")
	assert(returned:view().preferences.settings.MeleeButtonHeight=="Middle")
	print("PASS language whitelist, latest choice, failed writes, rejoin, auto and untouched controls")
end
for _,n in {1,3,10,25,70} do
	local db=storage()
	local s=server(db);drain()
	db.failedWrites=n
	finish(s);advance(.5)
	assert(s:view().saving and s:view().retrying and not s:view().result and s.service.metrics().waiting==1)
	if n==10 then advance(179.5);s:send("Read") end
	drain()
	verify(db)
	if n==10 then
		advance(180);s:send("Read");drain()
		verify(db)
		assert(s:view().status=="Ready" and s:view().coins==120 and s:view().modes.SingleLane.games==1)
	end
	assert(db.writes==n+2 and s.service.metrics().waiting==0 and s:event("Saved")==1)
	local _,saved=s:event("Saved")
	assert(saved.id=="m1/1" and saved.before.xp==400 and saved.after.xp==560 and saved.after.coins==120)
	assert(saved.hero=="Neji" and saved.daily==1 and saved.achievements==2 and saved.cosmetics==1 and saved.after.mastery==1)
	assert(s:view().result.roundId==1 and not s:view().saving and not s:view().retrying)
	print("PASS consecutive errors",n,"then 560 XP, 120 tokens, 1 game, no phantom confirmation")
end
do
	local db=storage()
	local s=server(db);drain()
	db.lostStage=true
	finish(s);advance(.5)
	assert(db.data.pending.matches[1].id=="m1/1" and db.data.progress.coins==45)
	drain();verify(db)
	assert(s:event("Saved")==1)
	print("PASS ambiguous journal write, original id, treasury and daily/achievement rewards")
end
do
	local db=storage()
	local s=server(db);drain()
	db.failedCommits=math.huge
	finish(s);advance(0)
	assert(s.service.metrics().durable==1 and db.data.pending and not s:view().result)
	s:leave();s:close();drain()
	assert(now<=26 and db.data.pending and db.data.progress.xp==400)
	advance(9*86400)
	db.failedCommits=0
	local recovered=server(db);drain()
	verify(db)
	assert(recovered:view().coins==120 and recovered:event("Saved")==1)
	assert(recovered:view().daily[1].value==0 and db.data.history[1].at==1798761600)
	recovered:leave();drain()
	assert(next(jobs)==nil)
	print("PASS shutdown after journal commit, recovery nine days later on a different server, no timer leaks")
end
do
	local db=storage()
	local home=server(db);drain()
	db.failedWrites=math.huge
	finish(home);home:leave();home:close();drain()
	assert(now<=26 and db.writes<35 and db.map.data.matches[1].id=="m1/1")
	assert(home.service.metrics().failures.Shutdown==1 and db.data.accountXP==400)
	db.failedWrites=0
	local away=server(db);drain()
	verify(db)
	assert(away:event("Saved")==1 and #db.map.data.matches==0)
	print("PASS DataStore offline at shutdown, secondary copy recovered and cleared after durable commit")
end
do
	local db=storage()
	local home=server(db);drain()
	local away=server(db);drain()
	finish(home);home:leave();drain()
	assert(away:view().coins==45)
	advance(10);verify(db)
	assert(away:view().coins==120 and away:view().modes.SingleLane.games==1)
	print("PASS destination read raced source save, refreshed without manual open")
end
do
	local db=storage()
	local first=server(db)
	local second=server(db)
	drain()
	db.interleave=function()
		finish(second,"m2",1,"Arena")
		task.wait(.1)
	end
	finish(first);drain()
	local p=db.data
	assert(p.modes.SingleLane.games==1 and p.modes.Arena.games==1 and #p.history==2 and not p.pending)
	assert(p.progress.xp==708 and p.progress.mastery.Neji==154)
	assert(first:event("Saved")+second:event("Saved")==2)
	assert(first:event("Duplicate")==1)
	local coins=p.progress.coins
	finish(first);finish(second,"m2",1,"Arena");drain()
	assert(db.data.progress.coins==coins and db.data.progress.xp==708)
	print("PASS two real workers, conflict inside UpdateAsync, simultaneous rewards, no duplicate effects")
end
do
	local db=storage()
	db.data.coins=120
	local s=server(db);drain()
	s.brokenObserver=true
	db.failedCommits=11
	s:send("Equip","Wind")
	advance(1)
	assert(s:view().purchasing and s:view().retrying and s:view().coins==120 and db.data.progress.coins==120)
	s:send("Equip","Ice")
	s:send("Preference","MeleeButtonSize","","Large")
	drain()
	assert(db.data.progress.coins==60 and db.data.progress.purchased.Wind and not db.data.progress.purchased.Ice)
	assert(db.data.preferences.settings.MeleeButtonSize=="Large" and s:event("Cosmetic")==1)
	assert(not s:view().purchasing and not s:view().retrying)
	print("PASS outage during cosmetic purchase, new edit during retry, broken analytics observer")
end
do
	local db=storage()
	local s=server(db);drain()
	db.budget=0
	db.map.offline=true
	finish(s);advance(30)
	assert(db.writes==0 and s.service.metrics().failures.Budget>0 and s.service.metrics().failures.Relay>0)
	assert(s:view().retrying and not s:view().result)
	db.budget=10;drain();verify(db)
	print("PASS zero budget plus relay outage, no calls over budget, recovery in original process")
end
do
	local db=storage()
	db.data=nil
	local s=server(db);drain()
	local _,one=s:event("Loaded")
	assert(one.new and db.data.progress.xp==0)
	local t=server(db);drain()
	local _,two=t:event("Loaded")
	assert(not two.new and not two.trained)
	s:leave();t:leave();drain()
	assert(next(jobs)==nil)
	print("PASS atomic first visit marker across teleport, no residual timers")
end
do
	local db=storage()
	local original={version=99,future={coins=4321}}
	db.data=original
	local s=server(db);drain()
	assert(s:view().status=="Unavailable" and s:event("Loaded")==0 and db.writes==0)
	s:send("Equip","Wind");s:send("Preference","FavoriteHero","Guy",true)
	s:leave();drain()
	assert(db.data==original and db.writes==0 and next(jobs)==nil)
	print("PASS future profile schema left untouched, no default on read failure")
end
do
	local db=storage()
	db.data.coins=120
	local s=server(db);drain()
	db.lostCommit=true
	s:send("Equip","Wind");drain()
	assert(s:view().equipped=="Wind" and s:view().coins==60 and db.data.progress.purchased.Wind)
	s:leave();drain()
	local other=server(db);drain()
	assert(other:view().coins==60 and other:view().equipped=="Wind")
	print("PASS cosmetic commit ACK lost, single charge after retry and cross-server read")
end
do
	local db=storage()
	local s=server(db);drain()
	db.failedWrites=math.huge
	db.map.offline=true
	finish(s);s:close();drain()
	local stats=s.service.metrics()
	assert(now>=25 and now<26 and stats.failures.Shutdown==1 and stats.waiting==1 and stats.durable==0)
	assert(not s:view().result and s:view().retrying and db.data.accountXP==400 and not db.map.data)
	print("PASS full outage to shutdown reports unconfirmed loss risk, never pretends to save")
end
do
	local db=storage()
	db.data.coins=120
	local s=server(db);drain()
	for i=1,60 do
		s:send("Equip",if i%2==0 then "Plain" else "Wind")
		advance(1)
	end
	assert(db.writes<=20 and db.data.progress.coins==60)
	local before=db.writes
	finish(s);advance(.25)
	assert(db.writes==before+2 and s:view().result and db.data.progress.coins==135)
	print("PASS 60 rapid cosmetic requests stay within 20 writes, match result bypasses edit delay")
end
