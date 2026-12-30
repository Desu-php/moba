--!strict
-- Pure component of the account transaction. No Player, combat profile, clock,
-- network or I/O here. The profile ledger accepts a result ID once BEFORE grant.
local Config = require("../Config/MasteryConfig")
local Heroes = require("../Config/HeroConfig").Heroes

type Counts = {[string]:number}
type Flags = {[string]:boolean}
type Day = {values:Counts, heroes:Flags}
export type State = {
	xp:number, mastery:Counts, coins:number, equipped:string, purchased:Flags,
	achievements:Counts, days:{[string]:Day}, latestDay:number,
}
export type Match = {
	mode:string, hero:string, won:boolean, eligible:boolean, at:number,
	assists:number, damage:number, objectives:number, defense:number, distinct:number,
}
export type Grant = {
	eligible:boolean, hero:string, won:boolean, accountXP:number, heroXP:number, coins:number,
	assists:number, defense:number, objectives:number, distinct:number, contribution:number,
	unlocks:{string}, milestones:{number},
}
type Task = {id:string, title:string, target:number, coins:number}
type Seal = {id:string, tier:number, price:number, hero:string?, level:number?}
local Progress = {}
local daySeconds = 86400
local heroIds: {string} = {}
for id in Heroes do table.insert(heroIds,id) end
table.sort(heroIds)

local seals: {Seal} = {}
local byId: {[string]:Seal} = {}
local function add(seal:Seal)
	table.insert(seals,seal)
	byId[seal.id] = seal
end
for _, item in Config.Seals do
	add({id=item.id,price=item.price,tier=item.tier})
end
for _, hero in heroIds do
	for tier, level in Config.Milestones do
		add({id=hero.."/"..level,hero=hero,level=level,price=0,tier=tier})
	end
end

function Progress.new(): State
	return {xp=0, mastery={}, coins=0, equipped="Plain", purchased={}, achievements={}, days={}, latestDay=0}
end

local function owns(p:State, seal:Seal):boolean
	if seal.hero and seal.level then
		return (p.mastery[seal.hero] or 0) >= Config.Mastery[seal.level]
	end
	return seal.price==0 or p.purchased[seal.id]==true
end

function Progress.equip(p:State, id:string):boolean
	local seal = byId[id]
	if not seal then return false end
	if not owns(p,seal) then
		if seal.hero or p.coins < seal.price then return false end
		p.coins -= seal.price
		p.purchased[id] = true
	end
	p.equipped = id
	return true
end

local function length(t: {[string]:any}):number
	local n=0
	for _ in t do n+=1 end
	return n
end

local function advance(tasks:{Task}, values:Counts, scores:Counts, grant:Grant)
	for _, t in tasks do
		local previous = values[t.id] or 0
		local current = math.min(t.target,math.max(previous,scores[t.id] or 0))
		values[t.id] = current
		if previous < t.target and current == t.target then
			grant.coins += t.coins
			table.insert(grant.unlocks,t.id)
		end
	end
end

local function daily(p:State, r:Match, grant:Grant)
	-- A late commit across midnight can settle yesterday, but can never
	-- roll today's tasks back or reopen a discarded day.
	local date = math.floor(r.at/daySeconds)
	if date < p.latestDay-1 then return end
	if date > p.latestDay then
		p.latestDay = date
		for key in p.days do
			if (tonumber(key) or 0) < date-1 then p.days[key]=nil end
		end
	end
	local key = tostring(date)
	local day:Day = p.days[key] or {values={},heroes={}}
	p.days[key] = day
	day.heroes[r.hero] = true
	advance(Config.Daily,day.values,{
		play=1, xp=(day.values.xp or 0)+grant.accountXP, dailyHeroes=length(day.heroes),
	},grant)
end

