--!nocheck
-- Boot a different process with no PlayerAdded events or knowledge of the owner.
-- Cross the crash boundary with stored values only, never old tasks/closures.
local function cloneBytes(v)
	if type(v)~="table" then return v end
	local copy={}
	for k,value in v do copy[k]=cloneBytes(value) end
	return copy
end
local function reboot(source)
	local elapsed=now
	local db=storage()
	now=elapsed
	db.empty=true
	db.data=cloneBytes(source.data)
	db.map.data,db.map.expiration=cloneBytes(source.map.data),source.map.expiration
	db.outbox.items=cloneBytes(source.outbox.items)
	db.lease.owner,db.lease.expires=source.lease.owner,source.lease.expires
	return db
end

for _,restoredAt in {60,21630} do
	local db=storage()
	local a=server(db);drain()
	db.failedWrites=math.huge
	finish(a);advance(0);a:close();advance(25)
	assert(db.data.accountXP==400 and not next(db.outbox.items) and db.map:GetAsync("User_17"))
	assert(a:event("Saved")==0 and a.service.metrics().failures.Shutdown==1)
	db=reboot(db)
	db.failedWrites=math.huge
	local b=server(db)
	advance(math.min(21601,restoredAt)-now)
	if restoredAt>21601 then
		assert(db.data.accountXP==400 and db.map:GetAsync("User_17"),"active worker failed to refresh relay")
		advance(restoredAt-now)
	end
	db.failedWrites=0
	advance(math.max(21601,restoredAt+120)-now)
	assert(db.data.progress and db.data.progress.xp==560,"no-login recovery failed: missing 560 XP")
	verify(db)
	assert(not next(b.members) and db.reads==0 and not db.map:GetAsync("User_17"))
	assert(not next(db.outbox.items) and db.commits==1)
	print("PASS registered by the relay itself, original TTL crossed without login",restoredAt,now)
end

-- Kill without BindToClose both sides of every durable boundary. Include an
-- ambiguous ticket write and a pause of nine days with no server at all.
for _,cut in {"ticket","pending","commit","lostTicket","lostCleanup","noMemoryStore"} do
	local db=storage()
	local a=server(db);drain()
	if cut=="lostTicket" then db.outbox.lost=true end
	if cut=="lostCleanup" then
		db.outbox.lostCleanup=true
	elseif cut=="pending" then hang(db,120,2,false)
	elseif cut=="commit" then hang(db,120,2,true)
	else hang(db,120,1,false) end
	finish(a);advance(0)
	if cut=="lostCleanup" then
		assert(not next(db.outbox.items) and a.service.metrics().failures.Cleanup==1)
	else
		assert(next(db.outbox.items) and not db.map.data and a:event("Saved")==0 and not a:view().result)
		assert((db.data.pending~=nil)==(cut=="pending"))
		assert((db.commits==1)==(cut=="commit"))
	end
	db=reboot(db)
	advance(9*86400)
	if cut=="noMemoryStore" then db.map.offline=true end
	local b=server(db)
	advance(135)
	verify(db)
	assert(not next(b.members) and not next(db.outbox.items))
	assert(b.service.metrics().recovery.recovered==(if cut=="commit" or cut=="lostCleanup" then 0 else 1))
	print("PASS no BindToClose, no login for nine days, one victory",cut)
end

do
	-- A process may die before even the deferred worker is scheduled.
	local db=storage()
	local a=server(db);drain()
	finish(a)
	db=reboot(db)
	server(db);advance(21601)
	assert(db.data.accountXP==400 and db.data.coins==45 and not db.data.pending and not next(db.outbox.items))
	print("LIMIT killed before first write, no recoverable payload")
end

