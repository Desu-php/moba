--!strict
-- Playable non-Six-Paths branches. Source-only techniques are not cast buttons.
export type Entry={key:string,id:string,name:string,quick:string?,command:string?}
export type Context={rasengan:number,clones:number,gama:number,sageRank:number,kcmRank:number,level:number,
 sage:boolean,kcm:boolean,kurama:boolean,held:boolean,variant:string,adult:boolean,meditation:number,
 phase:string,enlarged:boolean,headReady:boolean,cloakCount:number,threeHead:boolean}
local M={MaxKcmRank=2}
M.Keys={"Q","E","R","F","T","G","H","J","Y","U"}
M.Groups={"NarutoRasengan","NarutoClones","NarutoGamakichi","NarutoSage","NarutoKurama"}
M.Names={"РАСЕНГАНЫ","ТЕНЕВЫЕ КЛОНЫ","ГАМАКИЧИ","РЕЖИМ МУДРЕЦА","ЧАКРА КУРАМЫ"}
local allowed:{[string]:boolean}={Rasengan=true,Odama=true,Rasenshuriken=true,RasenshurikenThrow=true,
 SageRasenganStrike=true,ChoOdama=true,SageRasenshuriken=true,RasenRenShuriken=true,
 PlanetaryRasengan=true,RasenRangan=true,RasenKyugan=true,RasenRampage=true,
 ShadowClones=true,CloneCommand=true,Gamakichi=true,GamakichiOil=true,GamakichiChop=true,
 SageMode=true,MeditationCast=true,MeditationRecall=true,KCM=true,KcmCancel=true,KcmDash=true,KuramaConvert=true,KuramaForm=true,KuramaBomb=true}
for id in require("./NarutoExtraCatalog") do allowed[id]=true end
allowed.ShadowSleep=true
function M.allowed(id:string):boolean return allowed[id]==true end
function M.entries(group:number,c:Context):{Entry}
 local out:{Entry}={}
 local function add(key:string,id:string,name:string,quick:string?,command:string?)
  table.insert(out,{key=key,id=id,name=name,quick=quick,command=command})
 end
 if group==1 then
  if c.kurama then return out end
  local shuriken=c.held and (c.variant=="Rasenshuriken" or c.variant=="RasenRenShuriken")
  if shuriken then
   if c.variant=="Rasenshuriken" and not c.enlarged then add("F","RasenshurikenEnlarge",if c.sage then "Чо Одама сюрикен" else "Одама сюрикен") end
   return out
  end
  if c.rasengan>=1 then add("Q","Rasengan","Расенган","Rasengan") end
  if c.rasengan>=2 then add("E","Odama",if c.kcm then "Ветка KCM" else "Одама","Odama") end
  if c.rasengan>=3 then add("R","Rasenshuriken","Расенсюрикен","Rasenshuriken") end
  if c.sage then
   if c.held and c.variant=="Rasengan" and not c.kcm then add("F","SageRasenganStrike","Расен Ренган") end
   if c.held and c.variant=="Odama" and c.level>=16 then add("T","ChoOdama","Чо Одама") end
   if c.rasengan>=3 then add("G","RasenRenShuriken","Парный сюрикен","RasenRenShuriken") end
  end
  if c.kcm and c.held and (c.variant=="Rasengan" or c.variant=="KcmRasenganBook") then
   add("H","PlanetaryRasengan","Планетарный")
   add("J","RasenRangan","Мини-Биджудама")
   if c.variant=="Rasengan" then
    add("Y","RasenKyugan","Кьюган")
    add("U","RasenRampage","Ранган")
   end
  end
  if c.kcm and c.held then
   if c.variant=="PlanetaryRasengan" then add("F","PlanetaryRasenganAim","Направить удар") end
   if c.variant=="Rasengan" or c.variant=="KcmRasenganBook" or c.variant=="PlanetaryRasengan" then add("T","MiniRasenshuriken","Мини-сюрикен") end
  end
 elseif group==2 then
  if c.clones>0 then add("Q","ShadowClones","Призвать") end
  if c.clones>0 or c.gama>0 then
   add("E","CloneCommand","Атаковать")
   add("R","CloneCommand","Ко мне",nil,"Follow")
   add("F","CloneCommand","Стоять",nil,"Hold")
  end
  if c.clones>=2 and not c.kurama then add("T","ShadowSleep","Ойроке") end
  if c.clones>0 then
   if c.kurama then add("G","KuramaCloneCombo","Совместный залп")
   elseif c.sage and c.held and (c.variant=="Rasenshuriken" or c.variant=="RasenRenShuriken") then add("G","CloneShuriken","Клон с сюрикеном") end
  end
 elseif group==3 then
  if c.gama>0 then add("Q","Gamakichi","Призвать");add("E","GamakichiOil","Масло") end
  if c.adult then add("R","GamakichiChop","Удары мечом") end
 elseif group==4 then
  if c.sageRank>0 then add("Q","SageMode","Включить") end
  if c.sageRank>0 then add("E","MeditationCast","Медитация") end
  if c.meditation>0 then add("R","MeditationRecall","Вернуть чакру") end
 elseif group==5 then
  if c.kurama then add("Q","KuramaBomb","Бомба хвостатого")
  elseif c.kcm then add("Q","KcmCancel","Выйти из KCM");add("E","KcmDash","Рывок")
  elseif c.kcmRank>0 and not c.kurama then add("Q","KCM",if c.kcmRank>=2 then "KCM II" else "KCM I") end
  if c.level>=21 then add("R","KuramaForm","Полная Курама") end
  if c.level>=16 then add("T","KuramaConvert","Обмен чакры") end
  if c.kcm and c.kcmRank>=2 then
   add("F","ChakraCloak","Покров союзникам")
   add("H",if c.headReady then "KuramaHeadBomb" else "KuramaHead",if c.headReady then "Выстрел по прицелу" else "Голова Курамы")
  end
  if c.cloakCount>0 then add("G","ChakraCloakCancel","Снять покров") end
  if c.kurama and c.meditation>=2 and not c.threeHead then add("E","KuramaThreeHead","Три головы") end
 end
 return out
end
function M.resolve(group:number,key:string,c:Context):Entry?
 for _,entry in M.entries(group,c) do if entry.key==key then return entry end end
 return nil
end
return table.freeze(M)
