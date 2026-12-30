--!strict
-- This module has no Roblox dependencies. Session IDs are funnel arguments only.
local Core = {}
local paths: {[string]: {string}} = {
	Onboarding = {"Joined","Loading","Village","Mode","Queued","Formed","Draft","Chosen","Battle","Finished","Results"},
	Battles = {"First","Second","Third"},
	TrainingToPvP = {"Training","PvP"},
	Transfer = {"Start","Arrived"},
}
local metrics = {
	SearchSource=true, PartySearch=true, FirstBattleSeconds=true, NextBattleSeconds=true, NoBattle=true,
	LoadSeconds=true, HeroSeconds=true, Search=true, SearchEnd=true, QueueSeconds=true,
	TransferError=true, ReturnAttempt=true, ReturnOutcome=true, MatchStart=true, MatchEnd=true,
	RoundStart=true, RoundEnd=true,
	MatchSeconds=true, Departure=true, AfterDeath=true, Pick=true, Win=true, SideWin=true,
	Kills=true, Deaths=true, Assists=true, Damage=true, ResultsViewed=true, Replay=true,
	Training=true, Lesson=true, FirstPvP=true, Progress=true, Reward=true, Storage=true,
	Save=true, FightDelay=true, AssetErrors=true, NetworkMs=true, SlowFrames=true,
}
local devices: {[string]: boolean} = {PC=true, Phone=true, Tablet=true, Other=true}
local routes: {[string]: boolean} = {Match=true, Return=true, Party=true, Rejoin=true}
local formats: {[string]: boolean} = {Any0=true, Arena0=true, SingleLane0=true, Village=true, Arena4Bots=true, SingleLane2Bots=true}
for n=2,10,2 do
	formats["SingleLane"..n] = true
	if n<=8 then formats["Arena"..n] = true end
end
local function integer(x:any, low:number, high:number):boolean
	return type(x)=="number" and x>=low and x<=high and x%1==0
end

function Core.format(mode:any, size:any, bots:boolean): string
	if size==0 and not bots and (mode=="Any" or mode=="SingleLane" or mode=="Arena") then return mode.."0" end
	if (mode=="Arena" or mode=="SingleLane") and integer(size,2,10) then
		local key = mode..tostring(size)..(if bots then "Bots" else "")
		if formats[key] then return key end
	end
	return "Village"
end

function Core.device(value:any):string
	return if type(value)=="string" and devices[value] then value else "Other"
end

