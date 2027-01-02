--!strict
-- One worker per account. A request in flight always retains its immutable
-- delta. Later edits cannot acknowledge or replace a waiting result.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Studio=game:GetService("RunService"):IsStudio()
local Profile=require(Storage.Shared.Game.AccountProfile)
local Progress=require(Storage.Shared.Game.AccountProgress)
local Preferences=require(Storage.Shared.Game.AccountPreferences)
local Completion=require(script.Parent.RoundContribution)
local Store=require(script.Parent.AccountStore)
local Recovery=require(script.Parent.AccountRecovery)
local Service={}
export type Entry=Profile.Entry
type Observer=(Player,string,any)->()
type Session={
	id:number, player:Player?, profile:Profile.Data?, pending:Profile.Batch,
	sending:Profile.Batch?, journaled:boolean, refreshRelayAt:number, relayed:Profile.Batch?, relaying:boolean, retryRelayAt:number,
	busy:boolean, read:boolean, due:number, failed:boolean, loaded:number, retrying:boolean,
	lastRead:number, lastEquip:number, lastEdit:number, tokens:number, tokenTime:number,
	match:string?, epoch:number?, ineligible:boolean, preferences:any,
	refresh:thread?, notified:boolean, nextSave:number, urgent:boolean,
	ticket:string?, rescue:thread?, lastAttempt:number,
}

local sessions:{[number]:Session}={}
local remote=Instance.new("RemoteEvent")
local closing=false
local deadline=math.huge
local observer:Observer?=nil
local failures:{[string]:number}={}
local function batch():Profile.Batch return {matches={},changes={}} end

local function session(id:number):Session
	if not sessions[id] then
		sessions[id]={
			id=id,player=nil,profile=nil,pending=batch(),sending=nil,journaled=false,
			refreshRelayAt=0,relayed=nil,relaying=false,retryRelayAt=0,
			busy=false,read=false,due=math.huge,failed=false,loaded=-math.huge,retrying=false,
			lastRead=-math.huge,lastEquip=-math.huge,lastEdit=0,tokens=30,tokenTime=os.clock(),
			match=nil,epoch=nil,ineligible=false,preferences=nil,refresh=nil,notified=false,nextSave=-math.huge,urgent=false,
			ticket=nil,rescue=nil,lastAttempt=0,
		}
	end
	return sessions[id]
end

local function queued(s:Session):boolean
	return #s.pending.matches>0 or next(s.pending.changes)~=nil
end

local function dirty(s:Session):boolean return s.sending~=nil or queued(s) end

local overloaded=false
local function pressure()
	local waiting,owners=0,0
	for _,s in sessions do
		local n=#s.pending.matches+(if s.sending then #s.sending.matches else 0)
		if n>0 then waiting+=n;owners+=1 end
	end
	overloaded=waiting>=20 and owners>=2
end

function Service.canStartRewardedMatch():boolean
	return not closing and not overloaded and Recovery.available()
end

local function emit(s:Session,event:string,payload:any)
	local callback,player=observer,s.player
	if callback and player and player.Parent==Players then
		local ok=pcall(callback,player,event,payload)
		if not ok then warn("[Account] Observer failed") end
	end
end

local function failure(s:Session,stage:string,attempt:number)
	failures[stage]=(failures[stage] or 0)+1
	if attempt==1 or attempt==3 or attempt==10 or attempt%25==0 then
		warn(("[Account] %s failed, attempt %d"):format(stage,attempt))
		emit(s,"Failure",{stage=stage,attempt=attempt})
	end
end

-- Server diagnostics only. No per-user information or unbounded event log.
function Service.metrics()
	local waiting,durable,workers=0,0,0
	local unconfirmed,oldest,temporary,indexed,retries=0,0,0,0,0
	local function count(write:Profile.Batch)
		for _,result in write.matches do
			unconfirmed+=1
			oldest=math.max(oldest,os.time()-result.at)
		end
		for _,change in write.changes do
			unconfirmed+=1
			oldest=math.max(oldest,os.time()-change.at)
		end
	end
	for _,s in sessions do
		count(s.pending)
		if s.sending then count(s.sending) end
		if s.relayed then temporary+=1 end
		if s.ticket then indexed+=1 end
		if dirty(s) then waiting+=1 end
		if s.journaled and not queued(s) then durable+=1 end
		if s.busy then workers+=1 end
	end
	for _,stage in {"Budget","Journal","Profile"} do retries+=failures[stage] or 0 end
	return {waiting=waiting,durable=durable,workers=workers,failures=table.clone(failures),
		unconfirmed=unconfirmed,oldestSeconds=oldest,temporary=temporary,indexed=indexed,retries=retries,
		recovery=Recovery.metrics(),rewardedStarts=Service.canStartRewardedMatch()}
