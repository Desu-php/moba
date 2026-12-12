--!strict
local D=require("../src/shared/Abilities/GuyDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Heroes=require("../src/shared/Config/HeroConfig")
local Abilities=require("../src/shared/Config/AbilityConfig")
local Stats=require("../src/shared/Config/GuyStatsConfig")
local Poses=require("../src/shared/Combat/HeroPoses")
local Motion=require("../src/client/Controllers/GuyMotion")
local hero=Heroes.Heroes.Guy
assert(hero.Profile=="Guy" and #hero.Abilities==12 and #Kit.slots("Guy")==0)
assert(Stats.Attributes.Strength==17 and Stats.Attributes.StrengthGrowth==1.5)
local seen={}
local learned={}
for level=1,30 do
 Learning.apply(learned,"Guy",level)
 local limit=math.clamp(math.floor((level-1)/3),0,8)
 assert(learned.GuyGate==limit)
 for gate=0,limit do
  for index=1,7 do
   local id=D.action(index,gate)
   if not id or not Learning.unlocked("Guy",id,level) then continue end
   assert(Kit.allowed("Guy",id) and not Kit.allowed("OrangeNinja",id))
   assert(table.find(hero.Abilities,id) and Abilities.Abilities[id] and learned[D.Spells[id].line]>0)
   assert(D.available(id,gate,limit,0)==(id~="GuyGate" or gate<limit))
   seen[id]=true
  end
 end
end
assert(D.range("GuySenpu",1)==400 and D.range("GuySenpu",4)==750)
assert(D.cost("GuyNingame",4)==50 and D.cost("GuyNingame",5)==150 and D.cost("GuyNingame",9)==300)
assert(not D.available("GuySix",0,5,0) and D.available("GuySix",0,6,0) and not D.available("GuySix",1,6,0))
assert(not D.available("GuySekizo",8,8,5))
assert(not D.available("GuyNight",7,8,0) and not D.available("GuyTiger",8,8,0))
assert(not D.available("GuyAsa",7,8,0) and D.available("GuyAsa",6,6,0))
assert(D.damage("GuySenpu",17,1,0)==92)
assert(D.damage("GuyNight",100,8,0)==925)
assert(D.damage("GuySekizo",100,8,5)==531)
local moves={}
for n=1,3 do
 local pose,_,name=Poses.melee("Guy",n,.35,.35)
 assert(pose and name and not moves[name]);moves[name]=true
end
for _,id in hero.Abilities do
 assert(seen[id],id)
 local duration=D.Spells[id].duration
 local attributes={GuyCastAt=10,GuyBusyUntil=10+duration,GuyCast=id}
 local model={GetAttribute=function(_,name) return attributes[name] end}
 for i=0,60 do
  local pose={}
  Motion.pose(model :: any,10+duration*i/60,pose,"Idle")
  assert(next(pose))
  for _,angles in pose do
   for _,angle in angles do assert(math.abs(angle)<10) end
  end
 end
end
Learning.apply(learned,"Guy",1)
assert(learned.GuyGate==0 and learned.GuyTaijutsu==1)
print("PASS Guy: 30 levels, 8 gates, 12 actions, 3 strikes, 732 pose samples")
