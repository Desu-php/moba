--!strict
local D=require("../src/shared/Abilities/ZabuzaDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local hero=require("../src/shared/Config/HeroConfig").Heroes.Zabuza
local Abilities=require("../src/shared/Config/AbilityConfig")
local Stats=require("../src/shared/Config/ZabuzaStatsConfig")
local Items=require("../src/shared/Config/ItemConfig")
local build=Items.Builds.Zabuza[1]
assert(#build.Items==Items.Slots and #build.Situational>=3)
assert(#build.Late==3 and build.Late[1]=="AsuraBlade")
assert(#D.Groups==6 and #D.GroupKeys==6 and D.GroupKeys[6]=="Six")
for slot,id in {"ZabuzaClones","ZabuzaPrison","ZabuzaMist","ZabuzaDragon","ZabuzaWave","ZabuzaDemon"} do
 assert(D.action(slot,false)==id)
 assert(D.action(slot,true)==(if slot==3 then "ZabuzaVanish" else id))
end
assert(D.action(7,true)==nil and D.action(3,false)=="ZabuzaMist")
assert(#hero.Abilities==7 and #Kit.slots("Zabuza")==0)
local learned={}
for level=1,30 do
 Learning.apply(learned,"Zabuza",level)
 for i,id in D.Ids do
  assert(Kit.allowed("Zabuza",id) and not Kit.allowed("Neji",id))
  assert(table.find(hero.Abilities,id) and Abilities.Abilities[id])
  local key=if i==4 then 3 elseif i>4 then i-1 else i
  assert(D.action(key,id=="ZabuzaVanish")==id)
  local rank=learned[D.Spells[id].line]
  assert(Learning.unlocked("Zabuza",id,level)==(rank>0 and (id~="ZabuzaWave" or rank>=3)))
 end
 assert(Learning.unlocked("Zabuza","ZabuzaDemon",level)==(level>=25))
 assert(Learning.unlocked("Zabuza","ZabuzaWave",level)==(level>=12))
 assert(learned.ZabuzaSword==math.min(5,math.ceil(level/2)))
end
local combat=require("../src/shared/Config/CombatConfig").Profiles.Zabuza
assert(combat.MaxTargetDistance==170/16 and combat.AttackCooldown==2)
assert(Stats.BaseStats.WalkSpeed==270/16 and Stats.Attributes.Strength==17)
for i=1,5 do
 assert(D.cost("ZabuzaClones",i)==20+30*i)
 assert(D.cost("ZabuzaPrison",i)==20+10*i)
 assert(D.cooldown("ZabuzaMist",i)==30+i*5)
 assert(D.dragon(i,40,true)-D.dragon(i,40,false)==140)
end
assert(D.wave(3,50)==450 and D.wave(5,50)==550)
assert(D.ambush(5,5,40,.2)==330 and D.ambush(5,5,40,.199)==930)
assert(D.Cleave[1]==.55 and D.Cleave[5]==.85 and D.PrisonDps[5]==110)
print("Zabuza U006: progression, stats, HUD, costs, cleave, ambush and Suiton passed")
