--!strict
-- The only persisted aggregate. The transaction takes the current storage value,
-- never a copy of the profile that happened to be loaded in the village.
local Progress = require("./AccountProgress")
local Preferences = require("./AccountPreferences")
local Heroes = require("../Config/HeroConfig").Heroes
local Profile = {}
local VERSION = 2
local HISTORY = 12
local RECEIPTS = 128
-- A relay can surface an unobserved older result after the hot receipt window
-- has rolled. Preserve exact IDs across at least a six-hour relay lifetime,
-- even at the minimum eligible match duration of 45 s (480 games).
local RETIRED = 512
local counters = {"games","wins","kills","deaths","assists"}
type Totals = {games:number, wins:number, kills:number, deaths:number, assists:number}
export type Entry = {
	userId:number, hero:string, won:boolean, draw:boolean, kills:number, deaths:number, assists:number,
	damage:number, objectives:number, defense:number, distinct:number, eligible:boolean,
}
export type Result = {id:string, at:number, mode:string, entry:Entry}
export type Change = {key:string, hero:string, value:any, at:number}
export type Batch = {matches:{Result}, changes:{[string]:Change}}
export type Notice = {event:string, payload:any}
type Row = {
	id:string, mode:string, hero:string, won:boolean, draw:boolean, at:number,
	kills:number, deaths:number, assists:number, grant:Progress.Grant?,
}
export type Data = {
	version:number, progress:Progress.State, preferences:any, modes:{[string]:Totals},
	history:{Row}, receipts:{[string]:number}, through:number, stamps:{[string]:number},
	pending:Batch?, retired:{[string]:number}, sealed:number, review:{Result}?,
}

local function counts():Totals
	return {games=0,wins=0,kills=0,deaths=0,assists=0}
end

local function count(n:any):number
	assert(type(n)=="number" and n>=0 and n<math.huge and n%1==0,"Invalid profile counter")
	return n
end

local function copy(value:any):any
	if type(value)~="table" then return value end
	local out = {}
	for k,v in value do out[k]=copy(v) end
	return out
end

-- A recognized partial v1 profile can be upgraded. Reject incompatible data
-- instead of silently creating a new account on top of it.
function Profile.migrate(raw:any):Data
	if raw==nil then
		return {version=VERSION,progress=Progress.new(),preferences=Preferences.new(),
			modes={Arena=counts(),SingleLane=counts()},history={},receipts={},through=0,stamps={},retired={},sealed=0}
	end
	assert(type(raw)=="table" and (raw.version==1 or raw.version==VERSION),"Unknown profile version")
	local p:any=copy(raw)
	if p.version==1 then
		assert(p.accountXP~=nil or p.coins~=nil or p.mastery~=nil or p.modes~=nil
			or p.preferences~=nil,"Unrecognized v1 profile")
		local progress=Progress.new()
		progress.xp=count(p.accountXP or 0)
		progress.coins=count(p.coins or 0)
		for hero,xp in p.mastery or {} do
			if Heroes[hero] and count(xp)>0 then progress.mastery[hero]=xp end
		end
		p.progress=progress
		p.accountXP,p.coins,p.mastery=nil,nil,nil
		p.modes=p.modes or {}
		for _,mode in {"SingleLane","Arena"} do
			local old=p.modes[mode] or {}
			for _,k in counters do old[k]=count(old[k] or 0) end
			p.modes[mode]=old
		end
		p.history,p.receipts,p.through,p.stamps=p.history or {},p.receipts or {},p.through or 0,{}
		p.version=VERSION
	end
	assert(type(p.history)=="table" and type(p.receipts)=="table" and type(p.stamps)=="table","Invalid account ledger")
	assert(p.pending==nil or (type(p.pending)=="table" and type(p.pending.matches)=="table"
		and type(p.pending.changes)=="table"),"Invalid pending operations")
	-- Legacy profiles have no exact IDs below their original watermark.
	if p.retired==nil and p.sealed==nil then p.retired,p.sealed={},p.through end
	assert(type(p.retired)=="table" and count(p.sealed)<=count(p.through),"Invalid receipt window")
	local latestArchived=p.sealed
	for _,window in {p.receipts,p.retired} do
		for id,at in window do
			assert(type(id)=="string","Invalid result identity")
			count(at)
			if window==p.retired then latestArchived=math.max(latestArchived,at) end
		end
	end
	-- A legacy v2 writer during a rolling restart can move through without
	-- retaining the corresponding IDs. Do not reopen its duplicate window.
	if p.through>latestArchived then p.retired,p.sealed={},p.through end
	for key,at in p.stamps do
		assert(type(key)=="string" and type(at)=="number" and at>=0 and at<math.huge,"Invalid edit timestamp")
	end
	for _, mode in {"SingleLane","Arena"} do
		for _,k in counters do count(p.modes[mode][k]) end
	end
	local a=p.progress
	count(a.coins)
	count(a.xp)
	count(a.latestDay)
	assert(type(a.equipped)=="string" and type(a.purchased)=="table" and type(a.days)=="table"
		and type(a.achievements)=="table" and type(a.mastery)=="table","Invalid progression")
	for _,xp in a.mastery do count(xp) end
	for _,value in a.achievements do count(value) end
	for _,day in a.days do
		assert(type(day.heroes)=="table" and type(day.values)=="table","Invalid daily progress")
		for _,value in day.values do count(value) end
	end
	p.preferences=Preferences.migrate(p.preferences)
	return p
