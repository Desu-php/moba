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
local counters = {"games","wins","kills","deaths","assists"}
type Totals = {games:number, wins:number, kills:number, deaths:number, assists:number}
export type Entry = {
	userId:number, hero:string, won:boolean, draw:boolean, kills:number, deaths:number, assists:number,
	damage:number, objectives:number, defense:number, distinct:number, eligible:boolean,
}
export type Result = {id:string, at:number, mode:string, entry:Entry}
export type Change = {key:string, hero:string, value:any, at:number}
export type Batch = {matches:{Result}, changes:{[string]:Change}}
type Row = {
	id:string, mode:string, hero:string, won:boolean, draw:boolean, at:number,
	kills:number, deaths:number, assists:number, grant:Progress.Grant?,
}
export type Data = {
	version:number, progress:Progress.State, preferences:any, modes:{[string]:Totals},
	history:{Row}, receipts:{[string]:number}, through:number, stamps:{[string]:number},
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
			modes={Arena=counts(),SingleLane=counts()},history={},receipts={},through=0,stamps={}}
	end
	assert(type(raw)=="table" and (raw.version==1 or raw.version==VERSION),"Unknown profile version")
	local p:any=copy(raw)
	if p.version==1 then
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
	count(p.through)
	for _, mode in {"SingleLane","Arena"} do
		for _,k in counters do count(p.modes[mode][k]) end
	end
	local a=p.progress
	count(a.coins)
	count(a.xp)
	count(a.latestDay)
	assert(type(a.equipped)=="string" and type(a.purchased)=="table" and type(a.days)=="table"
		and type(a.achievements)=="table" and type(a.mastery)=="table","Invalid progression")
	p.preferences=Preferences.migrate(p.preferences)
	return p
end

local function accept(p:Data,r:Result):boolean
	local e=r.entry
	if p.receipts[r.id] or r.at<=p.through or r.id=="" or not e.eligible or not Heroes[e.hero]
		or (r.mode~="Arena" and r.mode~="SingleLane") then return false end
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
		-- The watermark still rejects replays after the UI and ID windows roll off.
		p.through=oldest
		for id,at in p.receipts do if at<=oldest then p.receipts[id]=nil end end
	end
	return true
end

function Profile.slot(key:string,hero:string):string
	if key=="FavoriteHero" then return key end
	if key=="Reset" or key=="Favorites" or key:sub(1,3)=="Pin" then return "Layout/"..hero end
	return key.."/"..hero
end

function Profile.apply(raw:any, batch:Batch):Data
	local p=Profile.migrate(raw)
	for _,r in batch.matches do accept(p,r) end
	for slot,c in batch.changes do
		if (p.stamps[slot] or 0)>=c.at then continue end
		if c.key=="Equip" then
			if not Progress.equip(p.progress,c.value) then continue end
		elseif c.key=="Layout" then
			-- The validated layout is replaced as a unit, including resets.
			p.preferences.loadouts[c.hero]=copy(c.value)
		else
			Preferences.apply(p.preferences,c.key,c.hero,c.value)
		end
		p.stamps[slot]=c.at
	end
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
