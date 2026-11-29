--!strict
local D=require("../src/shared/Abilities/SasukeDefinitions")
local R=require("../src/shared/Abilities/SasukeRules")
local F=require("../src/shared/Abilities/SasukeFamilies")
local L=require("../src/shared/Abilities/SkillLearning")
local H=require("../src/shared/Config/HeroConfig")
local p={Level=30,SkillPoints=30,Learned={} :: {[string]:number}}
assert(not L.learn(p,"Rasengan","Sasuke"));assert(not L.learn(p,"SasukeLightning","OrangeNinja"))
for _,id in L.order("Sasuke") do while L.reason(p,id,"Sasuke")==nil do assert(L.learn(p,id,"Sasuke")) end end
assert(p.Learned.SasukeLightning==4 and p.Learned.SasukeEyes==4 and p.Learned.SasukeSummon==10 and p.SkillPoints==7)
local s:R.State={rank=5,mode=3,held=false,readyAt=1,now=2,form=0,kirinAt=0,kirinUntil=0,spheres=0,beasts=0}
assert(R.reason("ChidoriSenbon",s)~=nil);s.held=true;s.now=0;assert(R.reason("ChidoriSenbon",s)~=nil)
s.now=2;assert(R.reason("ChidoriSenbon",s)==nil)
assert(R.reason("Chidori",s)~=nil);assert(R.reason("Kirin",s)~=nil)
s.kirinAt=3;s.kirinUntil=18;assert(R.reason("KirinBoost",s)==nil);assert(R.reason("Kirin",s)~=nil)
s.now=4;assert(R.reason("Kirin",s)==nil);assert(R.reason("KirinBoost",s)~=nil)
s.now=19;assert(R.reason("Kirin",s)~=nil)
assert(R.reason("PerfectSusanoo",s)~=nil);s.form=3;s.beasts=1;assert(R.reason("PerfectSusanoo",s)==nil)
assert(D.Spells.Garuda==nil and R.reason("Garuda",s)=="UnknownAbility")
assert(F.resolve("R","Z")~="Action","removed summon has no hotkey")
s.mode=1;assert(R.reason("Amaterasu",s)~=nil);assert(R.reason("SasukeGenjutsu",s)==nil)
assert(D.chidoriDamage(30,56,"Chidori")==476);assert(D.chidoriDamage(30,56,"OnyxChidori")==532)
assert(D.Spells.ChidoriSenbon.cd==40 and D.Spells.SusanooChidori.cd==100)
assert(D.cooldown("Aoda",5)==60 and D.cooldown("Aoda",6)==150)
assert(D.cost("Aoda",4)==50 and D.cost("Aoda",5)==150 and D.cost("Aoda",9)==300)
assert(D.cooldownKey("PhoenixFlowers")=="SasukeFireball")
for key,family in F.Definitions do
 local keys={};for _,e in family.entries do
  assert(not keys[e.key],"duplicate family binding");keys[e.key]=true
  local kind,entry=F.resolve(key,e.key);assert(kind=="Action" and entry.id==e.id)
  assert(D.Spells[e.id] and table.find(H.Heroes.Sasuke.Abilities,e.id));assert(not table.find(H.Heroes.OrangeNinja.Abilities,e.id))
 end
end
local Poses=require("../src/shared/Combat/SasukeAttackPoses")
local Combat=require("../src/shared/Config/CombatConfig")
local Visual=require("../src/shared/Abilities/SasukePresentation")
local CastPoses=require("../src/shared/Combat/SasukeCastPoses")
assert(Visual.radius("SasukeFireball",D.Spells.SasukeFireball.radius)==500,"preview must use maximum fire front radius")
assert(Visual.radius("Kirin",D.Spells.Kirin.radius)==550 and Visual.Casts.Kirin==2.5)
assert(D.Spells.Kirin.target=="Point" and D.Spells.ChidoriSenbon.radius==0)
assert(Visual.susanooSwing(.6/1.1,.6/1.1)==1,"Susanoo arm peaks at authoritative hit phase")
assert(Visual.susanooSwing(1,.6/1.1)==0,"arm returns after recovery")
for i=1,32 do assert(Visual.flameRadius(12.5,i,32)+.7<=12.5,"flame cores stay inside damage boundary") end
for id in Visual.Casts do for phase=0,20 do
 for _,v in CastPoses.sample(id,phase/20,{}) do for _,angle in v do assert(angle==angle and math.abs(angle)<math.pi) end end