end

local function publish(s:Session)
	local player=s.player
	if not player or player.Parent~=Players then return end
	local p=s.profile
	if s.failed or not p then
		remote:FireClient(player,{status=if s.failed then "Unavailable" else "Loading",
			saving=dirty(s),retrying=s.retrying})
		return
	end
	local view=Profile.snapshot(p,os.time(),s.match,s.epoch)
	view.preferences=s.preferences
	view.saving=dirty(s)
	view.retrying=s.retrying
	view.purchasing=s.pending.changes.Equip~=nil or (s.sending~=nil and s.sending.changes.Equip~=nil)
	if s.ineligible then view.result={roundId=s.epoch,eligible=false} end
	remote:FireClient(player,view)
end

local function confirm(s:Session,data:Profile.Data)
	s.profile,s.failed,s.retrying,s.loaded=data,false,false,os.clock()
	if not queued(s) or not s.preferences then s.preferences=Preferences.migrate(data.preferences) end
	publish(s)
end

local function load(s:Session)
	local data,fresh=Store.load(s.id)
	local ok,rescue=pcall(Store.recover,s.id)
	if not ok then failure(s,"Relay",1);rescue=nil end
	if not s.notified then
		s.notified=true
		local settings=data.preferences.settings
		emit(s,"Loaded",{new=fresh,games=data.modes.SingleLane.games+data.modes.Arena.games,
			trained=settings.TutorialSingleLane=="Completed" or settings.TutorialArena=="Completed",
			preferences=data.preferences})
	end
	if data.pending or rescue then
		s.sending=Profile.merge(data.pending,rescue,s.id)
		s.journaled=rescue==nil
		s.relayed=rescue
		s.refreshRelayAt=0
		s.due=0
	end
	confirm(s,data)
end

local function flush(s:Session,attempt:number)
	if queued(s) then
		s.sending=Profile.merge(s.sending,s.pending,s.id)
		-- A previous immutable ticket remains discoverable until its own ACK.
		s.ticket=nil
		s.pending,s.due=batch(),math.huge
		s.journaled=false
	end
	local write=assert(s.sending)
	if not s.journaled then
		if not Studio and #write.matches>0 and not s.ticket then
			local ok,key=pcall(Store.prepare,s.id,write)
			if ok then s.ticket=key
			elseif key=="Budget" then error("Budget",0)
			else failure(s,"Index",attempt) end
		end
		-- With no ticket a standalone stage could become undiscoverable.
		-- In that case commit journals and settles in ONE profile UpdateAsync.
		if s.ticket or Studio or #write.matches==0 then
			Store.stage(s.id,write)
			s.journaled=true
		end
	end
	local data,notices=Store.commit(s.id,write)
	local ticket=s.ticket
	s.ticket=nil
	s.sending,s.journaled,s.refreshRelayAt=nil,false,0
	if #write.matches>0 then pressure() end
	-- Three edits may burst after an idle period. Sustained cosmetic/settings
	-- traffic costs two writes per eight seconds, leaving headroom for results.
	s.nextSave=math.max(s.nextSave,os.clock()-16)+8
	confirm(s,data)
	for _,notice in notices do emit(s,notice.event,notice.payload) end
	local acknowledged=Recovery.confirmed(data,write)
	if not acknowledged then failure(s,"Review",1) end
	if ticket and acknowledged and not pcall(Store.remove,ticket) then failure(s,"Cleanup",1) end
	if s.relayed then
		s.relayed=nil
		if acknowledged and not pcall(Store.clear,s.id,write) then failure(s,"Cleanup",1) end
	end
end

local function inBatch(write:Profile.Batch?,id:string):boolean
	if write then
		for _,r in write.matches do if r.id==id then return true end end
	end
	return false
end

local function covered(copy:Profile.Batch,write:Profile.Batch):boolean
	if copy==write then return true end
	for _,r in write.matches do if not inBatch(copy,r.id) then return false end end
	for slot,c in write.changes do
		if not copy.changes[slot] or copy.changes[slot].at<c.at then return false end
	end
	return true
end

