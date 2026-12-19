--!strict
local M=require("../src/shared/Abilities/NarutoMenu")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learning=require("../src/shared/Abilities/SkillLearning")
local Config=require("../src/shared/Config/AbilityConfig")
local Quick=require("../src/shared/Abilities/RasenganQuickCast")
local checks=0
local function check(ok:boolean,name:string) assert(ok,name);checks+=1 end
local c:M.Context={rasengan=3,clones=4,sageRank=3,kcmRank=2,level=30,sage=false,kcm=false,kurama=false,held=false,variant="",meditation=0,phase="Holding",enlarged=false,cloakCount=0,threeHead=false}
local function id(group:number,key:string):string? local e=M.resolve(group,key,c);return if e then e.id else nil end
check(id(1,"Q")=="Rasengan" and id(1,"E")=="Odama" and id(1,"R")=="Rasenshuriken","ordinary three choices")
check(id(1,"F")==nil and id(1,"Z")==nil,"no form-only entries in ordinary mode")
local early=table.clone(c)
early.level=6;early.rasengan=1
local basic=M.entries(1,early,true)
check(#basic==3 and basic[1].id=="Rasengan" and basic[2].id=="Odama" and basic[3].id=="Rasenshuriken","touch keeps locked ranks in order")
check(#M.entries(1,early)==1 and not M.resolve(1,"E",early),"preview does not unlock the desktop shortcut")
early.level=13;early.rasengan=3;early.sage=true
check(M.entries(1,early,true)[5].id=="ChoOdama" and not M.resolve(1,"T",early),"sage branch shows future level")
check(M.entries(4,early,true)[3].id=="MeditationRecall" and not M.resolve(4,"R",early),"recall visible without existing clone")
early.level=18;early.kcmRank=1;early.sage=false
local fox=M.entries(5,early,true)
check(#fox==6 and fox[1].id=="KCM" and fox[2].id=="KcmDash" and fox[3].id=="KuramaForm" and fox[6].id=="KuramaHead","KCM book shows locked dash, form and higher rank")
check(not M.resolve(5,"E",early) and not M.resolve(5,"H",early),"preview leaves KCM permissions unchanged")
early.kcm=true
check(M.entries(5,early,true)[1].id=="KcmCancel","touch follows active KCM replacement")
early.kcm=false;early.kurama=true
check(M.entries(1,early,true)[1].id=="KuramaCloneCombo" and #M.entries(1,early,true)==1,"full form replaces the branch")
check(M.entries(5,early,true)[4].id=="KuramaThreeHead" and not M.resolve(5,"E",early),"three heads visible before requirement")
check(M.Groups[2]==nil and #M.entries(2,c)==0 and M.allowed("ShadowClones"),"clone summon has no submenu")
check(M.Groups[3]==nil and M.Names[3]==nil and #M.entries(3,c)==0 and M.allowed("Gamakichi"),"direct toad summon has no submenu")
check(id(4,"Q")=="SageMode" and id(5,"Q")=="KCM","other books keep their original keys")
local follow=M.resolve(2,"R",c);local hold=M.resolve(2,"F",c)
check(follow==nil and hold==nil and id(2,"E")==nil,"summons choose their own targets")
check(not M.allowed("ShadowSleep") and id(2,"T")==nil,"no clone sleep")
c.kcm=true
check(id(1,"T")=="MiniRasenshuriken" and id(1,"F")=="PlanetaryRasengan" and id(1,"Z")=="RasenKyugan","KCM choices visible before preparing Q")
c.kcm=false
c.sage=true
local function quick(key:string):string?
 local entry=M.resolve(1,key,c)
 return if entry then entry.quick else nil
end
check(quick("F")=="SageRasenganStrike" and quick("T")=="ChoOdama","empty hand offers direct sage finishes")
c.level=15;check(not id(1,"T"),"empty hand respects Cho level");c.level=30
c.held=true;c.variant="Rasengan"
check(quick("T")=="ChoOdama","one press can still upgrade an existing charge")
check(id(1,"F")=="SageRasenganStrike" and id(1,"G")=="RasenRenShuriken","sage continuations")
c.variant="Odama";check(id(1,"T")=="ChoOdama" and id(1,"F")==nil,"Odama continuation replaces ordinary strike")
c.level=15;check(id(1,"T")==nil,"Cho source level boundary");c.level=30
c.variant="Rasenshuriken";check(id(1,"F")=="RasenshurikenEnlarge" and id(1,"G")=="CloneShuriken" and id(2,"G")==nil,"shuriken helper stays with Rasengans")
c.sage=false;check(id(1,"Q")=="Rasengan" and id(1,"R")=="Rasenshuriken","held shuriken preserves basic buttons")
c.kcm=true;c.variant="Rasengan"
check(id(1,"F")=="PlanetaryRasengan" and id(1,"G")=="RasenRangan" and id(1,"Z")=="RasenKyugan" and id(1,"X")=="RasenRampage","KCM charge exposes four working branches")
check(id(5,"Q")=="KcmCancel" and id(5,"E")=="KcmDash","KCM entry replaced by exit")
check(#M.entries(1,c)==8 and id(1,"H")==nil and id(1,"J")==nil and id(1,"Y")==nil and id(1,"U")==nil,"two rows near WASD")
c.sage=true;check(id(1,"C")=="RasenRenShuriken" and id(1,"G")=="RasenRangan","combined Sage/KCM keeps paired attack")
c.sage=false;c.variant="KcmRasenganBook";check(id(1,"F")=="PlanetaryRasengan" and not id(1,"Z") and not id(1,"X"),"upgraded charge excludes ordinary-only finishers")
c.variant="PlanetaryRasengan";c.phase="Preparing";check(quick("F")=="PlanetaryRasengan","keep charge visible without enabling an early directed strike")
c.phase="Holding";check(id(1,"F")=="PlanetaryRasenganAim" and id(1,"T")=="MiniRasenshuriken","F follows planetary and mini stays available")
c.kcm=false;c.kurama=true;check(id(1,"G")=="KuramaCloneCombo" and id(2,"G")==nil and id(5,"Q")=="KuramaBomb","full Kurama grants Bijudama instead of KCM")
c.meditation=2;check(id(4,"R")=="MeditationRecall" and id(5,"E")=="KuramaThreeHead","owned meditation clones reveal recall and Kurama fusion")
c.kurama=false;c.kcm=true;c.cloakCount=2
check(id(5,"H")=="KuramaHead" and id(5,"F")=="ChakraCloak" and id(5,"G")=="ChakraCloakCancel","KCM II head bomb and cloak controls")
c.kcmRank=1;check(id(5,"H")==nil,"KCM I cannot summon a head");c.kcmRank=2
c.kcmRank=1;check(id(5,"H")==nil and id(5,"F")==nil,"head and sharing require KCM II")
c.kcm=false;check(id(5,"G")=="ChakraCloakCancel","cloak can be revoked after KCM exit")
c.kurama=true;c.threeHead=true;check(id(5,"E")==nil,"three heads cannot be activated twice")
c.kcmRank=2;c.threeHead=false;c.cloakCount=0
local hints=require("../src/client/Controllers/AbilityDescriptions")
check(hints.CloneComboKeys=="1 → Q → 2","combo matches active controls")
for _,technique in {"ShadowClones","Rasengan"} do
 local description=(hints :: {[string]:string})[technique]
 check(string.find(description,hints.CloneComboKeys,1,true)~=nil and string.find(description,hints.CloneComboSteps,1,true)~=nil,"combo remains available on "..technique)
end
local icons=require("../src/client/Controllers/NarutoIconData")
local seen:{[string]:boolean}={}
for _,sage in {false,true} do for _,kcm in {false,true} do for _,kurama in {false,true} do
 for _,variant in {"","Rasengan","Odama","SageShurikenBook","KcmRasenganBook","Rasenshuriken","RasenRenShuriken","PlanetaryRasengan"} do
  c.sage=sage;c.kcm=kcm;c.kurama=kurama;c.variant=variant;c.held=variant~=""
  for group=1,5 do
   local mobileKeys:{[string]:string}={}
   local mobile=M.entries(group,c,true)
   check(#mobile<=9,"touch book fits all nodes")
   for _,entry in mobile do
    check(not mobileKeys[entry.key],"touch form resolves each key once")
    mobileKeys[entry.key]=entry.id
   end
   local keys:{[string]:boolean}={}
   for _,entry in M.entries(group,c) do
    check(mobileKeys[entry.key]==entry.id,"every active shortcut has an equivalent touch node")
    check(not keys[entry.key] and table.find(M.Keys,entry.key)~=nil,"unique supported keys")
    keys[entry.key]=true;seen[entry.id]=true
    check((icons :: any)[entry.id]~=nil,"icon missing for "..entry.id)
    check(Kit.allowed("OrangeNinja",entry.id) and (Config.PrototypeEnabled :: {[string]:boolean})[entry.id]==true,"every displayed technique admitted")
    check(not Kit.allowed("Sasuke",entry.id),"hero isolation")
    if entry.quick then
     local plan=Quick.plan("",entry.quick,sage,kcm)
     check(plan~=nil,"quick preparation exists")
     for _,step in plan or {} do check(M.allowed(step),"all preparation stages admitted") end
    end
   end
  end
 end
end end end
for _,v in {"RikudoHY","RikudoHZ","ChakraKnife","MagmaRasenshuriken","MeditationToggle"} do
 check(not seen[v] and not M.allowed(v),"Six Paths/unimplemented not exposed: "..v)
end
for index,line in Learning.Order do check(Kit.learning("OrangeNinja",Kit.Numbers[index])==line,"numbers learn matching source line") end
local p={Level=30,SkillPoints=10,Learned={KCM=2}}
check(Learning.reason(p,"KCM")=="MaxRank" and not Learning.learn(p,"KCM") and p.SkillPoints==10,"KCM II cap never spends for Rikudo")
print("PASS NarutoMenu: "..checks.." form, routing, preparation, permission and progression checks")
