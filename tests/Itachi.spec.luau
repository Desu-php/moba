--!strict
local D=require("../src/shared/Abilities/ItachiDefinitions")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Heroes=require("../src/shared/Config/HeroConfig")
local Stats=require("../src/shared/Config/ItachiStatsConfig")
local seen:{[string]:boolean}={}
assert(Stats.Attributes.Strength==13 and Stats.Attributes.Agility==16)
assert(#D.GroupKeys==7 and #D.Groups==7)
assert(Kit.learning("Itachi","One")=="ItachiFire" and Kit.learning("Itachi","Two")=="ItachiGen")
assert(D.Groups[1].ids[1]=="ItachiFire" and Learning.unlocked("Itachi",D.Groups[1].ids[1],1))
assert(D.GenjutsuSlot==2 and D.Groups[2].ids[2]=="ItachiPaper")
for _,id in D.Groups[D.GenjutsuSlot].ids do
 assert(D.Spells[id].line=="ItachiGen" and not Learning.unlocked("Itachi",id,1))
end
for i,g in D.Groups do
 assert(#g.ids<=#D.ActionKeys and Kit.learning("Itachi",D.GroupKeys[i])==D.Spells[g.ids[1]].line)
 for _,id in g.ids do
  assert(not seen[id] and table.find(Heroes.Heroes.Itachi.Abilities,id))
  seen[id]=true
  assert(Kit.allowed("Itachi",id) and not Kit.allowed("Madara",id))
  local lv=assert(Learning.levelFor("Itachi",id))
  local learned:{[string]:number}={}
  Learning.apply(learned,"Itachi",lv)
  assert(Learning.unlocked("Itachi",id,lv) and not Learning.unlocked("Itachi",id,lv-1))
  assert(learned[D.Spells[id].line]>0)
  if D.Spells[id].eye>0 then
   local open=assert(Kit.eyeActivation("Itachi",id,learned.ItachiEye,false))
   assert(open.mana==20 and open.key=="ItachiEye")
   assert(not Kit.eyeActivation("Itachi",id,learned.ItachiEye,true))
  end
 end
end
assert(#D.Ids==21)
assert(D.Spells.ItachiPaper.duration / D.PaperTick == 40)
assert(math.floor(D.Spells.ItachiTsuki.duration / D.TsukiTick) == 14)
assert(D.Spells.ItachiSeal.duration == 12)
assert(D.loopSeconds(0,0)==0 and D.loopSeconds(2,1)==11 and D.loopSeconds(100,4)==50)
assert(D.LoopBreak==700 and D.LoopPenalty==20)
local blinded={GetAttribute=function(_,key) if key=="ItachiBlindUntil" then return 240 end end}
assert(D.gate("ItachiFlame",blinded,239) and not D.gate("ItachiFlame",blinded,240))
assert(not D.gate("ItachiTsuki",blinded,1))

assert(D.key("ItachiJump")==D.key("ItachiPhoenix"))
assert(D.cost("ItachiWater",5,nil)==90)
assert(D.cost("ItachiWater",5,{GetAttribute=function() return true end})==0)
assert(D.block(78,19,2)==.75 and D.block(79,19,2)==.3)
assert(not Kit.eyeActivation("Itachi","ItachiFlame",2,false))
assert(not Kit.eyeActivation("Itachi","ItachiFire",4,false))
print("PASS Itachi: 21 techniques, 7 slots, eye activation, ranks, shared cooldown and guard threshold")

local Units=require("../src/shared/Abilities/WorldUnits")
local wave=D.WaterWave
assert(Units.toStuds(D.Spells.ItachiWater.radius)==18.75)
assert(Units.toStuds(wave.splashRadius)==7.5)
assert(wave.duration==1 and wave.duration/wave.interval==25 and Units.toStuds(wave.step)==1)
local profiles=require("../src/shared/Config/CombatConfig").Profiles
local base,spirit=profiles.Itachi,profiles.ItachiSusanoo
assert(base.MaxTargetDistance==6 and spirit.MaxTargetDistance==13)
assert(spirit.HitboxSize.Z/2-spirit.HitboxOffset.Z==spirit.MaxTargetDistance)
assert(spirit.MaxTargets==1 and spirit.MeleeStyle==base.MeleeStyle)
assert(spirit.Damage==base.Damage and spirit.AttackCooldown==base.AttackCooldown)
print("PASS Itachi: sword reach, chain, water radius, six splash positions and radial travel")
