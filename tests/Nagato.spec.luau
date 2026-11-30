--!strict
local D=require("../src/shared/Abilities/NagatoDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/SkillLearning")
local Heroes=require("../src/shared/Config/HeroConfig")
local Config=require("../src/shared/Config/AbilityConfig")
local Combat=require("../src/shared/Config/CombatConfig")
local resources=require("../src/shared/Abilities/NarutoResources").configure(D.Hero,require("../src/shared/Config/NagatoStatsConfig").NativeMana)
assert(resources.values(1,0).maxMana==585 and resources.values(20,0).intelligence==56)
assert(#Kit.slots("Nagato")==0 and #D.Groups==6 and #Heroes.Heroes.Nagato.Abilities>20)
for index,spell in D.Slots do
	assert(Kit.learning("Nagato",Kit.Numbers[index])==spell.line)
	assert(Kit.allowed("Nagato",spell.id) and table.find(Heroes.Heroes.Nagato.Abilities,spell.id))
	assert(not Kit.allowed("Sasuke",spell.id) and not Kit.allowed("OrangeNinja",spell.id))
	assert(Config.Abilities[spell.id].Cooldown==spell.cd)
end
assert(Combat.Profiles[Heroes.Heroes.Nagato.Profile].AttackCooldown==2)
assert(not Kit.allowed("Nagato","Rasengan") and not Kit.allowed("Nagato","Chidori"))
local p:Learning.Profile={Level=1,SkillPoints=1,Learned={}}
assert(Learning.reason(p,"Rasengan","Nagato")=="UnknownAbility")
assert(Learning.learn(p,"DevaPath","Nagato"))
assert(p.SkillPoints==0 and p.Learned.DevaPath==1 and Learning.reason(p,"HumanPath","Nagato")=="NoPoints")
assert(Learning.reason(p,"DevaPath","Nagato")=="Level")
p.Level=19;p.SkillPoints=4
assert(Learning.reason(p,"PlanetaryDevastation","Nagato")=="Level")
p.Level=20
assert(Learning.learn(p,"PlanetaryDevastation","Nagato") and Learning.reason(p,"PlanetaryDevastation","Nagato")=="MaxRank")
assert(D.cost(D.Spells.SoulExtraction,5)==300 and D.cost(D.Spells.KingOfHell,5)==200)
local planet=D.Spells.NagatoChibaku
assert(planet.target=="Point" and planet.range==1000 and planet.radius==700 and planet.duration==9)
assert(planet.mana==500 and planet.cd==220 and D.Levels.PlanetaryDevastation[1]==20)
local maxReach=require("../src/shared/Abilities/WorldUnits").toStuds(D.Spells.GreatShinra.radius)
assert(maxReach==4950/16 and math.abs(D.greatShinraReach(maxReach,0)-1350/16)<.0001 and D.greatShinraReach(maxReach,1)==maxReach)
assert(D.greatShinraReach(maxReach,.5)<maxReach and D.greatShinraReach(maxReach,1.1)==maxReach)
assert(D.ChibakuHeight==30 and D.SummonContact<D.SummonRecovery)
assert(D.Spells.BanshoTenin.minRank==2 and D.Spells.RinneRebirth.cd==297.33)
assert(D.Groups[1].ids[table.find(D.ActionKeys,"Q") :: number]=="BanshoTenin")
assert(D.Groups[1].ids[table.find(D.ActionKeys,"E") :: number]=="ShinraTensei")
assert(D.Groups[1].ids[5]=="NagatoChibaku" and D.Groups[4].ids[2]=="RinneHound")
local seen:{[string]:boolean}={}
for index,page in D.Groups do
 assert(D.GroupKeys[index] and #page.ids<=#D.ActionKeys)
 assert(Kit.index(D.GroupKeys[index],false,"Nagato")==nil)
 for _,id in page.ids do
  assert(D.isCreatureSummon(id)==(index>=4))
  assert(not seen[id] and D.Spells[id] and Kit.allowed("Nagato",id) and table.find(Heroes.Heroes.Nagato.Abilities,id))
  seen[id]=true
  assert(Config.Abilities[id].Cooldown==D.Spells[id].cd and not Kit.allowed("Sasuke",id))
 end
end
for id in D.Spells do assert(seen[id],"Unbound Nagato technique: "..id) end
for _,key in D.ActionKeys do
 assert(Kit.index(key,false,"Nagato")==nil and Kit.index(key,true,"Nagato")==nil)
 assert(Kit.index(key,false,"Sasuke")==nil and Kit.index(key,false,"OrangeNinja")==nil)
end
for _,id in {"BirdBombs","HoundSplit","ChameleonHide","ChameleonShelter","ChameleonAlly","ChameleonRelease","ChameleonTongue","PhantomDragon"} do
 assert(not seen[id] and not D.Spells[id] and not Kit.allowed("Nagato",id))
end
for _,id in {"RinneRhino","RinneOx","RinnePanda","RinneCrab","RinneCentipede"} do
	assert(table.find(D.Groups[6].ids,id) and D.Spells[id].minRank==2)
	assert(D.cooldownKey(id)=="RinneRhino" and D.Spells[id].cd==65)
end
assert(D.cooldownKey("RinneHound")=="RinneHound")
assert(D.cooldownKey("KyuinDrain")=="KyuinShield")
p.Level=7;p.SkillPoints=8
assert(Learning.reason(p,"NagatoRinnegan","Nagato")=="Level")
for i,level in {8,12,16,20} do p.Level=level;assert(Learning.learn(p,"NagatoRinnegan","Nagato") and p.Learned.NagatoRinnegan==i) end
print("PASS Nagato roster, stats, spell slots, hero isolation, costs and learning")