function Progress.grant(p:State, r:Match):Grant
	local g:Grant = {
		eligible=false,hero=r.hero,won=r.won,accountXP=0,heroXP=0,coins=0,
		assists=r.assists,defense=r.defense,objectives=r.objectives,distinct=r.distinct,
		contribution=0,unlocks={},milestones={},
	}
	local arena = r.mode=="Arena"
	if not r.eligible or not Heroes[r.hero] or (not arena and r.mode~="SingleLane") then return g end
	local m = Config.Match
	-- No per-kill grant. A duel can earn the finish bonus without farming
	-- one target. Team play can reach the contribution cap without a kill.
	local common = math.min(4,r.assists)*m.assist
		+ math.min(4,math.floor(r.damage/m.damageStep))*m.damagePoints
	local role = if arena then math.min(6,r.distinct)*m.opponent
		else math.min(3,r.objectives)*m.objective + math.min(4,r.defense)*m.defense
	g.eligible = true
	g.contribution = math.clamp(common+role,0,m.contributionCap)
	g.accountXP = m.base + (if r.won then m.win else 0) + g.contribution
	g.coins = m.coins
	p.xp += g.accountXP
	local before = p.mastery[r.hero] or 0
	local after = math.min(Config.Mastery[30], before + m.masteryBase + math.floor(g.contribution/2))
	g.heroXP = after-before
	p.mastery[r.hero] = after
	for _,level in Config.Milestones do
		local threshold = Config.Mastery[level]
		if before < threshold and after >= threshold then table.insert(g.milestones,level) end
	end
	daily(p,r,g)
	advance(Config.Achievements,p.achievements,{
		games=(p.achievements.games or 0)+1, variety=length(p.mastery),
		victory=if arena and r.won then 1 else 0, opponents=if arena then r.distinct else 0,
		support=if arena then 0 else r.assists,
		sentinel=if arena then 0 else math.min(r.objectives,1)+math.min(r.defense,1),
	},g)
	p.coins += g.coins
	return g
end

local function levelInfo(curve:{[number]:number}, total:number, base:number)
	local level=base
	while curve[level+1] and total>=curve[level+1] do level+=1 end
	local need = (curve[level+1] or curve[level])-curve[level]
	return level, if need==0 then 0 else total-curve[level], need
end

local function rankAt(level:number):number
	local rank=1
	while Config.Ranks[rank+1] and level>=Config.Ranks[rank+1].level do rank+=1 end
	return rank
end

-- Lightweight projection for settlement events. Do not build the roster,
-- cosmetics, daily UI and strings inside an UpdateAsync callback.
function Progress.totals(p:State, hero:string)
	local level=levelInfo(Config.Account,p.xp,1)
	local mastery=levelInfo(Config.Mastery,p.mastery[hero] or 0,0)
	return {xp=p.xp,coins=p.coins,level=level,rank=rankAt(level),mastery=mastery}
end

function Progress.rewards(grant:Grant):(number,number)
	local daily=0
	for _,task in Config.Daily do
		if table.find(grant.unlocks,task.id) then daily+=1 end
	end
	return daily,#grant.unlocks-daily
end

local function taskView(tasks:{Task}, values:Counts)
	local rows = {}
	for _,t in tasks do
		local value = values[t.id] or 0
		table.insert(rows,{id=t.id,title=t.title,value=value,target=t.target,coins=t.coins,done=value>=t.target})
	end
	return rows
end

function Progress.result(g:Grant, roundId:number)
	local result:any = table.clone(g)
	result.roundId=roundId
	result.completion=if g.eligible then Config.Match.base else 0
	result.victory=if g.eligible and g.won then Config.Match.win else 0
	result.unlocks={}
	for _,list in {Config.Daily,Config.Achievements} do
		for _,t in list do
			if table.find(g.unlocks,t.id) then table.insert(result.unlocks,t.title) end
		end
	end
	return result
end

function Progress.snapshot(p:State, now:number)
	local level,xp,need = levelInfo(Config.Account,p.xp,1)
	local rank = rankAt(level)
	local following = Config.Ranks[rank+1]
	local roster = {}
	for _,id in heroIds do
		local total = p.mastery[id] or 0
		local tier,earned,cost = levelInfo(Config.Mastery,total,0)
		local nextReward:number? = nil
		for _,n in Config.Milestones do
			if n>tier then nextReward=n; break end
		end
		table.insert(roster,{hero=id,level=tier,xp=earned,need=cost,nextReward=nextReward,
			toReward=if nextReward then Config.Mastery[nextReward]-total else 0})
	end
	local collection = {}
	for _,s in seals do
		table.insert(collection,{id=s.id,hero=s.hero,level=s.level,price=s.price,tier=s.tier,owned=owns(p,s)})
	end
	local date = math.floor(now/daySeconds)
	local day = p.days[tostring(date)]
	return {
		level=level,xp=xp,need=need,rank=Config.Ranks[rank].title,
		nextRank=if following then following.title else nil,
		toRank=if following then Config.Account[following.level]-p.xp else 0,
		coins=p.coins,equipped=p.equipped,heroes=roster,seals=collection,
		achievements=taskView(Config.Achievements,p.achievements),
		daily=taskView(Config.Daily,if day then day.values else {}),
		resetAt=(date+1)*daySeconds,
	}
end

return table.freeze(Progress)
