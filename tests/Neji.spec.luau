--!strict
local D=require("../src/shared/Abilities/NejiDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Heroes=require("../src/shared/Config/HeroConfig")
local Abilities=require("../src/shared/Config/AbilityConfig")
local Stats=require("../src/shared/Config/NejiStatsConfig")
local Items=require("../src/shared/Config/ItemConfig")
local hero=Heroes.Heroes.Neji
assert(hero.Name=="Неджи Хьюга" and hero.HUDName=="NEJI" and hero.Profile=="Neji" and #hero.Abilities==8 and #Kit.slots("Neji")==0)
assert(Stats.Attributes.Strength==15 and Stats.Attributes.Agility==17 and Stats.Attributes.Intelligence==13)
local build=Items.Builds.Neji[1]
assert(#build.Items==Items.Slots and #build.Situational==3)
local learned={}
for level=1,30 do
 Learning.apply(learned,"Neji",level)
 for i,id in D.Ids do
  local spell=D.Spells[id]
  assert(table.find(hero.Abilities,id) and Abilities.Abilities[id])
  if i<=7 then assert(D.Groups[i].ids[1]==id and D.GroupKeys[i]) end
  assert(Kit.allowed("Neji",id) and not Kit.allowed("Guy",id))
  local rank=learned[spell.line]
  local open=Learning.unlocked("Neji",id,level)
  assert(open==(rank>0 and (id~="NejiTwin" or rank==5)))
  if open then assert(D.cost(id,rank,false)>=0 and D.cooldown(id,rank)>0) end
 end
 assert(Learning.unlocked("Neji","Neji128",level)==(level>=19))
 assert(Learning.unlocked("Neji","Neji64",level)==(level>=8))
end
assert(D.key("NejiTwin")==D.key("NejiPalm"))
for _,delta in {0.25,1,3} do
 assert(D.switchSight(delta,false) and not D.switchSight(delta,true))
 assert(D.switchSight(-delta,true) and not D.switchSight(-delta,false))
end
assert(not D.switchSight(0,true) and not D.switchSight(0,false))
assert(D.cost("NejiEye",4,true)==0 and D.cost("NejiSpin",5,true)==0)
assert(D.cost("NejiBurst",3,false)==50 and D.cooldown("NejiSpin",5)==5)
local studs=require("../src/shared/Abilities/WorldUnits").toStuds
assert(D.spinRadius(0)==200 and D.spinRadius(50)==300)
for i=1,10 do assert(math.abs(D.spinRadius(i*.04)-(200+10*i))<1e-6) end
assert(studs(D.Spin.push)/D.Spin.tick==3.125 and D.Spin.drain==.25)
for rank=1,5 do
 assert(math.abs(D.spinDamage(rank,17)*25-(32+10*rank))<1e-6)
end
assert(D.spinTurns(0)==0 and math.abs(D.spinTurns(.46)-D.spinTurns(.16)-1)<1e-6)
assert(D.spinTurns(.159)<D.spinTurns(.16) and D.spinTurns(.16)<D.spinTurns(.161))
for i=1,3 do
 local damage,burn=D.pulse64(i,50,40)
 assert(math.abs(16*damage-192*i)<.001 and 16*burn==80+120*i)
end
print("Neji: 30 levels, ranks, actions, shared cooldown, costs, 64 palms and shop OK")
