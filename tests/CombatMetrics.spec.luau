--!strict
local M = require("../src/server/Services/CombatMetrics")
local Abilities = require("../src/shared/Config/AbilityConfig").Abilities
local Heroes = require("../src/shared/Config/HeroConfig").Heroes
local Items = require("../src/shared/Config/ItemConfig")
local Loot = require("../src/shared/Game/ArenaLoot")
M.configure(Abilities, Items)

type Event = {user: number, name: string, value: number, detail: string?}
local events: {Event} = {}
local function emit(user: number, name: string, value: number, detail: string?)
	table.insert(events, {user=user, name=name, value=value, detail=detail})
end
local function sum(user: number, name: string, detail: string?): (number, number)
	local total, count = 0, 0
	for _, e in events do
		if e.user == user and e.name == name and (not detail or e.detail == detail) then
			total += e.value
			count += 1
		end
	end
	return total, count
end
local function check(user: number, name: string, total: number, count: number, detail: string?)
	local seen, n = sum(user, name, detail)
	assert(seen == total and n == count, string.format("%s %s: wanted %g x%d, got %g x%d",name,detail or "",total,count,seen,n))
end

-- Every command enabled by the ten server hero catalogs is an allowed detail.
local heroes, commands = 0, 0
for _, hero in Heroes do
	heroes += 1
	for _, key in hero.Abilities do
		assert(M.valid("Casts",key) and M.valid("CastFailed",key), key)
		commands += 1
	end
end
assert(heroes == 10 and commands > 150)
local names = 0
for _ in M.names do names += 1 end
assert(names <= 45 and not M.valid("Other",nil))
assert(not M.valid("FirstDeath","Player1") and not M.valid("Casts","Unknown"))
assert(not M.valid("Loot","PersonalName") and not M.valid("CastRejected","1234567"))