end

local function accept(p:Data,r:Result):Progress.Grant?
	local e=r.entry
	if p.receipts[r.id] or p.retired[r.id] or r.at<=p.sealed or r.id=="" or not e.eligible or not Heroes[e.hero]
		or (r.mode~="Arena" and r.mode~="SingleLane") then return nil end
	local g=Progress.grant(p.progress,{
		hero=e.hero,mode=r.mode,at=r.at,won=e.won,eligible=e.eligible,
		assists=e.assists,damage=e.damage,objectives=e.objectives,defense=e.defense,distinct=e.distinct,
	})
	local mode=p.modes[r.mode]
	mode.games+=1
	if e.won then mode.wins+=1 end
	mode.kills+=e.kills
	mode.deaths+=e.deaths
	mode.assists+=e.assists
	table.insert(p.history,{id=r.id,mode=r.mode,hero=e.hero,won=e.won,draw=e.draw,at=r.at,
		kills=e.kills,deaths=e.deaths,assists=e.assists,grant=g})
	table.sort(p.history,function(x:Row,y:Row) return x.at>y.at or (x.at==y.at and x.id>y.id) end)
	if #p.history>HISTORY then table.remove(p.history) end
	p.receipts[r.id]=r.at
	local n,oldest=0,math.huge
	for _,at in p.receipts do n+=1; oldest=math.min(oldest,at) end
	if n>RECEIPTS then
		p.through=math.max(p.through,oldest)
		for id,at in p.receipts do
			if at<=oldest then p.retired[id],p.receipts[id]=at,nil end
		end
		n,oldest=0,math.huge
		for _,at in p.retired do n+=1;oldest=math.min(oldest,at) end
		while n>RETIRED do
			p.sealed=oldest
			oldest=math.huge
			for id,at in p.retired do
				if at<=p.sealed then p.retired[id]=nil;n-=1 else oldest=math.min(oldest,at) end
			end
		end
	end
	return g
end

function Profile.slot(key:string,hero:string):string
	if key=="FavoriteHero" then return key end
	if key=="Reset" or key=="Favorites" or key:sub(1,3)=="Pin" then return "Layout/"..hero end
	return key.."/"..hero
end

