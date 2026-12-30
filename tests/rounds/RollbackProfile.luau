--!nocheck
-- Appended to the isolated harness by scripts/check-rollback-profile.mjs.
-- A BLOCK line means that an incompatible historical behavior was reproduced.
local function literal(v)
	if type(v)=="string" then return string.format("%q",v) end
	if type(v)~="table" then return tostring(v) end
	local fields={}
	for k,value in v do table.insert(fields,"["..literal(k).."]="..literal(value)) end
	table.sort(fields)
	return "{"..table.concat(fields,",").."}"
end
local function count(t)
	local n=0
	for _ in t do n+=1 end
	return n
end

local function interrupt(lostAck)
	local db=storage()
	local writer=new.server(db)
	drain()
	local update=db.UpdateAsync
	function db:UpdateAsync(...)
		-- Yield on entry to the second transaction before running its transform.
		if not lostAck and self.writes==1 then task.wait(120) end
		return update(self,...)
	end
	db.lostCommit=lostAck
	finish(writer)
	advance(0)
	local metrics=writer.service.metrics()
	assert(metrics.waiting==1 and metrics.durable==1 and metrics.workers==1)
	if lostAck then
		assert(metrics.failures.Profile==1 and writer:view().retrying and db.writes==2)
		verify(db)
	else
		assert(db.writes==1 and db.commits==0 and db.data.progress.coins==45)
		assert(db.data.pending.matches[1].id=="m1/1" and db.data.pending.matches[1].at==1798761600)
	end
	print("SNAPSHOT "..literal(db.data))
	error("PLANNED PROCESS STOP",0)
end

local function recover(record,lostAck)
	local db=storage()
	db.data=record
	advance(900)
	local reader=new.server(db)
	drain()
	verify(db)
	assert(reader:event("Saved")==(if lostAck then 0 else 1))
	local confirmed=literal(db.data)
	finish(reader)
	drain()
	verify(db)
	assert(reader:event("Duplicate")==1 and literal(db.data)==confirmed)
	print("PASS restart after "..(if lostAck then "lost commit ACK" else "journal")..
		" + replay m1/1: 400 -> 560 XP, 45 -> 120 tokens, one match, one receipt, original UTC")
end