-- Successful actions are counted from the battle clock and only once per seat.
M.begin(20,"Arena",100,emit)
M.cast(1,19,101,"Rasengan",true,"Cast")
M.cast(1,20,101,"Unknown",true,"Cast")
M.cast(1,20,101,"Rasengan",false,"Replay")
M.cast(1,20,101,"Rasengan",true,"Cancelled")
M.cast(1,20,102,"Rasengan",false,"Cooldown")
M.cast(1,20,103,"Rasengan",false,"never emit this string")
M.cast(2,20,103,"Neji64",false,"Недостаточно чакры")
assert(#events == 0)
M.attack(1,104)
M.begin(20,"Arena",100,emit)
for _=1,10000 do
	M.attack(1,106)
	M.received(1,10,3)
	M.summon(1,true,7)
	M.summon(1,false,8)
	M.heal(1,2)
end
assert(#events == 2)
M.cast(1,20,105,"Rasengan",true,"Cast")
M.cast(1,20,106,"Rasengan",true,"Cast")
M.form(1,20,"KcmActive",true)
M.form(1,20,"KcmActive",false)
M.form(1,20,"KcmActive",true)
M.form(1,19,"KuramaActive",true)
M.form(1,20,"SagePhase","Casting")
M.flush()
local sent = #events
M.flush()
assert(#events == sent)
M.cast(1,20,200,"Rasengan",true,"Cast")
M.takedown(1,2,201,false,false)
M.takedown(1,2,250,true,false)
M.takedown(1,3,360,true,false)
M.takedown(1,2,655,true,true)
M.death(1,600,false)
M.death(1,670,true)
assert(M.died(1) and not M.died(2))
M.zone(1,12,false)
M.zone(1,3,true)
for i=1,6 do M.scroll(1,i) end
local item, nextItem = Loot.Pools[1][1], Loot.Pools[5][1]
M.pickup(1,item,1,false)
M.tierDamage(1,220)
M.release(1,item,10,true)
M.pickup(1,nextItem,5,true)
M.release(1,nextItem,7,false)
M.gold(1,500)
M.finish(19,1)
assert(M.died(1))
M.finish(20,1)
assert(not M.died(1))
sent = #events
M.finish(20,1)
assert(#events == sent)
check(1,"FirstAction",4,1)
check(1,"FirstAttack",4,1)
check(1,"FirstCast",5,1)
check(1,"FirstDeath",500,1)
check(1,"FirstTakedown",101,1)
check(1,"Casts",3,2,"Rasengan")
check(1,"CastFailed",2,1,"Rasengan")
check(1,"CastRejected",1,1,"Cooldown")
check(1,"CastRejected",1,1,"Other")
check(2,"CastRejected",1,1,"Mana")
check(1,"Transform",1,1,"KcmActive")
check(1,"Transform",1,1)
check(1,"DamageTaken",100000,1)
check(1,"Protected",30000,1)
check(1,"Healing",20000,1)
check(1,"CloneDamage",70000,1)
check(1,"SummonDamage",80000,1)
check(1,"RepeatKills",1,1)
check(1,"FinalKills",1,1)
check(1,"FinalDeaths",1,1)
check(1,"ZoneDamage",15,1)
check(1,"ZoneDeaths",1,1)
check(1,"Scroll",6,6)
check(1,"Loot",2,2)
check(1,"LootSwap",1,1,nextItem)
check(1,"LootDrop",1,1,item)
check(1,"TierSeconds",10,1,"Tier1")
check(1,"TierDamage",220,1,"Tier1")
check(1,"TierSeconds",7,1,"Tier5")
check(1,"TierDamage",0,1,"Tier5")
check(1,"GoldEarned",0,0)

-- Match counters must appear once, even with two participants and overlapping objectives.
table.clear(events)
M.begin(21,"SingleLane",800,emit)
M.cast(1,21,803,"Neji64",true,"Cast")
M.attack(1,805)
M.death(2,807,false)
M.gold(1,300)
M.gold(1,-75)
M.gold(2,10)
M.purchase(1,"IronBlade",815)
M.purchase(1,"IronBlade",835)
M.level(1,11,8,830)
M.lastHit(1,nil)
M.lastHit(1,1)
M.lastHit(1,4)
M.objective(20,"Tower",803)
M.objective(21,"Tower",845)
M.objective(21,"Tower",850)
M.objective(21,"Guard",870)
M.objective(21,"Base",908)
M.recovery("Attempt")
M.recovery("Moved")
M.zone(1,250,true)
M.finish(21,2)
check(1,"FirstAction",3,1)
check(1,"FirstAttack",5,1)
check(1,"GoldEarned",300,1)
check(1,"GoldSpent",75,1)
check(1,"FirstBuy",15,1,"IronBlade")
check(1,"ItemBuy",2,1,"IronBlade")
check(1,"LevelTime",30,1,"L5")
check(1,"LevelTime",30,1,"L10")
check(1,"LastHits",1,1)
check(1,"CampKills",2,1)
check(1,"BossKills",1,1)
check(1,"TowersDown",0,0)
check(2,"TowersDown",2,1)
check(2,"FirstTower",45,1)
check(2,"GuardsDown",1,1)
check(2,"ThroneTime",108,1)
check(2,"LaneRecovery",1,1,"Attempt")
check(2,"LaneRecovery",1,1,"Moved")
check(1,"ZoneDamage",0,0)
for _, e in events do assert(M.valid(e.name,e.detail)) end

-- Paused mode, abrupt reset and failing telemetry cannot count another game.
table.clear(events)
M.begin(22,"Classic",1000,emit)
M.attack(1,1020)
M.finish(22,1)
M.begin(23,"Arena",1100,function() error("mock outage") end)
M.attack(1,1101)
M.received(1,55,8)
M.finish(23,1)
M.begin(24,"Arena",1200,emit)
M.received(1,5,2)
M.clear()
M.finish(24,1)
assert(#events == 0)
print("PASS CombatMetrics",heroes,"heroes",commands,"commands",names,"events, 10k contacts, modes, failure and cleanup")