local function backup(s:Session,attempt:number)
	if Studio or s.relaying or os.clock()<s.retryRelayAt then return end
	local write=if s.journaled then nil else s.sending
	-- A blocked load, journal or commit can have more results waiting behind
	-- it. Snapshot those too, without changing the worker's in-flight batch.
	if queued(s) then
		local valid,snapshot=pcall(Profile.merge,write,s.pending,s.id)
		if not valid then failure(s,"Relay",attempt);return end
		write=snapshot
	end
	if not write or (s.relayed and os.clock()<s.refreshRelayAt and covered(s.relayed,write)) then return end
	s.relaying=true
	local ok,delay=pcall(Store.backup,s.id,write)
	s.relaying=false
	if not ok then
		s.retryRelayAt=os.clock()+1
		failure(s,"Relay",attempt)
	elseif dirty(s) then
		s.refreshRelayAt,s.relayed=os.clock()+delay,write
	elseif s.profile and Recovery.confirmed(s.profile,write) and not pcall(Store.clear,s.id,write) then
		-- Durable commit finished first. Compare-and-clear preserves newer mail.
		failure(s,"Cleanup",1)
	end
end

local function watchdog(s:Session)
	if Studio or closing then return end
	if s.rescue then task.cancel(s.rescue) end
	local checks=0
	local function check()
		if closing or not dirty(s) then s.rescue=nil;return end
		checks+=1
		-- Keep the timer separate from either yielding provider. At most one
		-- relay call for this profile can be in flight at any time.
		if not s.relaying and os.clock()-s.lastAttempt>=1 then task.defer(backup,s,checks) end
		s.rescue=task.delay(5,check)
	end
	s.rescue=task.delay(1,check)
end

local function run(s:Session)
	local attempts=0
	while (s.read and s.player and not closing) or dirty(s) do
		if os.clock()>=deadline then break end
		local write=dirty(s)
		if write and not s.sending and s.player and not closing and #s.pending.matches==0 then
			local waitFor=math.max(s.due,s.nextSave)-os.clock()
			if waitFor>0 then task.wait(math.min(.25,waitFor));continue end
		end
		s.urgent=false
		if not write then s.read=false end
		s.lastAttempt=os.clock()
		local ok,err=pcall(function():string?
			if write then flush(s,attempts+1) else load(s) end
			return nil
		end)
		if ok then attempts=0;continue end
		attempts+=1
		local stage=if err=="Budget" then "Budget" elseif not write then "Load"
			elseif s.journaled then "Profile" else "Journal"
		failure(s,stage,attempts)
		if dirty(s) then
			if not s.retrying then s.retrying=true;publish(s) end
			-- A stalled emergency provider must not prevent the primary retry.
			task.defer(backup,s,attempts)
		elseif attempts>=4 or not s.player or closing then
			s.failed=true
			publish(s)
			continue
		else
			s.read=true
		end
		-- A detached profile with a durable pending batch can safely sleep
		-- until the next live reader. An unjournaled delta stays in the worker.
		if not s.player and s.journaled and not queued(s) and attempts>=10 then break end
		local shutdown=closing
		local pause=if closing then 1 else math.min(20,2^math.min(attempts-1,5))
		local untilTime=math.min(deadline,os.clock()+pause+math.random()*.3)
		while os.clock()<untilTime and not s.urgent and closing==shutdown do
			task.wait(math.min(.25,untilTime-os.clock()))
		end
	end
	s.busy=false
	if s.rescue then task.cancel(s.rescue);s.rescue=nil end
	if not s.player and (not dirty(s) or (s.journaled and not queued(s))) then
		sessions[s.id]=nil
		if overloaded then pressure() end
	end
end

local function schedule(s:Session)
	if s.busy or os.clock()>=deadline then return end
	s.busy=true
	task.defer(run,s)
end

local function cancelRefresh(s:Session)
	if s.refresh then task.cancel(s.refresh);s.refresh=nil end
end

local function join(player:Player)
	if closing then return end
	local s=session(player.UserId)
	if s.player==player then return end
	cancelRefresh(s)
	s.player,s.read,s.notified=player,true,false
	s.urgent=true
	schedule(s)
	if Studio then return end
	-- A new server can read before the old one has even journaled. Keep a
	-- low-rate reconciliation while connected, including non-teleport rejoins.
	local function refresh()
		s.refresh=nil
		if s.player~=player or closing then return end
		if not s.busy then s.read=true;schedule(s) end
		s.refresh=task.delay(120,refresh)
	end
	s.refresh=task.delay(10,refresh)
end

