--!nocheck
-- Mixed V4 versions. The harness launches a separate Luau process for each
-- side. Only provider values can cross the boundary.
local function capture(mode)
	local db=storage()
	local writer=new.server(db)
	drain()
	if mode=="relay" then db.outbox.offline=true end
	local update=db.UpdateAsync
	function db:UpdateAsync(...)
		if mode=="relay" or mode=="ticket" or (mode=="journal" and self.writes==1) then task.wait(35) end
		local result=update(self,...)
		if mode=="applied" and self.commits==1 then task.wait(35) end
		return result
	end
	finish(writer)
	advance(0)
	if mode=="relay" then
		writer:close()
		advance(25)
		assert(writer.service.metrics().failures.Shutdown==1 and db.writes==0)
		assert(db.data.accountXP==400 and db.data.coins==45)
		assert(db.map.data.matches[1].id=="m1/1" and db.map.expiration>now)
	elseif mode=="ticket" then
		assert(db.writes==0 and next(db.outbox.items) and not db.map.data)
	elseif mode=="journal" then
		assert(db.data.pending.matches[1].id=="m1/1" and db.data.pending.matches[1].at==1798761600)
		assert(db.data.progress.xp==400 and db.data.progress.coins==45 and db.commits==0)
	else
		assert(mode=="applied" and db.commits==1)
		verify(db)
	end
	assert(writer:event("Saved")==0 and not writer:view().result)
	print("SNAPSHOT "..literal({data=db.data,relay=db.map.data,expires=db.map.expiration,tickets=db.outbox.items,
		lease=db.lease.owner,leaseEnd=db.lease.expires}))
	error("PLANNED PROCESS STOP",0)
end

local function restore(record,empty,elapsed)
	local db=storage()
	db.empty=empty
	db.data,db.map.data,db.map.expiration=record.data,record.relay,record.expires
	db.outbox.items,db.lease.owner,db.lease.expires=record.tickets,record.lease,record.leaseEnd
	advance(elapsed or 900)
	return db
end

local function handoff(mode,record)
	local legacyPending=mode=="journal" and old==candidate
	local db=restore(record,legacyPending)
	local reader=old.server(db)
	if legacyPending then
		-- A pre-upgrade pending record has neither an outbox key nor a relay.
		-- It is durable, but cannot be discovered by listing those queues.
		advance(21601-now)
		assert(db.reads==0 and db.data.pending and db.data.progress.xp==400 and not next(reader.members))
		reader:join()
		print("LIMIT unindexed 33fb3fb pending remains durable until a profile read")
	end
	drain()
	verify(db)
	assert(count(db.data.receipts)==1 and reader:view().coins==120)
	assert(reader:event("Saved")==(if mode=="applied" then 0 else 1))
	assert(not db.map.data or (#db.map.data.matches==0 and not next(db.map.data.changes)))
	local confirmed=literal(db.data)
	finish(reader)
	drain()
	assert(reader:event("Duplicate")==1 and literal(db.data)==confirmed)
	if old==base and mode~="relay" then
		-- 33fb3fb may have applied the batch, but cannot acknowledge its
		-- extra journal entry. Re-enabling the new reader must only clear it.
		assert(next(db.outbox.items))
		local after=restore({data=db.data,tickets=db.outbox.items},true,now)
		candidate.server(after)
		advance(180)
		assert(not next(after.outbox.items) and literal(after.data)==confirmed)
	end
	print("PASS mixed restart",mode,"one receipt, 560 XP, 120 tokens, original UTC, replay unchanged")
end

local function withoutLogin(record)
	local db=restore(record,true)
	assert(not next(db.outbox.items))
	local reader=old.server(db)
	advance(21601-now)
	assert(not next(reader.members) and db.reads==0)
	if old==candidate then
		verify(db)
		assert(count(db.data.receipts)==1 and not next(db.outbox.items) and not db.map:GetAsync("User_17"))
		print("PASS previous Relay/v1 consumed by new server before login at t=21601")
	else
		advance(60)
		assert(now>record.expires and not db.map:GetAsync("User_17"))
		assert(db.data.accountXP==400 and db.data.coins==45 and db.commits==0)
		print("LIMIT 33fb3fb alone cannot discover candidate relay, no login by TTL loses the match")
	end
end

local function oldReader(record)
	local db=restore(record,false)
	local reader=base.server(db)
	drain()
	assert(reader:view().coins==45 and db.commits==0)
	reader:send("Preference","Language","","fr")
	drain()
	assert(next(db.outbox.items) and db.data.preferences.settings.Language=="fr" and db.data.progress.xp==400)
	-- Remove all work and callbacks of the old process. Check the candidate
	-- can still resolve its durable operation after six hours without a login.
	local after=restore({data=db.data,tickets=db.outbox.items},true,now)
	advance(21601-now)
	local worker=candidate.server(after)
	advance(180)
	verify(after)
	assert(not next(worker.members) and not next(after.outbox.items) and count(after.data.receipts)==1)
	assert(after.data.preferences.settings.Language=="fr")
	print("LIMIT 33fb3fb ignores a journal-only ticket even on login. PASS roll forward after TTL kept edit and award")
end
