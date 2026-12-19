--!strict
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Sasuke=require("../src/shared/Abilities/SasukeRules")
local Config=require("../src/shared/Config/AbilityConfig")
local Quick=require("../src/shared/Abilities/RasenganQuickCast")
local Throw=require("../src/shared/Abilities/RasenshurikenThrowRules")
local checks=0
local function check(ok:boolean,message:string) assert(ok,message);checks+=1 end
for _,hero in {"OrangeNinja","Sasuke"} do
 local slots=Kit.slots(hero)
 check(#slots==5,"exactly five live abilities")
 for i=1,5 do
  check(Kit.index(Kit.Keys[i],false,hero)==nil,"main menus have no letter shortcuts")
  check(Kit.keyLabel(hero,i)==tostring(i),"labels match routing")
  check(Kit.index(Kit.Numbers[i],false,hero)==i,"number routes to same slot")
  check(Kit.index(Kit.Keys[i],true,hero)==nil and Kit.index(Kit.Numbers[i],true,hero)==nil,"modifiers never cast")
  check(Kit.learning(hero,Kit.Numbers[i])==(if hero=="Sasuke" and i==5 then nil else slots[i].line),"learning belongs to visible slot")
  check(Kit.allowed(hero,slots[i].id) and Config.Abilities[slots[i].id]~=nil,"displayed action reaches server")
 end
end
check(Kit.slots("OrangeNinja")[2].id=="ShadowClones" and Config.Abilities.ShadowClones.KeyLabel=="2","direct clone summon on 2")
check(Kit.index("Three",false,"OrangeNinja")==3 and Kit.slots("OrangeNinja")[3].id=="Gamakichi" and Config.Abilities.Gamakichi.KeyLabel=="3","direct toad summon on 3")
for _,key in {"Z","X","T","V","B","G","H","J","K","N","Six","Tab","W","A","S","D"} do
 check(Kit.index(key,false)==nil,"retired binding / locomotion ignored: "..key)
end
for _,id in {"RikudoHY","RikudoHZ","SasukeGenjutsu","MeditationToggle"} do
 check(not Kit.allowed("OrangeNinja",id),"Naruto restricted: "..id)
end
for _,id in {"AmaterasuWall","Mangekyo","ChibakuTensei","Amenotejikara","PerfectSusanoo","OnyxChidori","Rasengan","AodaBind"} do
 check(not Kit.allowed("Sasuke",id),"Sasuke restricted: "..id)
end
for _,sage in {false,true} do
 for slot=1,2 do
  local wanted=Kit.quickWanted(slot,3)
  local plan=Quick.plan("",wanted,sage,false)
  check(plan~=nil,"direct slot has a preparation route")
  for _,id in plan or {} do check(Kit.allowed("OrangeNinja",id),"all automatic preparation stages permitted") end
 end
end
check(Kit.quickWanted(1,1)=="Rasengan" and Kit.quickWanted(1,2)=="Odama","rank upgrades same slot")
local state={rank=4,mode=0,held=false,readyAt=0,now=1,form=0,kirinAt=0,kirinUntil=0,spheres=0,beasts=0}
check(Sasuke.reason("Susanoo",state)~=nil,"Susanoo requires active eyes")
state.rank=3
check(Sasuke.reason("Susanoo",state)~=nil,"Susanoo rank gate retained")
state.rank=2
check(Sasuke.reason("SasukeGenjutsu",state)~=nil,"Genjutsu requires active eyes")
state.rank=1
check(Sasuke.reason("SasukeGenjutsu",state)~=nil,"Genjutsu rank gate retained")
check(Kit.eyeMode(2)==1 and Kit.eyeMode(3)==2 and Kit.eyeMode(5)==2,"eye effects follow learning")
check(Throw.allowed(3,true,"Rasenshuriken","Holding",10,9,20),"ready ranged slot can throw")
check(not Throw.allowed(2,true,"Rasenshuriken","Holding",10,9,20),"throw rank gate")
check(not Throw.allowed(3,true,"Rasengan","Holding",10,9,20),"ordinary charge cannot throw")
check(not Throw.allowed(3,true,"Rasenshuriken","Preparing",10,9,20),"preparation cannot throw")
check(not Throw.allowed(3,true,"Rasenshuriken","Holding",20,9,20),"expired charge cannot throw")
print("PASS SimpleAbilityKit: "..checks.." routing, retired actions, learning, preparation and eye gates")

local Lightning=require("../src/shared/Abilities/SasukeLightningMenu")
check(Lightning.resolve("Q",false)=="Chidori" and Lightning.resolve("T",false)==nil,"uncharged menu")
check(Lightning.resolve("Q",true)=="ChidoriSenbon" and Lightning.resolve("T",true)=="ChidoriEiso","charge replaces Q and reveals T")
for _,held in {false,true} do
 for _,key in Lightning.Keys do
  local id=Lightning.resolve(key,held)
  if id then check(Kit.allowed("Sasuke",id) and not Kit.allowed("OrangeNinja",id),"server permission and hero isolation") end
 end
 check(Lightning.resolve("E",held)=="ChidoriNagashi" and Lightning.resolve("R",held)=="ChidoriKatana","stable E/R")
end
state.rank=4;state.held=false
check(Sasuke.reason("ChidoriSenbon",state)~=nil and Sasuke.reason("ChidoriEiso",state)~=nil,"no continuation without charge")
state.held=true;state.readyAt=2;state.now=1
check(Sasuke.reason("ChidoriSenbon",state)~=nil,"preparation gate retained")
state.now=3
check(Sasuke.reason("ChidoriSenbon",state)==nil and Sasuke.reason("ChidoriEiso",state)==nil,"ready charge continuations")
print("PASS lightning menu and authoritative gates")

local FireMenu=require("../src/shared/Abilities/SasukeFireMenu")
local D=require("../src/shared/Abilities/SasukeDefinitions")
check(FireMenu.resolve("R",0,0,10)=="KirinPrepare","initial preparation")
check(FireMenu.resolve("R",14.5,29.5,14.49)=="KirinPrepare","preparing keeps slot")
check(FireMenu.resolve("R",14.5,29.5,14.5)=="Kirin","ready boundary replaces preparation")
check(FireMenu.resolve("R",14.5,29.5,29.49)=="Kirin","15 second cast window")
check(FireMenu.resolve("R",14.5,29.5,29.5)=="KirinPrepare","expiry restores preparation")
check(FireMenu.resolve("R",14.5,0,16)=="KirinPrepare","consumption restores preparation")
check(FireMenu.resolve("Q",0,0,0)=="SasukeFireball" and FireMenu.resolve("E",0,0,0)=="PhoenixFlowers","two fire variants")
check(FireMenu.resolve("T",0,0,0)==nil,"no hidden fire action")
check(D.cooldownKey("SasukeFireball")==D.cooldownKey("PhoenixFlowers"),"shared fire cooldown")
for _,id in {"SasukeFireball","PhoenixFlowers","KirinPrepare","Kirin"} do
 check(Kit.allowed("Sasuke",id) and not Kit.allowed("OrangeNinja",id),"fire permissions isolated")
end
state.rank=5;state.now=10;state.kirinAt=14.5;state.kirinUntil=29.5
check(Sasuke.reason("Kirin",state)~=nil and Sasuke.reason("KirinPrepare",state)~=nil,"cannot cast early or prepare twice")
state.now=14.5;check(Sasuke.reason("Kirin",state)==nil,"ready storm can cast")
state.now=29.5;check(Sasuke.reason("Kirin",state)~=nil,"expired storm cannot cast")
print("PASS Katon menu, shared cooldown, Kirin preparation/ready/expiry")

local Eyes=require("../src/shared/Abilities/SasukeEyesMenu")
for _,key in Eyes.Keys do
 local id=Eyes.id(key)
 check(id~=nil and id==Eyes.resolve(key,4,3),"touch shows every eye technique independently of rank and form")
end
check(Eyes.id("H")=="SusanooChidori" and not Eyes.resolve("H",2,0),"viewing locked Chidori does not grant it")
for rank=0,4 do
 local count=0
 for _,key in Eyes.Keys do
  local id=Eyes.resolve(key,rank,0)
  if id then
   count+=1
   check(Kit.allowed("Sasuke",id) and not Kit.allowed("OrangeNinja",id),"eyes permission isolation")
   check(D.Spells[id].rank<=rank,"only learned eyes techniques visible")
  end
 end
 check(count==(if rank<2 then 0 elseif rank==2 then 1 elseif rank==3 then 6 else 7),"source spellbook rank progression")
end
check(Eyes.resolve("Q",2,0)=="SasukeGenjutsu" and Eyes.resolve("E",3,0)=="Amaterasu","stable Q/E progression")
check(Eyes.resolve("B",4,0)==nil and Eyes.resolve("B",4,2)=="EntonMagatama","magatama needs Susanoo")
check(Eyes.resolve("H",4,2)==nil and Eyes.resolve("H",4,3)=="SusanooChidori","complete form reveals Chidori")
check(#D.Learning.SasukeEyes.levels==4 and Sasuke.rankReason(30,10,4,"SasukeEyes")=="MaxRank","no fifth rank")
check(Eyes.name(2)=="Шаринган" and Eyes.name(3)=="Мангекё" and Eyes.name(4)=="Вечный Мангекё","automatic form replacement")
state.rank=4;state.mode=0
check(Sasuke.reason("Sharingan",state)==nil and Sasuke.reason("Amaterasu",state)~=nil,"eyes must be activated")
state.mode=2
check(Sasuke.reason("Amaterasu",state)==nil and Sasuke.reason("Susanoo",state)==nil,"active Mangekyo grants learned techniques")
check(Kit.slots("Sasuke")[4].id=="Sharingan" and Kit.learning("Sasuke","Five")==nil,"one upgrade button for shared eye tree")
print("PASS eyes progression, active mode, form actions and Eternal cap")

local complete=Kit.slots("Sasuke",3)
check(complete[1].id=="SusanooChidori" and complete[2].id=="KirinPrepare" and complete[5].id=="SusanooEnd","complete form replaces main command card")
check(complete[3].id=="Enton" and complete[4].id=="EntonMagatama","complete form exposes Mangekyo flame weapons instead of ordinary summon and eyes")
for _,id in {"SusanooChidori","KirinPrepare","Kirin","Enton","EntonMagatama","SusanooEnd"} do
 check(Kit.allowed("Sasuke",id,3),"complete form action permitted")
 check(not Kit.allowed("OrangeNinja",id,3),"form kit remains hero-specific")
end
for _,id in {"Aoda","Sharingan","Chidori","ChidoriNagashi","SasukeFireball","SasukeGenjutsu","Amaterasu","Susanoo","CompleteSusanoo","Amenotejikara","ChibakuTensei","PerfectSusanoo","SusanooTriple","IndraArrow"} do
 check(not Kit.allowed("Sasuke",id,3),"ordinary/retired action blocked in complete form: "..id)
end
for _,key in Kit.Numbers do check(Kit.learning("Sasuke",key,3)==nil,"form buttons cannot spend on hidden ordinary lines") end
check(Kit.slots("Sasuke",0)==Kit.Sasuke and Kit.allowed("Sasuke","Aoda",0) and not Kit.allowed("Sasuke","SusanooEnd",0),"normal command card restored outside form")
check(Kit.slots("Sasuke",2)==Kit.Sasuke,"ordinary Susanoo retains normal menu")
print("PASS complete form command card and authoritative action isolation")
