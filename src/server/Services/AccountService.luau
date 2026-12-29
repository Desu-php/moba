--!strict
-- One serial worker per user. Only deltas from server-owned state are replayed
-- after a conflict, never the village's cached profile or a client snapshot.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local DataStores=game:GetService("DataStoreService")
local Studio=game:GetService("RunService"):IsStudio()
local Profile=require(Storage.Shared.Game.AccountProfile)
local Progress=require(Storage.Shared.Game.AccountProgress)
local Preferences=require(Storage.Shared.Game.AccountPreferences)
local Completion=require(script.Parent.RoundContribution)
local Service={}
export type Entry=Profile.Entry
type Session={
	id:number, player:Player?, profile:Profile.Data?, pending:Profile.Batch,
	busy:boolean, read:boolean, due:number, failed:boolean, loaded:number,
	lastRead:number, lastEquip:number, tokens:number, tokenTime:number,
	match:string?, epoch:number?, ineligible:boolean, preferences:any,
}

local sessions:{[number]:Session}={}
local remote=Instance.new("RemoteEvent")
local closing=false
local store:DataStore?=nil
local studioData:{[number]:Profile.Data}={}
local function batch():Profile.Batch return {matches={},changes={}} end

local function session(id:number):Session
	if not sessions[id] then
		sessions[id]={
			id=id,player=nil,profile=nil,pending=batch(),busy=false,read=false,due=math.huge,
			failed=false,loaded=-math.huge,lastRead=-math.huge,lastEquip=-math.huge,
			tokens=30,tokenTime=os.clock(),match=nil,epoch=nil,ineligible=false,preferences=nil,
		}
	end
	return sessions[id]
end

local function publish(s:Session)
	local player=s.player
	if not player or player.Parent~=Players then return end
	local p=s.profile
	if s.failed or not p then
		remote:FireClient(player,{status=if s.failed then "Unavailable" else "Loading"})
		return
	end
	local view=Profile.snapshot(p,os.time(),s.match,s.epoch)
	view.preferences=s.preferences
	if s.ineligible then view.result={roundId=s.epoch,eligible=false} end
	remote:FireClient(player,view)
end

local function access(id:number, write:Profile.Batch?):Profile.Data
	-- Studio is always isolated, even when the live game's Studio API access is enabled.
	if Studio then
		if write then studioData[id]=Profile.apply(studioData[id],write) end
		return Profile.migrate(studioData[id])
	end
	local db=store or DataStores:GetDataStore("ShinobiProfiles")
	store=db
	local key="User_"..id
	if write then
		local updated=db:UpdateAsync(key,function(current:any,info:DataStoreKeyInfo?)
			return Profile.apply(current,write), {id}, if info then info:GetMetadata() else {}
		end)
		assert(updated~=nil,"Update was cancelled")
		return updated :: any
	end
	local options=Instance.new("DataStoreGetOptions")
	options.UseCache=false
	local raw=db:GetAsync(key,options)
	return Profile.migrate(raw)
end

local function dirty(s:Session):boolean
	return #s.pending.matches>0 or next(s.pending.changes)~=nil
end

local function run(s:Session)
	while s.read or dirty(s) do
		if not s.player and not dirty(s) then break end
		if not s.read and not closing and s.player and s.due>os.clock() then
			task.wait(math.min(.25,s.due-os.clock()))
			continue
		end
		local write:Profile.Batch?=nil
		if dirty(s) then
			write,s.pending,s.due=s.pending,batch(),math.huge
		end
		s.read=false
		local attempts=0
		while true do
			local ok,data=pcall(access,s.id,write)
			if ok then
				s.profile,s.failed,s.loaded=data,false,os.clock()
				-- Preserve edits queued while Roblox was resolving this request.
				if not dirty(s) or not s.preferences then s.preferences=Preferences.migrate(data.preferences) end
				publish(s)
				break
			end
			attempts+=1
			if attempts==3 then
				s.failed=true
				publish(s)
				warn("[Account] Profile request failed, retrying without replacing stored data")
			end
			if not write and (attempts>=4 or not s.player or dirty(s)) then break end
			if write and attempts>=10 then
				warn("[Account] Could not persist pending changes after retries")
				break
			end
			local untilTime=os.clock()+math.min(20,2^(attempts-1))+math.random()*.3
			repeat task.wait(if closing then .5 else .25) until closing or os.clock()>=untilTime
				or (not write and (dirty(s) or not s.player))
		end
	end
	s.busy=false
	if not s.player then sessions[s.id]=nil end
end

local function schedule(s:Session)
	if s.busy then return end
	s.busy=true
	task.defer(run,s)
end

local function join(player:Player)
	local s=session(player.UserId)
	if s.player==player then return end
	s.player=player
	s.read=true
	schedule(s)
	-- The destination can load before the departing match's UpdateAsync commits.
	if not Studio and player:GetJoinData().SourceGameId==game.GameId then
		task.delay(10,function()
			if s.player==player and not closing and not s.busy then s.read=true; schedule(s) end
		end)
	end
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
	if action=="Equip" then
		if player:GetAttribute("InVillage")~=true or now-s.lastEquip<1 then return end
		s.lastEquip=now
		local preview=table.clone(s.profile.progress)
		preview.purchased=table.clone(preview.purchased)
		if not Progress.equip(preview,key) then publish(s);return end
		s.pending.changes.Equip={key="Equip",hero="",value=key,at=workspace:GetServerTimeNow()}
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
		s.pending.changes[slot]={key=key,hero=hero,value=value,at=workspace:GetServerTimeNow()}
		s.due=math.min(s.due,now+6)
	else return end
	schedule(s)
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
		current.match,current.epoch,current.ineligible=id,round,not entry.eligible
		if entry.eligible then
			table.insert(current.pending.matches,{id=id,mode=mode,at=at,entry=entry})
			current.due=0
			schedule(current)
		else publish(current) end
	end
end

function Service.start()
	remote.Name="Account"
	remote.OnServerEvent:Connect(request)
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		local s=sessions[player.UserId]
		if not s or s.player~=player then return end
		s.player=nil
		s.due=0
		schedule(s)
	end)
	for _,player in Players:GetPlayers() do join(player) end
	remote.Parent=Storage
	game:BindToClose(function()
		closing=true
		local deadline=os.clock()+25
		repeat
			local count=0
			for _,s in sessions do
				if dirty(s) then schedule(s) end
				if s.busy then count+=1 end
			end
			if count==0 then return end
			task.wait(.1)
		until os.clock()>=deadline
		warn("[Account] Shutdown deadline reached with unsaved profiles")
	end)
end
return Service
