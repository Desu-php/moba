--!strict
local D=require("../src/shared/Abilities/ZabuzaDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local hero=require("../src/shared/Config/HeroConfig").Heroes.Zabuza
local Abilities=require("../src/shared/Config/AbilityConfig")
local Stats=require("../src/shared/Config/ZabuzaStatsConfig")
local Items=require("../src/shared/Config/ItemConfig")
assert(#Items.Picks.Zabuza==6 and #Items.Situational.Zabuza==3)
assert(#hero.Abilities==7 and #Kit.slots("Zabuza")==0)
local learned={}
for level=1,30 do
 Learning.apply(learned,"Zabuza",level)
 for i,id in D.Ids do
  assert(Kit.allowed("Zabuza",id) and not Kit.allowed("Neji",id))
  assert(table.find(hero.Abilities,id) and Abilities.Abilities[id] and D.Groups[i].ids[1]==id)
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