local function stalledShutdown()
	for _,useOld in {true,false} do
		for _=1,3 do
			local db=storage()
			local source=if useOld then old else new
			local destination=if useOld then new else old
			local writer=source.server(db)
			drain()
			local update=db.UpdateAsync
			function db:UpdateAsync(...)
				task.wait(35)
				return update(self,...)
			end
			finish(writer)
			advance(0)
			writer:close()
			-- Earlier V4 polls the deadline every 100 ms without clamping.
			advance(if useOld then 25.11 else 25)
			local m=writer.service.metrics()
			assert(m.failures.Shutdown==1 and m.waiting==1 and m.durable==0)
			assert(writer:event("Saved")==0 and db.writes==0)
			table.clear(jobs)
			db.UpdateAsync=update
			if useOld then
				assert(not db.map.data)
			else
				assert(db.map.data.matches[1].id=="m1/1")
			end
			local reader=destination.server(db)
			drain()
			if useOld then
				assert(reader:view().coins==45 and reader:event("Saved")==0 and db.data.accountXP==400)
			else
				verify(db)
				assert(reader:event("Saved")==1 and #db.map.data.matches==0)
				finish(reader)
				drain()
				verify(db)
			end
		end
		print(if useOld then "BLOCK previous V4: 3/3 shutdowns lost first write before relay"
			else "PASS candidate V4: 3/3 shutdowns recovered by previous reader with no double grant")
	end
end

local function exercise(record)
	do
		local db=storage()
		db.data=record
		local previous=old.server(db)
		drain()
		assert(previous:view().status=="Ready")
		if old.journal then
			verify(db)
		else
			assert(db.writes==0 and previous:view().coins==45 and db.data.pending)
			print("BLOCK old reader reports Ready at 45 tokens with a pending match, no recovery")
		end
		previous:send("Preference","FavoriteHero","Neji",true)
		drain()
		assert(db.data.preferences.favoriteHero=="Neji")
		if not old.journal then assert(literal(db.data.pending)==literal(record.pending)) end
		local current=new.server(db)
		drain()
		finish(current)
		drain()
		verify(db)
		assert(db.data.preferences.favoriteHero=="Neji")
		print("PASS old read, old edit, new recovery and replay: one match, 120 tokens")
	end
	do
		local db=storage()
		local current=new.server(db)
		drain()
		db.lostStage=true
		finish(current)
		advance(.5)
		assert(db.map.data.matches[1].id=="m1/1" and db.map.expiration==21600)
		assert(current.service.metrics().durable==0 and db.data.pending)
		drain()
		verify(db)
		assert(#db.map.data.matches==0)
		print("PASS lost journal ACK, ShinobiProfileRelay/v1 TTL 21600 s, one award and cleanup")
	end
	do
		local db=storage()
		local current=new.server(db)
		drain()
		finish(current)
		drain()
		db.lostCommit=true
		current:send("Preference","MeleeButtonSize","","Large")
		current:send("Preference","Pin2","Neji","NejiPalm")
		current:send("Equip","Wind")
		local extended=new.prefs.apply(new.prefs.new(),"Language","","fr")
		if extended then
			current:send("Preference","Language","","fr")
			current:send("Preference","ReplayTutorialArena","",true)
			current:send("Preference","ReplayTutorialSingleLane","",true)
		end
		drain()
		local before=db.data
		assert(before.progress.purchased.Wind and before.progress.coins==60)
		assert(current.service.metrics().failures.Profile==1)
		local previous=old.server(db)
		drain()
		assert(previous:view().equipped=="Wind" and previous:view().coins==60)
		previous:send("Preference","FavoriteHero","Guy",true)
		previous:send("Equip","Wind")
		drain()
		local after=db.data
		assert(after.preferences.favoriteHero=="Guy" and after.preferences.settings.MeleeButtonSize=="Large")
		assert(after.preferences.loadouts.Neji.Pin2=="NejiPalm")
		for _,key in {"history","receipts","progress","modes"} do
			assert(literal(before[key])==literal(after[key]),key)
		end
		print("PASS purchase ACK lost + old equip: 120 -> 60 once, history, layout and ledger intact")
		if extended then
			local keeps=old.prefs.apply(old.prefs.new(),"Language","","fr")
			for _,k in {"Language","ReplayTutorialArena","ReplayTutorialSingleLane"} do
				local value=assert(before.preferences.settings[k])
				assert(after.preferences.settings[k]==(if keeps then value else nil))
				assert(after.stamps[k.."/"]==before.stamps[k.."/"] and after.stamps[k.."/"])
			end
			print(if keeps then "PASS language, both replay settings and stamps retained"
				else "BLOCK old write drops Language + ReplayTutorialArena + ReplayTutorialSingleLane, stamps remain")
		end
	end
	for _,same in {true,false} do
		local db=storage()
		local first=new.server(db)
		local second=old.server(db)
		drain()
		-- Old writer lands between the read and the compare-and-swap of new commit.
		db.interleave=function()
			if same then finish(second) else finish(second,"m2",1,"Arena") end
			task.wait(.1)
		end
		finish(first)
		drain()
		assert(db.interleave==nil)
		local saved=literal(db.data)
		finish(first)
		finish(second)
		drain()
		assert(literal(db.data)==saved)
		if same then
			verify(db)
			print("PASS mixed workers, same ID, conflict and replays: one receipt, 560 XP, 120 tokens")
		else
			assert(db.data.modes.SingleLane.games==1 and db.data.modes.Arena.games==1)
			assert(db.data.progress.xp==708 and db.data.progress.coins==170)
			assert(#db.data.history==2 and count(db.data.receipts)==2)
			print("PASS mixed workers, distinct IDs, conflict and replays: two receipts, 708 XP, "..
				db.data.progress.coins.." tokens")
		end
	end
	-- Populate both receipt windows, including a nonzero sealed timestamp.
	local noon=12*3600
	local nowUTC=os.time()+noon
	local batch={matches={},changes={}}
	for i=1,641 do
		table.insert(batch.matches,{id="r"..i.."/1",mode="SingleLane",at=nowUTC-(642-i)*50,entry=board[1]})
	end
	local full=new.profile.apply(nil,batch)
	assert(#full.history==12 and count(full.receipts)==128 and count(full.retired)==512 and full.sealed==batch.matches[1].at)
	local delayed={matches={{id="late/1",mode="SingleLane",at=full.through-25,entry=board[1]}},changes={}}
	local staged=new.profile.stage(full,delayed,17)
	assert(new.profile.commit(staged,delayed,17,{}).modes.SingleLane.games==642)
	do
		local db=storage()
		advance(noon)
		db.data=staged
		local previous=old.server(db)
		drain()
		previous:send("Preference","FavoriteHero","Guy",true)
		drain()
		if not old.journal then
			for _,k in {"pending","receipts","retired","through","sealed","history","progress"} do
				assert(literal(staged[k])==literal(db.data[k]),k)
			end
			print("PASS old settings-only write preserves pending, 128+512 IDs, sealed, 12 history rows and balance")
		end
		finish(previous,"other",1)
		drain()
		assert(db.data.through>full.through)
		local current=new.server(db)
		drain()
		local p=db.data
		assert(not p.pending and p.receipts["other/1"])
		if old.journal then
			assert(p.modes.SingleLane.games==643 and p.retired["late/1"])
			print("PASS both journal-aware workers: 641 + delayed + other = 643, late ID retained")
		else
			assert(p.modes.SingleLane.games==642 and p.sealed==p.through and not next(p.retired))
			assert(not p.receipts["late/1"] and current:event("Duplicate")==1)
			assert(new.profile.apply(p,delayed).modes.SingleLane.games==642)
			print("BLOCK legacy rollover: 642 instead of 643, retired 512 -> 0, sealed -> through,"..
				" unique pending late/1 dropped as Duplicate")
		end
	end
	do
		local db=storage()
		advance(noon)
		db.data=full
		local previous=old.server(db)
		drain()
		assert(full.retired["r513/1"])
		local exact={matches={batch.matches[513]},changes={}}
		assert(old.profile.apply(full,exact).modes.SingleLane.games==641)
		-- Unlike a retry of the original delta, finish() generates a fresh UTC timestamp.
		finish(previous,"r513",1)
		drain()
		if old.journal then
			assert(db.data.modes.SingleLane.games==641)
			print("PASS retired ID replay rejected with either original or refreshed date")
		else
			assert(db.data.modes.SingleLane.games==642 and db.data.progress.coins==full.progress.coins+5)
			assert(db.data.progress.xp==full.progress.xp+160)
			print("BLOCK legacy finish() repeats retired ID with fresh time: +5 tokens, +160 XP,"..
				" 641 -> 642. Original timestamp replay rejected")
		end
	end
end
