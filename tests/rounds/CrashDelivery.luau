-- Injected into AccountMock. Only provider values cross a crash. Selectively
-- disable the additional journal to isolate the two suspended calls.
local function crashDelivery(storage,server,finish,advance,drain,verify,hang,slowRelay,Profile,clock,task)
	local function isolate(db)
		if db.outbox then db.outbox.offline=true end
		return db
	end
	local function clone(v)
		if type(v)~="table" then return v end
		local out={}
		for k,value in v do out[k]=clone(value) end
		return out
	end
	local function restart(db)
		local elapsed=clock()
		local data,mail,expires=clone(db.data),clone(db.map:GetAsync("User_17")),db.map.expiration
		local tickets=clone(db.outbox.items)
		local clean=isolate(storage()) -- discards all coroutines, callbacks and errors
		advance(elapsed)
		clean.data,clean.map.data,clean.map.expiration=data,mail,expires
		clean.outbox.items=tickets
		local reader=server(clean)
		drain()
		return clean,reader
	end
	local function receipt(p)
		assert(next(p.receipts)=="m1/1" and next(p.receipts,"m1/1")==nil)
		assert(p.receipts["m1/1"]==1798761600 and not next(p.retired))
		assert(p.modes.SingleLane.games==1 and p.modes.SingleLane.wins==1)
		assert(p.modes.SingleLane.assists==5 and p.modes.SingleLane.deaths==1)
		assert(#p.history==1 and p.history[1].grant.accountXP==160 and p.history[1].grant.coins==75)
	end
	local function delayedRelay(db,duration,accepted)
		if not accepted then return slowRelay(db,duration) end
		local stats={calls=0}
		local update=db.map.UpdateAsync
		function db.map:UpdateAsync(key,transform,ttl)
			local value=update(self,key,transform,ttl)
			if ttl>1 then
				stats.calls+=1
				task.wait(duration) -- provider accepted the copy but its ACK is still in flight
			end
			return value
		end
		return stats
	end

	-- Identical shutdown symptoms, four physical outcomes. A timeout alone can
	-- neither certify a lost reward nor authorize a compensating grant.
	for _,journal in {false,true} do
		for _,relay in {false,true} do
			local db=isolate(storage())
			local writer=server(db);drain()
			hang(db,40,1,journal)
			local calls=delayedRelay(db,40,relay)
			finish(writer);advance(0);writer:close();advance(25)
			assert(writer.service.metrics().failures.Shutdown==1 and calls.calls==1)
			assert(writer:event("Saved")==0 and not writer:view().result and db.commits==(if journal then 1 else 0))
			assert(not db.data.pending and (db.map:GetAsync("User_17")~=nil)==relay)
			if journal then verify(db);receipt(db.data) end
			local clean,reader=restart(db)
			if journal or relay then
				verify(clean);receipt(clean.data)
				local saved=if journal then 0 else 1
				assert(reader:event("Saved")==saved)
				local duplicates=reader:event("Duplicate")
				finish(reader);drain()
				verify(clean);receipt(clean.data)
				assert(reader:event("Saved")==saved and reader:event("Duplicate")==duplicates+1)
				print("PASS timed out at 25 s, recovered exactly once, journal/relay",journal,relay)
			else
				local p=Profile.migrate(clean.data)
				assert(p.progress.xp==400 and p.progress.coins==45 and p.modes.SingleLane.games==0)
				assert(not next(p.receipts) and not p.pending and reader:event("Saved")==0)
				print("LIMIT no writes accepted before crash, fresh server sees 400 XP / 45 tokens / 0 games")
			end
		end
	end

	-- Both providers accepted the write. A different server delivers it while
	-- both replies are delayed, then the original server resumes in either order.
	for _,journalDelay in {4,9} do
		local db=storage()
		local a=server(db);drain()
		hang(db,journalDelay,1,true)
		local relay=delayedRelay(db,6,true)
		finish(a);advance(0);a:close();advance(3)
		assert(relay.calls==1 and db.data.pending and db.map:GetAsync("User_17") and not a:view().result)
		local b=server(db);advance(.1)
		verify(db);receipt(db.data)
		assert(b:event("Saved")==1 and a:event("Saved")==0)
		advance(10)
		verify(db);receipt(db.data)
		assert(a:event("Saved")==0 and b:event("Saved")==1 and a.service.metrics().waiting==0)
		assert(not a.service.metrics().failures.Shutdown and not db.map:GetAsync("User_17"))
		print("PASS two late replies after redelivery, original journal ACK at",journalDelay)
	end

	-- A committed grant survives a hard kill between the write and the first
	-- response, without running BindToClose or handing off a local retry.
	do
		local db=storage()
		local writer=server(db);drain()
		hang(db,40,2,true)
		finish(writer);advance(0)
		assert(not writer:view().result and writer:event("Saved")==0 and writer.service.metrics().waiting==1)
		verify(db);receipt(db.data)
		local clean,reader=restart(db)
		finish(reader);drain()
		verify(clean);receipt(clean.data)
		assert(reader:event("Saved")==0 and reader:event("Duplicate")==1)
		print("PASS abrupt exit after commit before ACK, replay found the original receipt")
	end

	-- Cleanup may fail either side of the provider write. The next reader must
	-- never grant again, including when a valid backup is still visible.
	for _,applied in {false,true} do
		local db=isolate(storage())
		local writer=server(db);drain()
		db.failedWrites=1
		local update=db.map.UpdateAsync
		local failed=false
		function db.map:UpdateAsync(key,transform,ttl)
			if ttl==1 and not failed then
				failed=true
				if applied then update(self,key,transform,ttl) end
				error("cleanup timeout")
			end
			return update(self,key,transform,ttl)
		end
		finish(writer);drain()
		verify(db);receipt(db.data)
		assert(failed and writer.service.metrics().failures.Cleanup==1 and writer:event("Saved")==1)
		local mail=db.map:GetAsync("User_17")
		assert((mail~=nil and #mail.matches>0)==not applied)
		local clean,reader=restart(db)
		verify(clean);receipt(clean.data)
		assert(reader:event("Saved")==0)
		local remaining=clean.map:GetAsync("User_17")
		assert(not remaining or #remaining.matches==0)
		print("PASS cleanup timeout, one durable grant, cleanup applied",applied)
	end

	-- A second server backs up a newer purchase and language while the first
	-- server is clearing a batch with the same slots and the same match ID.
	do
		local db=isolate(storage())
		db.data.coins=120
		local a,b=server(db),server(db);drain()
		local update=db.map.UpdateAsync
		local clearing=false
		function db.map:UpdateAsync(key,transform,ttl)
			if ttl==1 and not clearing then
				clearing=true
				task.wait(2)
			end
			return update(self,key,transform,ttl)
		end
		db.failedWrites=1
		a:send("Preference","Language","","fr")
		a:send("Preference","ReplayTutorialArena","",true)
		a:send("Equip","Wind")
		finish(a);advance(2)
		assert(clearing and a:event("Saved")==1 and db.data.progress.coins==135)
		local stale=clone(db.map:GetAsync("User_17"))
		assert(stale.changes.Equip.value=="Wind" and stale.changes["Language/"].value=="fr")
		db.failedWrites=math.huge
		b:send("Preference","Language","","de")
		b:send("Equip","Ice")
		advance(2)
		local newer=db.map:GetAsync("User_17")
		assert(newer and newer.changes.Equip.value=="Ice" and newer.changes["Language/"].value=="de")
		assert(newer.changes.Equip.at>stale.changes.Equip.at and db.map.expiration>clock()+21000)
		assert(db.data.progress.coins==135 and db.data.preferences.settings.Language=="fr")
		local clean,reader=restart(db)
		local function paidOnce(p)
			receipt(p)
			assert(p.progress.xp==560 and p.progress.mastery.Neji==80 and p.progress.coins==15)
			assert(p.progress.purchased.Wind and p.progress.purchased.Ice and p.progress.equipped=="Ice")
			assert(p.preferences.settings.Language=="de" and p.preferences.settings.ReplayTutorialArena)
		end
		paidOnce(clean.data)
		assert(reader:event("Cosmetic")==1 and reader:event("Saved")==0)
		clean.map.data,clean.map.expiration=stale,clock()+21600
		local replay,last=restart(clean)
		paidOnce(replay.data)
		assert(last:event("Cosmetic")==0 and last:event("Saved")==0)
		print("PASS concurrent cleanup retained language, tutorial and later purchase, stale replay cost zero")
	end
end
