--!strict
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Sasuke=require("../src/shared/Abilities/SasukeRules")
local Obito=require("../src/shared/Abilities/ObitoDefinitions")
local Kakashi=require("../src/shared/Abilities/KakashiDefinitions")
local count=0
local function plan(hero:string,id:string,rank:number,mode:number,key:string,cd:number)
 local open=assert(Kit.eyeActivation(hero,id,rank,false),id)
 assert(open.mode==mode and open.key==key and open.mana==20 and open.cd==cd,id)
 assert(not Kit.eyeActivation(hero,id,rank,true),"double charge: "..id)
 assert(not Kit.eyeActivation(hero,id,0,false),"unlearned eye: "..id)
 count+=1
 return open
end
local function unchanged(hero:string,ids:{string})
 for _,id in ids do
  assert(not Kit.eyeActivation(hero,id,5,false),hero.." / "..id)
  count+=1
 end
end
plan("Sasuke","SasukeGenjutsu",2,1,"Sharingan",.5)
for _,id in {"SasukeGenjutsu","Amaterasu","Extinguish","Enton","SusanooRibs","Susanoo","CompleteSusanoo","EntonMagatama"} do
 local open=plan("Sasuke",id,4,2,"Sharingan",.5)
 local reason=Sasuke.reason(id,{rank=4,mode=open.mode,held=false,readyAt=0,now=1,form=0,kirinAt=0,kirinUntil=0,spheres=0,beasts=0})
 assert((reason~=nil)==(id=="EntonMagatama"),id)
end
assert(not Kit.eyeActivation("Sasuke","Amaterasu",2,false))
assert(not Learning.unlocked("Sasuke","Susanoo",17) and Learning.unlocked("Sasuke","Susanoo",18))
unchanged("Sasuke",{"Sharingan","SasukeModeOff","SusanooEnd","Chidori","SasukeFireball","Kirin","Aoda","Mangekyo","Amenotejikara"})
plan("Kakashi","KakashiGenjutsu",2,1,"KakashiSharingan",.5)
for _,id in {"KakashiGenjutsu","KakashiKamui","KakashiRescue","KakashiShelter"} do
 local open=plan("Kakashi",id,4,2,"KakashiMangekyo",.5)
 assert(not Kakashi.gate(id,true,open.mode==2,false,false))
 assert(Kakashi.gate(id,true,open.mode==2,false,true))
end
assert(Kakashi.gate("KakashiKamui",true,true,false,false,true))
assert(not Kit.eyeActivation("Kakashi","KakashiKamui",2,false))
unchanged("Kakashi",{"KakashiSharingan","KakashiMangekyo","KakashiRaikiri","KakashiWolf","KakashiNinken"})
plan("Obito","ObitoIllusion",2,1,"ObitoEye",.5)
for _,id in {"ObitoVortex","ObitoPhase","ObitoDimension","ObitoIllusion","ObitoShuriken","ObitoChains","ReceiverStance","RinneStatue"} do
 local open=plan("Obito",id,5,2,"ObitoEye",1)
 assert(not Obito.gate(id,true,false,false,open.mode==2))
end
assert(not Kit.eyeActivation("Obito","ObitoPhase",2,false))
assert(Obito.gate("ObitoPhase",true,false,true,true,true))
unchanged("Obito",{"ObitoEye","ObitoMangekyo","ObitoTravel","ObitoWood","ObitoFire","ObitoBarrier"})
plan("Madara","MadaraSusanoo",4,1,"MadaraEye",.5)
plan("Madara","RinneStatue",5,1,"MadaraEye",.5)
unchanged("Madara",{"MadaraEye","KyuinCancel","WoodClones","GunbaiGuard"})
unchanged("Nagato",{"RinneStatue","ReceiverStance","KyuinShield"})
unchanged("Neji",{"Neji64","NejiEye","NejiPalm"})
print("PASS automatic eye activation:",count,"cases")

