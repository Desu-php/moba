--!strict
local Progress = require("../src/shared/Game/AccountProgress")
local Config = require("../src/shared/Config/MasteryConfig")
local Heroes = require("../src/shared/Config/HeroConfig").Heroes
local Rules = require("../src/shared/Game/ProgressionRules")
local Items = require("../src/shared/Config/ItemConfig").Items
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")

local function match():Progress.Match
	return {mode="SingleLane",hero="Neji",eligible=true,won=false,at=1798761599,
		assists=0,damage=0,objectives=0,defense=1,distinct=1}
end
local now = match().at -- One second before 2027-01-01 UTC.
local function snapshot(p:Progress.State)
	return Progress.snapshot(p,now)
end
local function owned(p:Progress.State):number
	local n=0
	for _,s in snapshot(p).seals do if s.owned then n+=1 end end
	return n
end
local function boundaries()
	local p = Progress.new()
	local titles = {"Ученик академии","Генин","Чунин","Джонин","Анбу","Каге","Легендарный шиноби"}
	for level=1,100 do
		local i=if level<6 then 1 elseif level<16 then 2 elseif level<31 then 3 elseif level<51 then 4
			elseif level<76 then 5 elseif level<100 then 6 else 7
		p.xp = Config.Account[level]
		local v = snapshot(p)
		assert(v.level==level and v.rank==titles[i] and v.xp==0)
		if level<100 then
			assert(v.need==100+10*(level-1) and v.toRank==Config.Account[Config.Ranks[i+1].level]-p.xp)
			p.xp+=v.need-1
			assert(snapshot(p).level==level)
		else
			assert(v.need==0 and v.toRank==0 and v.nextRank==nil and p.xp==58410)
		end
	end
	local r=match()
	p.xp,p.mastery.Neji=99,49
	r.assists,r.objectives,r.defense,r.won=6,3,4,true
	local g=Progress.grant(p,r)
	assert(g.accountXP==160 and snapshot(p).level==3 and snapshot(p).xp==49)
	assert(p.mastery.Neji==129 and #g.milestones==1 and g.milestones[1]==1)
	assert(Progress.equip(p,"Neji/1") and not Progress.equip(p,"Neji/5"))
	assert(not Progress.equip(p,"Sasuke/1"))
	print("PASS 100 account thresholds, seven ranks, multi-level account and mastery, hero isolation")
end
local function seals()
	local p=Progress.new()
	local n=0
	local r=match()
	for hero in Heroes do
		n+=1
		r.hero=hero
		for _,level in Config.Milestones do
			local id=hero.."/"..level
			p.mastery[hero]=Config.Mastery[level]-1
			assert(not Progress.equip(p,id))
			local g=Progress.grant(p,r)
			assert(#g.milestones==1 and g.milestones[1]==level)
			local balance=p.coins
			assert(Progress.equip(p,id) and p.equipped==id and p.coins==balance)
			assert(#Progress.grant(p,r).milestones==0)
		end
		assert(Progress.grant(p,r).heroXP==0 and p.mastery[hero]==8025)
	end
	assert(owned(p)==1+n*6 and #snapshot(p).heroes==n)
	p.coins=59
	assert(not Progress.equip(p,"Wind") and not Progress.equip(p,"Unknown") and p.coins==59)
	p.coins=60
	assert(Progress.equip(p,"Wind") and p.coins==0)
	assert(Progress.equip(p,"Plain") and Progress.equip(p,"Wind") and p.coins==0)
	print("PASS "..n.." heroes, "..6*n.." seals, cap, one debit per cosmetic")
end
local function rollover()
	local p=Progress.new()
	local r=match()
	assert(snapshot(p).resetAt==now+1 and #snapshot(p).daily==3)
	local first=Progress.grant(p,r)
	assert(first.accountXP==88 and first.heroXP==54 and first.coins==15)
	assert(snapshot(p).daily[1].done and not snapshot(p).daily[2].done)
	local nextDay=Progress.snapshot(p,now+1)
	assert(not nextDay.daily[1].done and nextDay.daily[2].value==0 and nextDay.resetAt==now+86401)
	assert(nextDay.coins==15 and p.mastery.Neji==54 and nextDay.achievements[1].value==1)
	r.at+=1
	assert(Progress.grant(p,r).coins==15)
	-- Delayed result for the previous day. Only that day's two outstanding tasks can pay out.
	r.at-=1
	r.hero,r.assists,r.won="Sasuke",2,true
	local late=Progress.grant(p,r)
	assert(late.coins==35 and #Progress.result(late,1).unlocks==2)
	assert(Progress.snapshot(p,now+1).daily[2].value==88)
	r.at+=1
	assert(Progress.grant(p,r).coins==35 and Progress.grant(p,r).coins==5)
	assert(p.xp==560 and p.coins==105 and p.mastery.Neji==108)
	r.at+=2*86400
	Progress.grant(p,r)
	assert(next(p.days)==tostring(math.floor(r.at/86400)))
	r.at=now
	assert(Progress.grant(p,r).coins==5)
	print("PASS UTC day/year + seasonal boundary, late retry and bounded days, permanent progress preserved")
end
local function activities()
	local p=Progress.new()
	local r=match()
	r.eligible=false
	assert(not Progress.grant(p,r).eligible)
	r.eligible,r.mode=true,"Classic"
	assert(not Progress.grant(p,r).eligible)
	r.mode,r.hero="Arena","fake"
	assert(not Progress.grant(p,r).eligible and p.coins==0 and p.xp==0 and next(p.mastery)==nil)
	r.hero,r.distinct,r.damage="Guy",1,1600
	local duel=Progress.grant(p,r)
	r.damage=999999
	assert(Progress.grant(p,r).accountXP==duel.accountXP)
	r.distinct,r.won=3,true
	local arena=Progress.grant(p,r)
	assert(arena.contribution>duel.contribution and table.find(arena.unlocks,"opponents") and table.find(arena.unlocks,"victory"))
	assert(Progress.grant(p,r).coins==5)
	r.mode,r.assists,r.damage,r.defense,r.objectives="SingleLane",4,0,3,1
	local support=Progress.grant(p,r)
	assert(support.contribution==60 and table.find(support.unlocks,"support") and table.find(support.unlocks,"sentinel"))
	assert(Progress.grant(p,r).coins==5)
	for _,hero in {"Obito","Itachi","Neji","Sasuke"} do
		r.hero=hero
		Progress.grant(p,r)
	end
	for _,task in snapshot(p).achievements do assert(task.done,task.id) end
	assert(Progress.grant(p,r).coins==5 and #snapshot(p).achievements==6)
	print("PASS eligibility, bounded duel XP, support without kills, all six achievements once")
end

local function parity()
	local configs: {[string]:Rules.Configuration} = {
		OrangeNinja=require("../src/shared/Config/NarutoStatsConfig").Progression,
		Sasuke=require("../src/shared/Config/SasukeStatsConfig").Progression,
		Neji=require("../src/shared/Config/NejiStatsConfig"),
		Nagato=require("../src/shared/Config/NagatoStatsConfig"),
		Kakashi=require("../src/shared/Config/KakashiStatsConfig"),
		Guy=require("../src/shared/Config/GuyStatsConfig"),
		Itachi=require("../src/shared/Config/ItachiStatsConfig"),
		Madara=require("../src/shared/Config/MadaraStatsConfig"),
		Obito=require("../src/shared/Config/ObitoStatsConfig"),
		Zabuza=require("../src/shared/Config/ZabuzaStatsConfig"),
	}
	local fresh, veteran = Progress.new(), Progress.new()
	veteran.xp=Config.Account[100]
	for hero in Heroes do
		veteran.mastery[hero]=Config.Mastery[30]
		assert(Progress.equip(veteran,hero.."/30"))
		local rules = Rules.configure(configs[hero],Items)
		local function spawn(account:Progress.State,level:number)
			local view=snapshot(account)
			local data=rules.new()
			data.Level=level
			Learning.apply(data.Learned,hero,data.Level)
			return view.level,rules.stats(data),data.Learned
		end
		for _,level in {1,30} do
			local a,x,s=spawn(fresh,level)
			local b,y,t=spawn(veteran,level)
			assert(a==1 and b==100)
			for key,value in (x :: any) do assert(value==(y :: any)[key],hero.."/"..key) end
			for key,value in s do assert(value==t[key]) end
			for key,value in t do assert(value==s[key]) end
		end
	end
	print("PASS every hero at Valley/Arena starting levels, equal stats and skills for accounts 1 and 100")
end
boundaries()
seals()
rollover()
activities()
parity()
