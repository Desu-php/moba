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
local Enum={DataStoreRequestType={StandardRead="Read",StandardWrite="Write",StandardList="List",StandardRemove="Remove"}}
local sequence=0
local function guid()
	sequence+=1
	return string.format("%08x-0000-4000-8000-000000000000",sequence)
end
local function pages(rows,n)
	local page={IsFinished=#rows<=n}
	local start=1
	function page:GetCurrentPage()
		local items={}
		for i=start,math.min(start+n-1,#rows) do table.insert(items,rows[i]) end
		return items
	end
	function page:AdvanceToNextPageAsync()
		assert(not self.IsFinished)
		start+=n
		self.IsFinished=start+n-1>=#rows
	end
	return page
end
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
	function map:ListItemsAsync(n)
		local value=self:GetAsync("User_17")
		return pages(if value then {{key="User_17",value=value}} else {},n)
	end
	db.map=map
	db.lease={}
	function db.lease:UpdateAsync(key,transform,ttl)
		if map.offline then error("lease unavailable") end
		assert(key=="owner")
		local value=transform(if self.expires and self.expires>now then self.owner else nil)
		if value then self.owner,self.expires=value,now+ttl end
		return value
	end
	db.outbox={items={},puts=0,removed=0,lists=0}
	function db.outbox:SetAsync(key,value,ids)
		if self.offline or db.failedWrites>0 then error("journal offline") end
		assert(#key<=50 and string.match(key,"^User_"..ids[1].."_") and not self.items[key])
		self.items[key]=value
		self.puts+=1
		if self.lost then self.lost=false;error("stored but response lost") end
		return "version"
	end
	function db.outbox:GetAsync(key,options)
		assert(options.UseCache==false)
		if self.offline then error("outbox unavailable") end
		return self.items[key]
	end
	function db.outbox:RemoveAsync(key)
		if self.offline then error("cleanup unavailable") end
		self.removed+=1
		self.items[key]=nil
		if self.lostCleanup then self.lostCleanup=false;error("cleanup ACK lost") end
	end
	function db.outbox:ListKeysAsync(prefix,n,cursor,exclude)
		assert(prefix=="User_" and exclude and not cursor)
		if self.offline then error("listing unavailable") end
		self.lists+=1
		local list={}
		for key in self.items do table.insert(list,{KeyName=key}) end
		table.sort(list,function(a,b) return a.KeyName<b.KeyName end)
		return pages(list,n)
	end
	function db:SetAsync(key,value)
		assert(string.match(key,"^Health_") and type(value)=="number")
		self.probes=(self.probes or 0)+1
		if self.probeDelay then task.wait(self.probeDelay) end
		if self.failedWrites>0 or self.probeDown then error("write probe unavailable") end
		return "version"
	end
	return db
end
local function server(db,studio)
	local s={messages={},events={},studio=studio,members={}}
	local players={PlayerAdded=signal(),PlayerRemoving=signal()}
	function players:GetPlayers()
		local list={}
		for _,p in s.members do table.insert(list,p) end
		return list
	end
	local remote={OnServerEvent=signal()}
	function remote:FireClient(p,view)
		assert(p==s.members[p.UserId])
		assert(view.receipts==nil and view.pending==nil)
		table.insert(s.messages,view)
	end
	local Instance={new=function(class)
		if class=="DataStoreGetOptions" then return {} end
		assert(class=="RemoteEvent");return remote
	end}
	local services={Players=players,ReplicatedStorage={Shared=Shared},RunService={IsStudio=function() return studio end},
		HttpService={GenerateGUID=guid},
		MemoryStoreService={GetHashMap=function(_,name)
			assert(not studio)
			if name=="ShinobiProfileSweep/v1" then return db.lease end
			assert(name=="ShinobiProfileRelay/v1")
			return db.map
		end},
		DataStoreService={
			GetDataStore=function(_,name)
				assert(not studio)
				if name=="ShinobiMatchJournal" then return db.outbox end
				assert(name=="ShinobiProfiles")
				return db
			end,
			GetRequestBudgetForRequestType=function(_,kind)
				assert(kind=="Read" or kind=="Write" or kind=="List" or kind=="Remove")
				return db.budget
			end,
		}}
	local game={GameId=10,JobId=guid(),GetService=function(_,id) return assert(services[id]) end}
	function game:BindToClose(f) self.shutdown=f end
	local script={Parent={RoundContribution=completion}}
	script.Parent.AccountStore=(function()
-- MODULE AccountStore
	end)()
	script.Parent.AccountRecovery=(function()
-- MODULE AccountRecovery
	end)()
	local service=(function()
-- MODULE AccountService
	end)()
	s.service=service
	function s:join(id)
		local p={UserId=id or 17,Parent=players,GetAttribute=function(_,name) return name=="InVillage" end}
		self.members[p.UserId]=p
		if not id then self.user=p end
		players.PlayerAdded.run(p)
	end
	function s:leave()
		players.PlayerRemoving.run(self.user)
		self.members[self.user.UserId]=nil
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
		assert(p==s.members[p.UserId])
		table.insert(s.events,{name=event,payload=payload})
		if s.brokenObserver then error("telemetry offline") end
	end)
	if not db.empty then s:join() end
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
	assert(recovered.service.metrics().workers==0)
	recovered:close();drain()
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
-- Delay a single real adapter request, either before the write or after the
-- journal took effect. The second server has independent workers and timers.
local function hang(db,seconds,request,lateAck)
	local update=db.UpdateAsync
	local calls=0
	function db:UpdateAsync(key,transform)
		calls+=1
		local delayed=calls==request
		if delayed and not lateAck then task.wait(seconds) end
		local result=update(self,key,transform)
		if delayed and lateAck then task.wait(seconds) end
		return result
	end
end
local function slowRelay(db,seconds)
	local update=db.map.UpdateAsync
	local stats={calls=0,active=0,peak=0}
	function db.map:UpdateAsync(key,transform,ttl)
		if ttl>1 then
			stats.calls+=1
			stats.active+=1
			stats.peak=math.max(stats.peak,stats.active)
			task.wait(seconds)
			stats.active-=1
		end
		return update(self,key,transform,ttl)
	end
	return stats
end
do
	local db=storage()
	local s=server(db);drain()
	hang(db,35,1,false)
	local relay=slowRelay(db,.1)
	finish(s);advance(0);s:close()
	advance(24.99)
	assert(not s.service.metrics().failures.Shutdown)
	advance(.01)
	local stats=s.service.metrics()
	assert(stats.failures.Shutdown==1 and stats.waiting==1 and stats.durable==0)
	assert(s:event("Saved")==0 and not s:view().result and db.writes==0)
	assert(relay.calls==1 and db.map.data.matches[1].id=="m1/1")
	table.clear(jobs)
	local away=server(db);drain();verify(db)
	assert(away:event("Saved")==1 and #db.map.data.matches==0)
	print("PASS hanging journal, 25 s cutoff, single relay, recovery after process loss",relay.calls,db.commits)
end
for _,afterJournal in {false,true} do
	local db=storage()
	local home=server(db);drain()
	hang(db,7,1,afterJournal)
	local relay=slowRelay(db,.2)
	finish(home);advance(0);home:close();advance(3)
	assert(home:event("Saved")==0 and not home:view().result and home.service.metrics().durable==0)
	assert(relay.calls==1 and db.map.data.matches[1].id=="m1/1")
	local away=server(db);advance(1);verify(db)
	assert(away:event("Saved")==1)
	drain();verify(db)
	assert(home:event("Saved")==0 and home:event("Duplicate")==1 and not home.service.metrics().failures.Shutdown)
	assert(#db.map.data.matches==0 and relay.calls==1)
	print("PASS late journal response, destination settled first, single grant",afterJournal,relay.calls,db.commits)
end
for _,request in {1,2} do
	local db=storage()
	local s=server(db);drain()
	hang(db,35,request,false)
	local relay=slowRelay(db,2)
	finish(s);advance(0);s:close();advance(1.5)
	-- A stalled commit already has a durable journal, so only the later
	-- result needs a relay. A stalled journal needs both.
	assert(relay.calls==(if request==1 then 1 else 0))
	finish(s,"m2",1,"Arena");advance(23.5)
	local count=if request==1 then 2 else 1
	assert(s.service.metrics().failures.Shutdown==1 and s:event("Saved")==0)
	assert(relay.peak==1 and relay.calls==count and #db.map.data.matches==count)
	table.clear(jobs)
	local away=server(db);drain()
	local p=db.data
	assert(away:event("Saved")==2 and p.progress.xp==708 and #p.history==2 and #db.map.data.matches==0)
	assert(p.modes.SingleLane.games==1 and p.modes.Arena.games==1 and db.commits==1)
	print("PASS result queued behind hung request, both recovered",request,relay.calls,relay.peak,p.progress.xp)
end
do
	local db=storage()
	local s=server(db);drain()
	hang(db,2,1,false)
	local relay=slowRelay(db,3)
	finish(s);advance(0);s:close();drain();verify(db)
	assert(relay.calls==1 and s:event("Saved")==1 and #db.map.data.matches==0 and db.commits==1)
	print("PASS late relay response after durable save, compare-and-clear",relay.calls,db.commits)
end
do
	local db=storage()
	local a,b=server(db),server(db);drain()
	local update=db.UpdateAsync
	local called=0
	function db:UpdateAsync(key,transform)
		called+=1
		if called==1 then task.wait(2) elseif called==2 then task.wait(35) end
		return update(self,key,transform)
	end
	local relay=slowRelay(db,3)
	finish(a);advance(0);finish(b,"m2",1,"Arena");advance(0)
	a:close();b:close();advance(25)
	-- Whether a's late relay or b's new relay runs first, a may only
	-- acknowledge its own receipt. b's result must still be recoverable.
	assert(relay.calls==2 and relay.peak==2 and a:event("Saved")==1 and b:event("Saved")==0)
	assert(b.service.metrics().failures.Shutdown==1 and #db.map.data.matches>0)
	table.clear(jobs)
	local away=server(db);drain()
	local p=db.data
	assert(away:event("Saved")==1 and p.progress.xp==708 and #p.history==2 and #db.map.data.matches==0)
	assert(p.modes.SingleLane.games==1 and p.modes.Arena.games==1 and db.commits==2)
	print("PASS simultaneous relays from two servers, newer delivery preserved",relay.calls,relay.peak,p.progress.xp)
end
do
	local db=storage()
	local s=server(db);drain()
	hang(db,35,1,false)
	local relay=slowRelay(db,35)
	db.outbox.offline=true
	finish(s);advance(0);s:close();advance(25)
	assert(s.service.metrics().failures.Shutdown==1 and s:event("Saved")==0 and not s:view().result)
	assert(relay.calls==1 and not db.map.data and db.writes==0)
	print("LIMIT both APIs stalled at 25 s, no copy or receipt",relay.calls,db.commits)
end
do
	local db=storage()
	local s=server(db);drain()
	db.outbox.offline=true
	hang(db,35,1,false)
	finish(s);advance(0);s:close();advance(25)
	local ttl=db.map.expiration
	assert(ttl>21600 and ttl<21602 and db.map:GetAsync("User_17"))
	table.clear(jobs)
	advance(ttl-now)
	local away=server(db);drain()
	assert(not db.map:GetAsync("User_17") and away:event("Saved")==0 and away:view().coins==45)
	assert(db.data.accountXP==400 and db.data.coins==45 and not db.data.pending and not next(db.outbox.items))
	print("LIMIT no active server for entire six-hour relay TTL, no durable grant",21600,db.commits)
end
do
	local db=storage()
	local s=server(db);drain()
	local relay=slowRelay(db,0)
	db.failedWrites,db.map.offline=math.huge,true
	finish(s);advance(0);s:close();advance(25)
	assert(s.service.metrics().failures.Shutdown==1 and relay.peak==1 and relay.calls<=25 and relay.calls>=10)
	assert(not db.map.data and s:event("Saved")==0)
	print("PASS unavailable relay, bounded attempts over 25 s",relay.calls,relay.peak)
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
	assert(s.service.metrics().workers==0 and t.service.metrics().workers==0)
	s:close();t:close();drain()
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
	assert(s.service.metrics().workers==0)
	s:close();drain()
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
	-- Simulate losing all process memory. Recovery can only use durable
	-- bytes or a relay that actually reached the other service.
	table.clear(jobs)
	db.failedWrites,db.map.offline=0,false
	local destination=server(db);drain()
	local profile=Profile.migrate(db.data)
	assert(profile.progress.xp==400 and profile.progress.coins==45 and profile.modes.SingleLane.games==0)
	assert(not profile.receipts["m1/1"] and destination:event("Saved")==0)
	print("LIMIT full outage through shutdown, no durable copy or relay, fresh server sees 400 XP, 45 tokens, 0 games")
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

-- One server, independent keys, simultaneous results and 75 or 500 ms per simulated
-- write. Keep virtual wall time separate from machine-dependent CLI timings.
local function settle(n, faults, delay)
	local db=storage()
	local data,relay,entries,latencies={},{},{},{}
	local inflight,peak,backups=0,0,0
	local failures=faults
	function db:GetAsync(key,opt)
		assert(opt.UseCache==false)
		return data[key] or table.clone(self.data)
	end
	function db.map:GetAsync(key) return relay[key] end
	function db.map:UpdateAsync(key,transform)
		local copy=transform(relay[key])
		if copy then
			relay[key]=copy
			if #copy.matches>0 then backups+=1 end
		end
		return copy
	end
	function db:UpdateAsync(key,transform)
		self.writes+=1
		inflight+=1
		peak=math.max(peak,inflight)
		task.wait(delay)
		inflight-=1
		if failures>0 then failures-=1;error("outage") end
		local value,ids=transform(data[key] or table.clone(self.data))
		assert(#ids==1 and key=="User_"..ids[1])
		data[key]=value
		if not value.pending then table.insert(latencies,now*1000) end
		return value
	end
	math.randomseed(602)
	local s=server(db)
	for i=1,n do
		local id=16+i
		if i>1 then s:join(id) end
		local entry=table.clone(board[1])
		entry.userId=id
		entries[i]=entry
	end
	drain()
	folder.MatchId,folder.RoundId="m1",1
	local function submit() s.service.finish(folder,"SingleLane","Throne",entries) end
	print("settlement columns: players faults journaled_at_100ms peak budget relay p50_ms p95_ms max_ms writes delay_ms")
	submit()
	assert(s.service.metrics().waiting==n)
	advance(.1)
	local during=s.service.metrics()
	assert(during.waiting==n and #latencies==0)
	if delay>25 then
		s:close();advance(25)
		local shutdown=s.service.metrics()
		assert(peak==8 and inflight==8 and shutdown.failures.Shutdown==n and shutdown.failures.Budget>=n-8)
		assert(shutdown.waiting==n and shutdown.durable==0 and backups==n and s:event("Saved")==0)
		assert(db.writes==8 and not next(data))
		table.clear(jobs)
		inflight,delay=0,.075
		local away=server(db)
		for i=2,n do away:join(16+i) end
		drain()
		assert(away:event("Saved")==n and db.writes==8+2*n and backups==n)
		for _,entry in entries do
			local key="User_"..entry.userId
			verify({data=data[key]})
			assert(#relay[key].matches==0)
		end
		print("PASS all local slots blocked, one relay per profile, recovered once",n,peak,backups,(away:event("Saved")))
		return
	end
	submit();drain();submit();drain()
	local stats=s.service.metrics()
	assert(stats.waiting==0 and stats.workers==0 and #latencies==n and db.writes==n*2+faults)
	assert(peak<=8 and (stats.failures.Journal or 0)==faults)
	if delay==.075 then
		assert(not stats.failures.Budget,"brief local contention should not trigger storage retries")
		if faults==0 then
			assert(backups==0 and latencies[n]<=350 and during.durable==8)
		end
	else
		assert(stats.failures.Budget==2 and backups==2,"slow writes must still trigger emergency relay")
	end
	for _,entry in entries do
		local key="User_"..entry.userId
		verify({data=data[key]})
		assert(not relay[key] or #relay[key].matches==0)
	end
	print("PASS settlement",n,faults,during.durable,peak,stats.failures.Budget or 0,backups,
		latencies[math.ceil(n*.5)],latencies[math.ceil(n*.95)],latencies[n],db.writes,delay*1000)
end
for _,n in {8,10} do settle(n,0,.075);settle(n,10,.075) end
settle(10,0,.5)
settle(10,0,35)
