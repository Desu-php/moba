--!strict
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")
local Config = require("../src/shared/Config/ProgressionConfig")
local Rules = require("../src/shared/Game/ProgressionRules").configure(Config,require("../src/shared/Config/ItemConfig").Items)
local count=0
local function check(name: string,value: boolean) assert(value,name); count+=1 end
local madara=require("../src/shared/Abilities/MadaraDefinitions")
local slots:{[string]:boolean}={KyuinCancel=true,ReceiverThrow=true}
for _,group in madara.Groups do
 check("Madara book fits the action bar",#group.ids<=#madara.ActionKeys)
 for _,id in group.ids do
  check("Madara has a unique slot for "..id,not slots[id])
  slots[id]=true
 end
end
for id in madara.Spells do
 check("Madara can access "..id,slots[id] and Learning.unlocked("Madara",id,30))
end
for _,id in {"GreatFireLine","GreatFireFront","AshConceal"} do
 check("Madara fire shares a cooldown",madara.cooldownKey(id)==madara.cooldownKey("DragonFlames"))
end
check("Limbo modes share a cooldown",madara.cooldownKey("LimboPush")==madara.cooldownKey("LimboBind"))
check("direct Susanoo still unlocks at 15",not Learning.unlocked("Madara","MadaraSusanoo",14) and Learning.unlocked("Madara","MadaraSusanoo",15))
check("Susanoo works from base and ribs",madara.gate("MadaraSusanoo",0)==nil and madara.gate("MadaraSusanoo",1)==nil)
check("Susanoo cannot refresh or downgrade a full avatar",madara.gate("MadaraSusanoo",2)~=nil and madara.gate("MadaraSusanoo",3)~=nil)
check("meteor still requires Susanoo",madara.gate("TengaiShinsei",1)~=nil and madara.gate("TengaiShinsei",2)==nil)
check("avatar attacks still need their forms",madara.gate("YasakaVolley",0)~=nil and madara.gate("SwordWaves",1)~=nil and madara.gate("SwordCleave",2)~=nil)
check("direct Susanoo skips the ribs fee",madara.cost("MadaraSusanoo",4,1000,false)==220 and madara.cost("MadaraSusanoo",4,1000,true)==200)
check("five clones pay for only one eye",madara.cost("MadaraSusanoo",5,1000,false,5)==295)
check("activation is included in the budget",not madara.canPay("MadaraSusanoo",219,220,1000) and madara.canPay("MadaraSusanoo",220,220,1000))
check("perfect form keeps its chakra threshold",madara.cost("PerfectSusanoo",5,1000,false)==570 and not madara.canPay("PerfectSusanoo",570,570,1000) and madara.canPay("PerfectSusanoo",571,570,1000))
for _,id in {"MadaraIllusion","SusanooBones","MadaraSusanoo","PerfectSusanoo","LimboPush","LimboBind","RinneStatue","KyuinShield","KyuinDrain","ReceiverStance","ReceiverThrow"} do
 check("auto-open once for "..id,madara.opensEye(id,false) and not madara.opensEye(id,true) and madara.cost(id,5,1000,false)==madara.cost(id,5,1000,true)+20)
end
for _,id in {"KyuinCancel","DragonFlames","GunbaiGuard","WoodClones","CellRecovery","MadaraEye"} do
 check("no auto-open for "..id,not madara.opensEye(id,false))
end
check("manual activation and cancel",madara.cost("MadaraEye",5,1000,false)==20 and madara.cost("KyuinCancel",5,1000,false)==0)
check("Madara can close his eye with zero chakra",madara.cost("MadaraEye",5,1000,true)==0)
local obito=require("../src/shared/Abilities/ObitoDefinitions")
for rank=1,4 do
 check("Mokuton roll matches JASS threshold",obito.woodProc(rank,8+rank-.001) and not obito.woodProc(rank,8+rank))
 check("Mokuton adds strength",obito.woodProcDamage(rank,30)==70+35*rank)
end
check("Kamui has one travel slot and keeps shuriken on C",obito.Groups[4].ids[2]=="ObitoDimension" and obito.Groups[4].ids[4]=="ObitoIllusion" and obito.Groups[4].ids[5]=="ObitoShuriken")
check("Kamui map exit needs no chakra and only works inside",obito.cost("ObitoTravel",1,500)==0 and obito.gate("ObitoTravel",true,false,true,true)==nil and obito.gate("ObitoTravel",true,false,false,true)~=nil)
check("no passive before learning Sashiki",not obito.woodProc(0,1))
check("Mokuton Q/E/R slots",table.concat(obito.Groups[2].ids,",")=="ObitoWood,ObitoWoodSpear,ObitoCapture")
check("wood spikes use a point and capture needs an enemy",obito.Spells.ObitoWood.target=="Point" and obito.Spells.ObitoCapture.target=="Enemy")
check("both wood modes unlock together and share cooldown",Learning.levelFor("Obito","ObitoWoodSpear")==7 and obito.cooldownKey("ObitoWoodSpear")==obito.cooldownKey("ObitoWood"))
check("touch capture unlocks at 15",not Learning.unlocked("Obito","ObitoCapture",14) and Learning.unlocked("Obito","ObitoCapture",15))
for id in obito.Spells do
 check("self-teleported Obito can use every technique except phase: "..id,(obito.gate(id,true,false,true,true,true)==nil)==(id~="ObitoPhase"))
 check("only materialization available during phase: "..id,(obito.gate(id,true,true,false,true)==nil)==(id=="ObitoPhase"))
end
check("Obito toggles his current eye directly on 3",#obito.Groups[3].ids==1 and obito.directAction(3,2)=="ObitoEye" and obito.directAction(3,3)=="ObitoMangekyo" and obito.directAction(3,5)=="ObitoMangekyo")
check("Kamui stays a book with genjutsu on F from level 5",obito.directAction(4,2)==nil and obito.ActionKeys[4]=="F" and obito.Groups[4].ids[4]=="ObitoIllusion" and Learning.unlocked("Obito","ObitoIllusion",5))
check("Obito can open and close Mangekyo directly",obito.gate("ObitoMangekyo",false,false,false,false)==nil and obito.gate("ObitoMangekyo",true,false,false,true)==nil and obito.cooldownKey("ObitoMangekyo")==obito.cooldownKey("ObitoEye"))
check("Obito cannot phase when physically in Kamui, including as a guest",obito.gate("ObitoPhase",true,false,true,true,true)~=nil and obito.gate("ObitoPhase",true,false,false,true,true)~=nil)
check("Obito can still open his exit from inside Kamui",obito.gate("ObitoTravel",true,false,true,true,true)==nil)
check("ordinary Sharingan cannot phase",obito.gate("ObitoPhase",true,false,false,false)~=nil and obito.gate("ObitoPhase",true,false,false,true)==nil)
check("rank-based chakra",obito.cost("ObitoFire",1,1200)==50 and obito.cost("ObitoGuardSelf",5,1200)==130 and obito.cost("ObitoPhase",1,1200)==11)
local a,b=Rules.new(),Rules.new()
local openings:{[string]:string}={Madara="DragonFlames",Obito="ObitoFire",OrangeNinja="ShadowClones", Sasuke="SasukeFireball", Kakashi="KakashiRaikiri", Nagato="ShinraTensei"}
for hero, first in openings do
 check(hero.." starts with a technique",Learning.unlocked(hero,first,1))
 check("no ability before spawn",not Learning.unlocked(hero,first,0))
end
local thresholds:{[string]:{[string]:{number}}}={
 Madara={MadaraFire={1,4,8,13,18},MadaraEye={2,5,9,15,22},MadaraFan={3,7,12,17},MadaraWood={10,12,14,16,20}},
 Obito={ObitoFire={1,4,8,13,18},ObitoEye={2,5,8,15,21},ObitoWood={7,11,16,22},ObitoBarrier={14,17,20,23,27}},
 OrangeNinja={ShadowClones={1,4,9,15},Gamakichi={3,5,7,10,13,20,22,24,27,30},Rasengan={6,8,11},SageMode={13,17,23},KCM={18,22}},
 Sasuke={SasukeFire={1,3,7,10,13},SasukeEyes={2,8,15,21},SasukeLightning={5,9,11,12},SasukeSummon={19,20,21,22,23,24,25,26,28,30}},
 Kakashi={KakashiTechniques={1,9,17,24},KakashiEarthDive={2,6,11,18,26},KakashiPack={5,8,16},KakashiEye={3,10,14,22}},
 Nagato={DevaPath={1,4,7,14,22},NagatoRinnegan={1,8,12,16},HumanPath={6,10,15,19,25},NarakaPath={11,15,19,24,30},PlanetaryDevastation={26}},
}
for hero, lines in thresholds do
 for level=1,30 do
  Learning.apply(a.Learned,hero,level)
  for line,levels in lines do
   local expected=0
   for _,n in levels do if level>=n then expected+=1 end end
   check(hero..line..level,a.Learned[line]==expected)
  end
 end
end
Rules.addXP(a,100000)
Learning.apply(a.Learned,"Sasuke",a.Level)
check("XP jump and hero change",a.Level==30 and a.SkillPoints==0 and a.Learned.SasukeEyes==4 and a.Learned.DevaPath==nil)
Learning.apply(a.Learned,"Sasuke",a.Level)
check("idempotent",a.Learned.SasukeSummon==10 and a.SkillPoints==0)
local unlocks:{[string]:{[string]:number}}={Madara={GunbaiGuard=3,ForestAdvance=10,UchihaReturn=12,PerfectSusanoo=18,WoodDragon=20,LimboBind=22,TengaiShinsei=26},Obito={ObitoPhase=8,ObitoDimension=9,ObitoTravel=9,ObitoChains=23,RinneStatue=26},OrangeNinja={Rasenshuriken=11,RasenshurikenThrow=13,KuramaThreeHead=28},Sasuke={Kirin=13,Enton=16,SusanooRibs=17,Susanoo=18,CompleteSusanoo=26},Kakashi={KakashiDive=6,KakashiPakkun=5,KakashiRescue=22,KakashiShelter=28},Nagato={RinneStatue=8,BanshoTenin=4,RinneRebirth=30}}
for hero,cases in unlocks do
 for id,n in cases do check(id,not Learning.unlocked(hero,id,n-1) and Learning.unlocked(hero,id,n)) end
end
check("private kits",not Learning.unlocked("Sasuke","Rasengan",30))
check("autonomous summons",not Learning.unlocked("OrangeNinja","CloneCommand",30))
local s=Rules.stats(b)
check("source level1 primary attributes",s.Strength==16 and s.Agility==15 and s.Intelligence==14)
check("MOBA HP and existing armor factors",s.MaxHealth==652 and s.Defense==3)
check("MOBA intelligence mana coefficient",s.MaxMana==1468 and math.abs(s.ManaRegen-.71)<1e-9)
Rules.addXP(b,100)
s=Rules.stats(b)
check("raw source growth",math.abs(s.RawStrength-17.4)<1e-9 and math.abs(s.RawAgility-16.1)<1e-9 and s.Intelligence==15)
check("explicit floor adaptation",s.Strength==17 and s.Agility==16 and s.MaxHealth==674)
local buffed=Rules.stats(b,2)
check("current bonus affects derived health/damage",buffed.Strength==19 and buffed.MaxHealth==718 and buffed.AttackDamageMultiplier>s.AttackDamageMultiplier)
check("idempotent current stats",Rules.stats(b,2).MaxHealth==718)
print("PASS SkillLearning: "..count.." assertions")