-- Deltas live under the same key as their receipts. A retry on another server
-- must retain the original result and UTC date, even if a new round has begun.
function Profile.merge(first:Batch?,second:Batch?,owner:number):Batch
	local out:Batch={matches={},changes={}}
	local known:{[string]:boolean}={}
	local function append(batch:Batch?)
		if not batch then return end
		for _,r in batch.matches do
			assert(r.entry.userId==owner and r.entry.eligible and Heroes[r.entry.hero] and r.id~=""
				and (r.mode=="SingleLane" or r.mode=="Arena"),"Invalid queued match")
			count(r.at)
			if not known[r.id] then
				known[r.id]=true
				table.insert(out.matches,r)
			end
		end
		for slot,c in batch.changes do
			local prev=out.changes[slot]
			if not prev or prev.at<c.at then out.changes[slot]=c end
		end
	end
	append(first)
	append(second)
	table.sort(out.matches,function(a:Result,b:Result) return a.at<b.at or (a.at==b.at and a.id<b.id) end)
	return out
end

function Profile.stage(raw:any,batch:Batch,owner:number):Data
	local p=Profile.migrate(raw)
	p.pending=Profile.merge(p.pending,batch,owner)
	return p
end

local function settle(p:Data,batch:Batch,notices:{Notice}?)
	for _,r in batch.matches do
		local hero=r.entry.hero
		local before=if notices then Progress.totals(p.progress,hero) else nil
		local grant=accept(p,r)
		if notices then
			if grant then
				local daily,achievements=Progress.rewards(grant)
				table.insert(notices,{event="Saved",payload={id=r.id,mode=r.mode,hero=hero,grant=grant,
					before=before,after=Progress.totals(p.progress,hero),daily=daily,
					achievements=achievements,cosmetics=#grant.milestones}})
			else
				table.insert(notices,{event="Duplicate",payload={id=r.id,mode=r.mode}})
			end
		end
	end
	for slot,c in batch.changes do
		if (p.stamps[slot] or 0)>=c.at then continue end
		if c.key=="Equip" then
			-- Stamp even a rejected purchase. An old request that lost the race
			-- for the final tokens must never charge a later balance on retry.
			local balance=p.progress.coins
			if Progress.equip(p.progress,c.value) and notices then
				local spent=balance-p.progress.coins
				table.insert(notices,{event="Cosmetic",payload={seal=c.value,spent=spent,
					balance=p.progress.coins,paid=spent>0}})
			end
		elseif c.key=="Layout" then
			-- The validated layout is replaced as a unit, including resets.
			p.preferences.loadouts[c.hero]=copy(c.value)
		else
			Preferences.apply(p.preferences,c.key,c.hero,c.value)
		end
		p.stamps[slot]=c.at
	end
end

function Profile.commit(raw:any,batch:Batch,owner:number,notices:{Notice}):Data
	local p=Profile.stage(raw,batch,owner)
	local pending=p.pending :: Batch
	-- A legacy pending entry can be the last surviving copy. Once the exact
	-- ID window is gone, retain its evidence separately from automatic retries.
	-- Never infer a credit from the timestamp alone or evict unresolved rows.
	for _,r in pending.matches do
		if r.at<=p.sealed and not p.receipts[r.id] and not p.retired[r.id] then
			local review=Profile.merge({matches=p.review or {},changes={}},{matches={r},changes={}},owner)
			assert(#review.matches<=16,"Review capacity reached")
			p.review=review.matches
		end
	end
	settle(p,pending,notices)
	p.pending=nil
	return p
end

function Profile.apply(raw:any, batch:Batch):Data
	local p=Profile.migrate(raw)
	settle(p,batch,nil)
	return p
end

function Profile.snapshot(p:Data, now:number, matchId:string?, roundId:number?)
	local view:any=Progress.snapshot(p.progress,now)
	view.status="Ready"
	view.preferences=p.preferences
	view.modes=p.modes
	view.history={}
	for _,row in p.history do
		table.insert(view.history,{at=row.at,mode=row.mode,hero=row.hero,won=row.won,draw=row.draw,
			kills=row.kills,deaths=row.deaths,assists=row.assists})
		if matchId==row.id and roundId and row.grant then
			view.result=Progress.result(row.grant,roundId)
		end
	end
	return view
end
return table.freeze(Profile)