function Core.open(guid:string, now:number, raw:any):any
	local s:any = {id=guid, origin=now, arrival=now, format="Village", device="Other", battles=0,
		step=0, seen={}, recent={}, counters={}, nextClient=0, clientTokens=10}
	-- TeleportData is visible to the client. Never put rewards, identities,
	-- a reservation or any authoritative gameplay state into this payload.
	if type(raw)=="table" and type(raw[1])=="string" and #raw[1]==36
		and string.match(raw[1],"^[%x%-]+$") and integer(raw[2],math.floor(now)-86400,math.ceil(now)+5)
		and integer(raw[3],0,3) and integer(raw[4],0,#paths.Onboarding)
		and type(raw[5])=="string" and formats[raw[5]] and type(raw[6])=="string" and routes[raw[6]] then
		s.id,s.origin,s.battles,s.step,s.format,s.route = raw[1],raw[2],raw[3],raw[4],raw[5],raw[6]
		s.device=Core.device(raw[7])
		s.trained,s.pvp,s.action = raw[8]==true,raw[9]==true,raw[10]==true
		if integer(raw[13],math.floor(s.origin),math.ceil(now)) then s.firstVillage=raw[13] end
		if integer(raw[14],math.floor(s.origin),math.ceil(now)) then s.previousEnd=raw[14] end
		if type(raw[11])=="boolean" then s.new=raw[11] end
		if raw[6]=="Party" and integer(raw[12],math.floor(now)-86400,math.ceil(now)) then s.search=raw[12] end
	end
	return s
end

function Core.pack(s:any, route:string): {any}
	assert(routes[route])
	return {s.id,math.floor(s.origin),s.battles,s.step,s.format,route,s.device,s.trained==true,
		s.pvp==true,s.action==true,if s.new==nil then "Pending" else s.new,if s.search then math.floor(s.search) else 0,
		if s.firstVillage then math.floor(s.firstVillage) else -1, if s.previousEnd then math.floor(s.previousEnd) else -1}
end

function Core.once(s:any, key:string):boolean
	if s.seen[key] then return false end
	s.seen[key]=true
	table.insert(s.recent,key)
	if #s.recent>96 then s.seen[table.remove(s.recent,1) :: string]=nil end
	return true
end

-- Preserve first-step ordering even if the account read finishes after the
-- village has loaded. The client can never ask for a funnel step by number.
function Core.advance(s:any, index:number, send:(number)->())
	if index~=s.step+1 or index>#paths.Onboarding then return end
	s.step=index
	if s.new then send(index) end
end
function Core.identify(s:any, first:boolean, send:(number)->())
	if s.new~=nil then return end
	s.new=first
	if first then for i=1,s.step do send(i) end end
end

function Core.accept(s:any, now:number):boolean
	s.clientTokens=math.min(10,s.clientTokens+math.max(0,now-s.nextClient)*2)
	s.nextClient=now
	if s.clientTokens<1 then return false end
	s.clientTokens-=1
	return true
end

-- A rolling window, not a minute-boundary reset. Reserve capacity for save
-- receipts, failures and funnel events. No unbounded queue of player references.
function Core.limiter()
	local times:{[number]:number} = {}
	local first,last=1,0
	return function(now:number, online:number, priority:boolean):boolean
		local limit=120+20*math.max(0,online)
		while first<=last and times[first]<=now-60 do
			times[first]=nil
			first+=1
		end
		if first>last then first,last=1,0 end
		if last-first+1>= (if priority then limit else math.floor(limit*.85)) then return false end
		last+=1
		times[last]=now
		return true
	end
end

function Core.new(version:number, sink:(any,any)->(), allow:(boolean)->boolean, combat:{[string]:boolean})
	local out={errors=0, dropped=0, sent=0}
	local function send(p:any,s:any,event:any,detail:string?,priority:boolean)
		if not p or not s or not formats[s.format] or not devices[s.device] then return end
		if detail and (#detail>80 or not string.match(detail,"^[A-Za-z][A-Za-z0-9_%-]*$")) then return end
		if not allow(priority) then out.dropped+=1; return end
		event.fields={s.format,s.device.."-v"..version,detail or "All"}
		local ok=pcall(sink,p,event)
		if ok then out.sent+=1 else out.errors+=1 end
	end
	function out.custom(p:any,s:any,name:string,value:number,detail:string?,priority:boolean?)
		if not (metrics :: {[string]:boolean})[name] and not combat[name] then return end
		if type(value)~="number" or not (value>=0 and value<=1e12) then return end
		send(p,s,{kind="Custom",name=name,value=value},detail,priority==true)
	end
	function out.funnel(p:any,s:any,name:string,index:number,id:string?,detail:string?)
		if not paths[name] or not paths[name][index] then return end
		if name~="Onboarding" and (not id or #id~=36 or not string.match(id,"^[%x%-]+$")) then return end
		send(p,s,{kind="Funnel",name=name,step=index,label=paths[name][index],id=id},detail,true)
	end
	function out.coins(p:any,s:any,amount:number,balance:number,spent:boolean)
		if not integer(amount,1,1e12) or not integer(balance,0,1e12) then return end
		send(p,s,{kind="Economy",name="Tokens",value=amount,balance=balance,spent=spent},nil,true)
	end
	return out
end

Core.paths=table.freeze(paths)
Core.metrics=table.freeze(metrics)
return table.freeze(Core)