local function request(player:Player, action:any, key:any, hero:any, value:any)
	local s=sessions[player.UserId]
	if not s or s.player~=player or closing then return end
	local now=os.clock()
	if action=="Read" then
		if now-s.lastRead<1 then return end
		s.lastRead=now
		if not s.busy and (not s.profile or s.failed or now-s.loaded>60) then
			s.read=true
			schedule(s)
		else publish(s) end
		return
	end
	if not s.profile or s.failed or type(key)~="string" or #key>64 then return end
	local wasDirty=dirty(s)
	local stamp=math.max(workspace:GetServerTimeNow(),s.lastEdit+.0001)
	if action=="Equip" then
		if player:GetAttribute("InVillage")~=true or now-s.lastEquip<1 then return end
		s.lastEquip=now
		if s.pending.changes.Equip or (s.sending and s.sending.changes.Equip) then publish(s);return end
		local preview=table.clone(s.profile.progress)
		preview.purchased=table.clone(preview.purchased)
		if not Progress.equip(preview,key) then publish(s);return end
		s.pending.changes.Equip={key="Equip",hero="",value=key,at=stamp}
		s.due=math.min(s.due,now+.25)
	elseif action=="Preference" then
		if type(hero)~="string" or #hero>40 then return end
		s.tokens=math.min(30,s.tokens+10*(now-s.tokenTime))
		s.tokenTime=now
		if s.tokens<1 then return end
		s.tokens-=1
		if not Preferences.apply(s.preferences,key,hero,value) then return end
		local slot=Profile.slot(key,hero)
		if slot=="Layout/"..hero then
			key="Layout"
			value=Preferences.migrate(s.preferences).loadouts[hero]
		end
		s.pending.changes[slot]={key=key,hero=hero,value=value,at=stamp}
		s.due=math.min(s.due,now+6)
	else return end
	s.lastEdit=stamp
	schedule(s)
	if action=="Equip" or not wasDirty then publish(s) end
end

function Service.finish(folder:Folder,mode:string,reason:string,entries:{Entry})
	if workspace:GetAttribute("TrainingSize")~=nil or not Completion.completed(mode,reason) then return end
	local match=folder:GetAttribute("MatchId")
	local round=folder:GetAttribute("RoundId")
	assert(typeof(match)=="string" and match~="" and typeof(round)=="number","Missing match identity")
	local id=match.."/"..round
	local at=os.time()
	for _,entry in entries do
		local s=sessions[entry.userId]
		if not s and not entry.eligible then continue end
		local current=s or session(entry.userId)
		if not current.epoch or round>=current.epoch or current.match~=match.."/"..current.epoch then
			current.match,current.epoch,current.ineligible=id,round,not entry.eligible
		end
		if entry.eligible then
			local data=current.profile
			if (data and (data.receipts[id] or data.retired[id])) or inBatch(current.pending,id)
				or inBatch(current.sending,id) then
				emit(current,"Duplicate",{id=id,mode=mode})
				publish(current)
				continue
			end
			table.insert(current.pending.matches,{id=id,mode=mode,at=at,entry=table.clone(entry)})
			current.due,current.urgent=0,true
			schedule(current)
			-- Do not depend on BindToClose or a DataStore timeout. Also cover
			-- a second result behind a stalled read, save or cosmetic action.
			watchdog(current)
			emit(current,"Queued",{id=id,mode=mode})
		end
		publish(current)
	end
	pressure()
end

function Service.start(onEvent:Observer?)
	observer=onEvent
	Recovery.start(function(id:number)
		local s=sessions[id]
		return s~=nil and s.busy and os.clock()-s.lastAttempt<45
	end)
	remote.Name="Account"
	remote.OnServerEvent:Connect(request)
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		local s=sessions[player.UserId]
		if not s or s.player~=player then return end
		cancelRefresh(s)
		s.player,s.due,s.urgent=nil,0,true
		s.profile,s.preferences=nil,nil
		schedule(s)
	end)
	for _,player in Players:GetPlayers() do join(player) end
	remote.Parent=Storage
	game:BindToClose(function()
		closing=true
		Recovery.stop()
		deadline=os.clock()+25
		local checkAt=os.clock()+1
		local checks=0
		for _,s in sessions do
			cancelRefresh(s)
			if s.rescue then task.cancel(s.rescue);s.rescue=nil end
		end
		repeat
			local count=0
			local check=os.clock()>=checkAt
			if check then checks+=1;checkAt=os.clock()+1 end
			for _,s in sessions do
				if dirty(s) then
					schedule(s)
					-- A stalled DataStore call never reaches the worker's
					-- error path. Keep the shutdown deadline independent of both APIs.
					if check and not Studio and not s.relaying and os.clock()>=s.retryRelayAt
						and (queued(s) or (not s.journaled and (s.sending~=s.relayed or os.clock()>=s.refreshRelayAt))) then
						task.defer(backup,s,checks)
					end
				end
				if s.busy then count+=1 end
			end
			if count==0 then return end
			task.wait(math.clamp(deadline-os.clock(),0,.1))
		until os.clock()>=deadline
		for _,s in sessions do
			if dirty(s) then failure(s,"Shutdown",1) end
		end
		local stats=Service.metrics()
		warn(("[Account] Shutdown with %d pending profiles, %d journaled"):format(stats.waiting,stats.durable))
	end)
end
return Service
