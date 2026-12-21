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
 assert(Learning.unlocked("Guy","GuySix",level)==(level>=25))
 assert(D.available("GuySix",0,limit,0)==(level>=25))
 assert(Learning.unlocked("Guy","GuyAsa",level)==(level>=19))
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
assert(not D.available("GuySix",0,7,0) and D.available("GuySix",0,8,0) and not D.available("GuySix",1,8,0))
assert(not D.available("GuySekizo",8,8,5))
assert(not D.available("GuyNight",7,8,0) and not D.available("GuyTiger",8,8,0))
assert(not D.available("GuyAsa",7,8,0) and D.available("GuyAsa",6,6,0))
for rank,expected in {82,132,185,235} do
 local strength=({17,21,26,30})[rank]
 assert(D.damage("GuySenpu",strength,rank,0)==expected)
end
assert(D.Senpu.slowPercent==35 and D.Senpu.slowSeconds==2)
assert(string.find(D.Spells.GuySenpu.hint,"35% на 2 с",1,true))
assert(D.damage("GuyNight",100,8,0)==925)
assert(D.damage("GuySekizo",100,8,5)==343)
local total=0
for i=1,5 do total+=D.damage("GuySekizo",123,8,i) end
assert(math.abs(total-1199.65)<.001)
assert(D.Barrage.hits==14 and D.Barrage.interval==.1)
assert(math.abs(D.damage("GuyAsa",94,6,0)*D.Barrage.hits-315.28)<.001)
assert(D.tigerRadius(0)==400 and D.tigerRadius(2)==800 and D.tigerRadius(6)==1400)
assert(D.Spells.GuyTiger.radius==D.tigerRadius(D.Tiger.seconds))
assert(D.Spells.GuySenpu.radius==230 and D.Spells.GuySekizo.radius==200)
assert(D.turtleArmor(false,false)==15 and D.turtleArmor(true,false)==25 and D.turtleArmor(true,true)==175)
assert(D.Ningame.shellRegen*D.Ningame.shellSeconds==600)
local rolls={Taijutsu=0,Flurry=0}
for i=1,100 do
 local proc=D.passive(i,3,5)
 if proc then rolls[proc]+=1 end
 assert(D.passive(i,3,0)~="Flurry")
end
assert(rolls.Taijutsu==15 and rolls.Flurry==13)
print("PASS Guy: fast gate, Sekizo, barrage, tiger, shell and exclusive procs")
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
  local pose=Poses.sample("Idle",10+duration*i/60,0)
  Motion.pose(model :: any,10+duration*i/60,pose)
  assert(next(pose))
  for _,angles in pose do
   for _,angle in angles do assert(math.abs(angle)<10) end
  end
 end
end
Learning.apply(learned,"Guy",1)
assert(learned.GuyGate==0 and learned.GuyTaijutsu==1)
print("PASS Guy: 30 levels, 8 gates, 12 actions, 3 strikes, 732 pose samples")

-- Contacts use the same clock as GuyAbilityService. Preserve the pause, release and recovery.
local function sample(id:string,t:number,step:number?,state:string?)
 local attributes={GuyCast=id,GuyCastAt=10,GuyBusyUntil=10+D.Spells[id].duration,GuyComboStep=step,CombatState=state}
 local model={GetAttribute=function(_,name) return attributes[name] end}
 local pose={}
 local cast=Motion.pose(model :: any,10+t,pose)
 return pose,cast
end
local kick=sample("GuySenpu",.42)
assert(kick.RightHip[1]>math.rad(100) and math.abs(kick.RightKnee[1])<math.rad(12))
local first=sample("GuySekizo",.22,1)
local second=sample("GuySekizo",.22,2)
local last=sample("GuySekizo",.22,5)
assert(first.RightShoulder[1]>first.LeftShoulder[1] and second.RightShoulder[1]<second.LeftShoulder[1])
assert(last.Root[6]<first.Root[6])
local coil=sample("GuyNight",1.87)
local strike=sample("GuyNight",2.39)
assert(coil.Root[4]<-.9 and strike.Root[4]>.5 and strike.RightKnee[1]>math.rad(-10))
local _,stunned=sample("GuyNight",.6,1,"Stunned")
local _,done=sample("GuyAsa",1.81)
assert(not stunned and not done)
for _,id in {"GuyOmote","GuyUra","GuyAsa"} do
 assert(Motion.arc(id,0)==0 and Motion.arc(id,1)==0 and Motion.arc(id,.5)>3)
end
for i=1,D.Barrage.hits do
 local hit=sample("GuyAsa",i*D.Barrage.interval)
 assert((hit.RightShoulder[1]>hit.LeftShoulder[1])==(i%2==0))
end
print("PASS Guy: airborne arcs, alternating barrage and Sekizo, contact frames, stun and recovery")

local clip=require("../src/client/Controllers/GuyUraClip")
local ura=Motion.ura
local joints=0
for _,keys in clip do
 joints+=1
 assert(#keys==7)
 for _,q in keys do
  local length=0
  for _,x in q do length+=x*x end
  assert(math.abs(length-1)<.0001)
 end
end
assert(joints==15)
local prior=0
local blinks=0
for i=0,2200 do
 local t=i/1000
 local stage,push,gap=ura.stage(t)
 if stage~=prior then
  assert((i==750 or i==1500) and stage==prior+1)
  assert(push==0 and gap>3.8)
  prior=stage
  blinks+=1
 end
 local a,b,mix=ura.keys(t)
 assert(a>=1 and b<=7 and mix>=0 and mix<=1)
 if t<1.7 then assert(a<=2 and b<=2) else assert(a>=3 and b>=3) end
end
assert(blinks==2 and #ura.contacts==15)
assert(ura.height(1.85,true)>ura.height(1.85,false))
assert(ura.height(2.2,true)==0 and ura.height(2.2,false)==0)
print("PASS Ura Renge: 15 joints, 2 reversals, 15 contacts, somersault and separate landings")