end end
local contact=Combat.Profiles.Sasuke.HitDelay/Combat.Profiles.Sasuke.AttackDuration
local thrust=Poses.sample("Chidori",contact,1,contact)
local impact=Poses.sample("Impact",0,1,contact)
assert(thrust.LeftShoulder[1]>1.5 and thrust.LeftElbow[1]<.1)
assert(impact.LeftShoulder[1]==thrust.LeftShoulder[1],"contact must not snap back to ordinary M1")
assert(Poses.sample("Impact",1,1,contact).LeftShoulder[1]<.5,"recover to guard")
assert(Poses.sample("Attack",contact,1,contact).RightWrist[1]<-1,"blade points through contact, not at the sky")
assert(Poses.sample("Attack",contact,1,contact).Waist[2]>0 and Poses.sample("Attack",contact,2,contact).Waist[2]<0,"alternate sword cuts")
for _,kind in {"Attack","Chidori","Impact"} do for step=1,3 do for frame=0,100 do
 local pose=Poses.sample(kind,frame/100,step,contact)
 for _,v in pose do for _,angle in v do assert(angle==angle and math.abs(angle)<math.pi,"finite anatomical joint angles") end end
 assert(math.abs(pose.LeftHip[1])<.3 and math.abs(pose.RightHip[1])<.3,"feet stay planted during attacks")
end end end
print("PASS Sasuke hero isolation, rank spending, charge/mode gates, cooldowns, families and R15 attack contact/recovery")

local Fire=require("../src/shared/Abilities/SasukeFireRules")
assert(Fire.radius(0)==300 and Fire.radius(.25)==400 and Fire.radius(.5)==500 and Fire.radius(3)==500)
assert(Fire.phoenixDue(.19)==0 and Fire.phoenixDue(.2)==1 and Fire.phoenixDue(2)==10 and Fire.phoenixDue(4)==20)
assert(Fire.phoenixDue(10)==20 and Fire.phoenixDue(-1)==0)
assert(math.abs(Fire.phoenixDamage(5,50,299)-36)<1e-6 and Fire.phoenixDamage(5,50,300)==90)
assert(Fire.inBreath(100,99) and Fire.inBreath(675,450) and not Fire.inBreath(675,451))
assert(not Fire.inBreath(-1,0) and not Fire.inBreath(1126,0))
assert(Fire.ManaPerSecond*(Fire.Duration-Fire.Warmup)==75)
assert(D.cooldownKey("EntonMagatama")=="Enton")
s.form=0;s.mode=3;assert(R.reason("EntonMagatama",s)~=nil);s.form=2;assert(R.reason("EntonMagatama",s)==nil)
print("PASS fire expansion, breath boundary, 20-shot cadence, close-range damage, channel cost and magatama gates")

local Susanoo=require("../src/shared/Combat/SusanooPoses")
local c=.6/1.1
local idle=Susanoo.idle(0,0,0,false)
for serial=1,2 do
 local contactPose=Susanoo.attack(c,c,serial)
 local wind=Susanoo.attack(c*.55,c,serial)
 assert(wind.RightElbow[1]>.8 and contactPose.RightElbow[1]<.1,"elbow extends at server contact")
 assert(math.abs(contactPose.Waist[2])>.2,"whole torso participates in cut")
 for frame=0,300 do
  local pose=Susanoo.attack(frame/300,c,serial)
  for _,angles in pose do for _,a in angles do assert(a==a and math.abs(a)<math.pi,"finite joint pose") end end
 end
 local reset=Susanoo.attack(1,c,serial)
 assert(reset.RightElbow[1]==idle.RightElbow[1],"attack recovers to guard")
 -- The same contact pose at any attack-speed-scaled hit phase.
 for _,fraction in {.2,.4,.75} do
  local hit=Susanoo.attack(fraction,fraction,serial)
  assert(math.abs(hit.RightShoulder[1]-contactPose.RightShoulder[1])<1e-6)
 end
end
assert(Susanoo.attack(c,c,1).Waist[2]*Susanoo.attack(c,c,2).Waist[2]<0,"alternating cuts")
local walk=Susanoo.idle(0,math.pi/2,1,false)
assert(walk.LeftHip[1]*walk.RightHip[1]<0 and walk.LeftKnee[1]<0,"opposed stride and knee flexion")
assert(Susanoo.cast("Thrust",1).LeftElbow[1]<Susanoo.cast("Chidori",1).LeftElbow[1],"lightning thrust extends charged arm")
assert(Susanoo.cast("Bow",1).RightElbow[1]>1.4,"bow draw bends pulling elbow")
assert(Susanoo.idle(0,0,0,true).RightKnee[1]<-.4,"airborne legs tuck")
print("PASS articulated Susanoo gait, alternating cuts, scaled contact, charge, bow and recovery")
