--!strict
-- Playable non-Six-Paths branches. Source-only techniques are not cast buttons.
export type Entry={key:string,id:string,name:string,quick:string?,command:string?}
export type Context={rasengan:number,clones:number,sageRank:number,kcmRank:number,level:number,
 sage:boolean,kcm:boolean,kurama:boolean,held:boolean,variant:string,meditation:number,
 phase:string,enlarged:boolean,cloakCount:number,threeHead:boolean}
local Progression=require("./HeroAbilityProgression")
local M={MaxKcmRank=2}
M.Keys={"Q","E","R","F","T","G","H","Z","X","C"}
-- Numeric slots without a book cast the equipped ability directly.
M.Groups={[1]="NarutoRasengan",[4]="NarutoSage",[5]="NarutoKurama"}
M.Names={[1]="РАСЕНГАНЫ",[4]="РЕЖИМ МУДРЕЦА",[5]="ЧАКРА КУРАМЫ"}
local allowed:{[string]:boolean}={Rasengan=true,Odama=true,Rasenshuriken=true,RasenshurikenThrow=true,
 SageRasenganStrike=true,ChoOdama=true,SageRasenshuriken=true,RasenRenShuriken=true,
 PlanetaryRasengan=true,RasenRangan=true,RasenKyugan=true,RasenRampage=true,
 ShadowClones=true,Gamakichi=true,
 SageMode=true,MeditationCast=true,MeditationRecall=true,KCM=true,KcmCancel=true,KcmDash=true,KuramaConvert=true,KuramaForm=true,KuramaBomb=true}
for id in require("./NarutoExtraCatalog") do allowed[id]=true end
function M.allowed(id:string):boolean return allowed[id]==true end
-- Touch shows locked nodes in the current branch. The live form/charge
-- still decides which branch and which action each slot represents.
function M.entries(group:number,c:Context,includeLocked:boolean?):{Entry}
 local out:{Entry}={}
 local function add(key:string,id:string,name:string,quick:string?,command:string?)
  if not includeLocked and not Progression.unlocked("OrangeNinja",id,c.level) then return end
  table.insert(out,{key=key,id=id,name=name,quick=quick,command=command})
 end
 if group==1 then
  if c.kurama then
   add("G","KuramaCloneCombo","Совместный залп")
   return out
  end
  local shuriken=c.held and (c.variant=="Rasenshuriken" or c.variant=="RasenRenShuriken")
  if includeLocked or c.rasengan>=1 then add("Q","Rasengan","Расенган","Rasengan") end
  if includeLocked or c.rasengan>=2 then add("E","Odama",if c.kcm then "Усилить заряд" else "Одама","Odama") end
  if includeLocked or c.rasengan>=3 then add("R","Rasenshuriken","Расенсюрикен","Rasenshuriken") end
  -- Keep the basic keys on screen while the held technique changes.
  if shuriken then
   if c.variant=="Rasenshuriken" and (includeLocked or not c.enlarged) then add("F","RasenshurikenEnlarge",if c.sage then "Чо Одама сюрикен" else "Одама сюрикен") end
   if c.sage and c.clones>0 then add("G","CloneShuriken","Клон с сюрикеном") end
   return out
  end
  if c.sage and not c.kcm then
   if includeLocked or (c.rasengan>=1 and (not c.held or c.variant=="Rasengan")) then add("F","SageRasenganStrike","Расен Ренган","SageRasenganStrike") end
   if includeLocked or (c.rasengan>=2 and (not c.held or c.variant=="Rasengan" or c.variant=="Odama")) then add("T","ChoOdama","Чо Одама","ChoOdama") end
   if includeLocked or c.rasengan>=3 then add("G","RasenRenShuriken","Парный сюрикен","RasenRenShuriken") end
  end
  if c.kcm then
   add("T","MiniRasenshuriken","Мини-сюрикен","MiniRasenshuriken")
   if c.held and c.variant=="PlanetaryRasengan" then
    if c.phase=="Holding" then add("F","PlanetaryRasenganAim","Направить удар")
    elseif c.phase=="Preparing" then add("F","PlanetaryRasengan","Планетарный","PlanetaryRasengan") end
    return out
   end
   add("F","PlanetaryRasengan","Планетарный","PlanetaryRasengan")
   add("G","RasenRangan","Мини-Биджудама","RasenRangan")
   if includeLocked or c.variant~="KcmRasenganBook" then
    add("Z","RasenKyugan","Кьюган","RasenKyugan")
    add("X","RasenRampage","Ранган","RasenRampage")
   end
   if c.sage then add("C","RasenRenShuriken","Парный","RasenRenShuriken") end
  end
 elseif group==4 then
  if c.sageRank>0 then add("Q","SageMode","Включить") end
  if c.sageRank>0 then add("E","MeditationCast","Медитация") end
  if includeLocked or c.meditation>0 then add("R","MeditationRecall","Вернуть чакру") end
 elseif group==5 then
  if c.kurama then add("Q","KuramaBomb","Бомба хвостатого")
  elseif c.kcm then add("Q","KcmCancel","Выйти из KCM")
  elseif c.kcmRank>0 and not c.kurama then add("Q","KCM",if c.kcmRank>=2 then "KCM II" else "KCM I") end
  if not c.kurama and (includeLocked or c.kcm) then add("E","KcmDash","Рывок") end
  if includeLocked or c.level>=21 then add("R","KuramaForm","Полная Курама") end
  if includeLocked or c.level>=16 then add("T","KuramaConvert","Обмен чакры") end
  if (includeLocked and not c.kurama) or (c.kcm and c.kcmRank>=2) then
   add("F","ChakraCloak","Покров союзникам")
   add("H","KuramaHead","Голова Курамы")
  end
  if c.cloakCount>0 then add("G","ChakraCloakCancel","Снять покров") end
  if c.kurama and (includeLocked or (c.meditation>=2 and not c.threeHead)) then add("E","KuramaThreeHead","Три головы") end
 end
 return out
end
function M.resolve(group:number,key:string,c:Context):Entry?
 for _,entry in M.entries(group,c) do if entry.key==key then return entry end end
 return nil
end
return table.freeze(M)