do
	-- No shutdown signal. The primary has not accepted even the ticket.
	local db=storage()
	db.data.coins=120
	local home=server(db);drain()
	function db.outbox:SetAsync() task.wait(999) end
	home:send("Equip","Wind")
	home:send("Preference","ReplayTutorialArena","",true)
	finish(home);advance(1.25)
	assert(db.map.data and #db.map.data.matches==1)
	home:send("Preference","Language","","de")
	finish(home,"m2",2,"Arena")
	advance(2)
	local m=home.service.metrics()
	assert(m.unconfirmed==5 and m.oldestSeconds>=3 and m.temporary==1 and m.indexed==0)
	assert(not db.data.pending and not next(db.outbox.items) and #db.map.data.matches==2)
	db=reboot(db)
	local relay=cloneBytes(db.map.data)
	db.failedWrites=11
	local b=server(db)
	advance(15*12+1)
	local p=db.data
	local function both()
		p=db.data
		assert(not p.pending and #p.history==2 and p.history[1].id=="m2/2" and p.history[2].id=="m1/1")
		assert(p.receipts["m1/1"]==1798761600 and p.receipts["m2/2"]==1798761601)
		assert(p.modes.SingleLane.games==1 and p.modes.Arena.games==1)
		assert(p.modes.Arena.assists==5 and p.modes.SingleLane.wins==1)
		assert(p.progress.xp==708 and p.progress.mastery.Neji==154)
		assert(p.history[1].grant.coins==50 and p.progress.coins==185)
		assert(p.progress.purchased.Wind and p.progress.equipped=="Wind")
		assert(p.preferences.settings.Language=="de" and p.preferences.settings.ReplayTutorialArena)
		-- The account earned 308 XP, but the daily counter caps at its goal.
		assert(p.progress.days[tostring(math.floor(1798761600/86400))].values.xp==200)
		assert(p.progress.achievements.games==2 and p.progress.achievements.victory==1)
		assert(p.progress.achievements.sentinel==2 and p.progress.achievements.support==3)
	end
	both()
	assert(b.service.metrics().recovery.recovered==2 and b.service.metrics().recovery.errors==11)
	db.map.data,db.map.expiration=relay,now+21600
	advance(31);both()
	assert(b.service.metrics().recovery.replayed==2 and not db.map:GetAsync("User_17"))
	print("PASS two matches behind hung ticket, 11 retries without player, replay, one debit, both settings",p.progress.coins)
end

do
	-- A stalled first owner loses its 40 s lease. The new owner's attempt
	-- commits before the first resumes. Duplicate writes cannot yield grants.
	local db=storage()
	local a=server(db);drain()
	db.failedWrites=math.huge
	finish(a);advance(.1)
	db=reboot(db)
	hang(db,90,1,false)
	local b=server(db);advance(16)
	assert(db.lease.owner and db.data.accountXP==400)
	local first=db.lease.owner
	local c=server(db);advance(30)
	assert(db.lease.owner==first and db.data.accountXP==400)
	advance(20)
	assert(db.lease.owner~=first)
	verify(db)
	advance(55);verify(db)
	assert(b.service.metrics().recovery.replayed==1 and c.service.metrics().recovery.recovered==1)
	assert(not db.map:GetAsync("User_17") and not next(b.members) and not next(c.members))
	print("PASS expired lease, late original owner, one receipt before login")
end

do
	-- Control traffic never writes profiles. An invalid or unavailable
	-- individual account does not close admission. Global probes do.
	local db=storage()
	db.data={version=99}
	local a=server(db);advance(61)
	assert(a:view().status=="Unavailable" and a.service.canStartRewardedMatch() and db.writes==0)
	db.probeDown=true
	advance(43)
	assert(a.service.canStartRewardedMatch())
	advance(2)
	assert(not a.service.canStartRewardedMatch() and a.service.metrics().recovery.probeFailures==3)
	db.probeDown=false
	advance(15);assert(not a.service.canStartRewardedMatch())
	advance(15);assert(a.service.canStartRewardedMatch())
	db.budget=0
	local probes=db.probes
	advance(46)
	assert(not a.service.canStartRewardedMatch() and probes==db.probes)
	db.budget=100
	advance(31)
	assert(a.service.canStartRewardedMatch())
	assert(a.service.metrics().recovery.opened==2 and a.service.metrics().recovery.restored==2)
	a:close();drain()
	assert(not next(jobs) and not a.service.canStartRewardedMatch())
	print("PASS isolated failure stays local, three probe failures pause, two successes resume, no budget calls")
end

do
	local db=storage()
	db.probeDelay=89
	local s=server(db);advance(80)
	assert(not s.service.canStartRewardedMatch() and db.probes==2)
	db.probeDelay=0
	advance(24.5)
	assert(not s.service.canStartRewardedMatch(),"late probe success counted")
	advance(1)
	assert(s.service.canStartRewardedMatch() and s.service.metrics().recovery.restored==1)
	print("PASS probe timeout, at most two outstanding and late results do not reopen")
end

do
	-- Validate the stored version and key ownership before processing. A bad
	-- first page cannot starve the next one, or be cleared as successful.
	local db=storage()
	local home=server(db);drain()
	hang(db,200,1,false)
	finish(home);advance(0)
	db=reboot(db)
	local key,record=next(db.outbox.items)
	for i=1,5 do
		local invalid=cloneBytes(record)
		if i==1 then invalid.owner=42 else invalid.version=2 end
		db.outbox.items["User_17_00000000"..i]=invalid
	end
	local reader=server(db);advance(16)
	assert(db.data.accountXP==400 and db.outbox.lists==1)
	advance(15);verify(db)
	assert(not db.outbox.items[key] and db.outbox.removed==1 and reader.service.metrics().recovery.errors==5)
	print("PASS page cursor, corrupt and wrong-owner records retained, valid next page saved")
end

do
	local db=storage()
	local a=server(db);drain()
	hang(db,90,1,false)
	finish(a);advance(0)
	db=reboot(db)
	local profile=Profile.migrate(db.data)
	profile.sealed,profile.through=1798761601,1798761601
	db.data=profile
	local worker=server(db);advance(17)
	assert(db.data.progress.xp==400 and db.data.progress.coins==45 and not next(db.data.receipts))
	assert(next(db.outbox.items) and worker.service.metrics().recovery.review==1)
	assert(#db.data.review==1 and db.data.review[1].id=="m1/1" and db.data.review[1].at==1798761600)
	print("PASS unseen result below sealed window retained for review, no automatic credit")
end

-- Charge every operation (including the new ticket and removal) real slots
-- and virtual latency. Exercise several pages containing ten independent keys.
local function multi(db,stall)
	db.profiles,db.mail={},{}
	db.peak,db.current,db.operations=0,0,0
	local function latency()
		db.current+=1
		db.operations+=1
		db.peak=math.max(db.peak,db.current)
		task.wait(if stall then 90 else .075)
		db.current-=1
	end
	local put,remove=db.outbox.SetAsync,db.outbox.RemoveAsync
	function db.outbox:SetAsync(...)
		latency()
		return put(self,...)
	end
	function db.outbox:RemoveAsync(...)
		latency()
		return remove(self,...)
	end
	function db:GetAsync(key,options)
		self.reads+=1
		assert(options.UseCache==false)
		return self.profiles[key] or cloneBytes(self.data)
	end
	function db:UpdateAsync(key,transform)
		latency()
		local profile,ids=transform(self.profiles[key] or self.data)
		assert(key=="User_"..ids[1])
		self.profiles[key]=profile
		if not profile.pending then self.commits+=1 end
		return profile
	end
	function db.map:GetAsync(key)
		local row=db.mail[key]
		return if row and row.expires>now then row.value else nil
	end
	function db.map:UpdateAsync(key,transform,ttl)
		local result=transform(self:GetAsync(key))
		if result then db.mail[key]={value=result,expires=now+ttl} end
		return result
	end
	function db.map:ListItemsAsync(n)
		local rows={}
		for key in db.mail do
			local value=self:GetAsync(key)
			if value then table.insert(rows,{key=key,value=value}) end
		end
		return pages(rows,n)
	end
	return db
end
for _,stall in {false,true} do
	local db=multi(storage(),stall)
	local s=server(db)
	local entries={}
	for id=17,26 do
		if id>17 then s:join(id) end
		local entry=table.clone(board[1]);entry.userId=id
		table.insert(entries,entry)
	end
	drain()
	folder.MatchId,folder.RoundId="m1",1
	s.service.finish(folder,"SingleLane","Throne",entries)
	advance(.1)
	assert(db.current==8 and s.service.metrics().unconfirmed==10 and s.service.canStartRewardedMatch())
	if stall then
		s:close();advance(25)
		assert(db.current==8 and not next(db.outbox.items) and not next(db.profiles))
		assert(s.service.metrics().failures.Shutdown==10 and s:event("Saved")==0)
		local old=db
		db=multi(reboot(old),false)
		db.mail=cloneBytes(old.mail)
		for i=17,26 do assert(db.map:GetAsync("User_"..i)) end
		local worker=server(db);advance(100)
		assert(not next(worker.members) and db.reads==0 and worker.service.metrics().recovery.recovered==10)
		advance(21601-now)
		assert(db.commits==10 and db.peak==1 and db.operations==10)
		print("PASS 5v5 8 busy ticket slots, 10 relay-only, paginated recovery before login t=21601")
	else
		drain()
		assert(s:event("Saved")==10 and db.peak==8 and db.commits==10)
		assert(db.outbox.puts==10 and db.outbox.removed==10 and db.operations==40)
		assert(now<=.66 and not s.service.metrics().failures.Budget and not next(db.mail))
		print("PASS 5v5 75 ms per API including ticket and cleanup, total operations / finish ms / peak",db.operations,now*1000,db.peak)
	end
	for id=17,26 do
		local key="User_"..id
		verify({data=db.profiles[key]})
		assert(not db.map:GetAsync(key) or #db.map:GetAsync(key).matches==0)
	end
end

do
	local db=storage()
	local a=server(db);drain()
	db.failedWrites=1
	local relay=slowRelay(db,60)
	finish(a);advance(4)
	verify(db)
	assert(a:event("Saved")==1 and relay.active==1 and not db.map.data)
	advance(60);verify(db)
	assert(not db.map:GetAsync("User_17") and db.commits==1)
	print("PASS hung backup cannot delay primary retry or recreate a paid result")
end

do
	local db=storage()
	local a=server(db);drain()
	db.map.offline=true
	hang(db,90,1,false)
	db.outbox.offline=true
	finish(a);advance(2)
	assert(not db.map.data and a.service.metrics().failures.Relay==1)
	db.map.offline=false
	advance(5)
	assert(db.map:GetAsync("User_17") and not a:view().result)
	db=reboot(db)
	local b=server(db);advance(65)
	verify(db)
	assert(not next(b.members) and b.service.metrics().recovery.recovered==1)
	print("PASS live watchdog retries after relay outage without BindToClose")
end

do
	local db=multi(storage(),false)
	local a=server(db)
	a:join(18);drain()
	local one,two=table.clone(board[1]),table.clone(board[1])
	two.userId=18
	for i=1,20 do finish(a,"queued",i) end
	assert(a.service.canStartRewardedMatch(),"one bad account may not close starts")
	a.service.finish(folder,"SingleLane","Throne",{one,two})
	assert(a.service.metrics().unconfirmed==21 and not a.service.canStartRewardedMatch())
	drain()
	assert(a.service.metrics().unconfirmed==0 and a.service.canStartRewardedMatch())
	assert(db.profiles.User_17.modes.SingleLane.games==20 and db.profiles.User_18.modes.SingleLane.games==1)
	print("PASS backlog pressure requires multiple profiles and releases on drain")
end
