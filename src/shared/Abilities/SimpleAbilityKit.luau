--!strict
-- The live five-slot loadout. Legacy families remain reference data only.
export type Slot={id:string,name:string,line:string,hint:string,quick:boolean?}
local Lightning=require("./SasukeLightningMenu")
local Fire=require("./SasukeFireMenu")
local Eyes=require("./SasukeEyesMenu")
local Complete=require("./SasukeCompleteKit")
local Nagato=require("./NagatoDefinitions")
local Naruto=require("./NarutoMenu")
local K={Keys={"Q","E","R","F","C"},Numbers={"One","Two","Three","Four","Five"}}
K.Naruto={
 {id="Rasengan",name="Расенганы",line="Rasengan",hint="1 — меню Расенганов. Q — обычный, E — Одама, R — Расенсюрикен. Подготовка автоматическая. В мудреце и KCM появляются дополнительные варианты."},
 {id="ShadowClones",name="Клоны",line="ShadowClones",hint="2 — меню клонов. Q — призыв, клоны самостоятельно выбирают цели. Число и усиления клонов зависят от ранга и формы."},
 {id="Gamakichi",name="Гамакичи",line="Gamakichi",hint="3 — меню призыва. Q — Гамакичи. Жаба сама применяет масло, а взрослая жаба также атакует мечом."},
 {id="SageMode",name="Мудрец",line="SageMode",hint="4 — режим мудреца. Q — включить, E — медитирующие клоны, R — вернуть их чакру. Усиленные Расенганы находятся на 1."},
 {id="KCM",name="Чакра Курамы",line="KCM",hint="5 — KCM и Курама. Q — включить / выйти из KCM, E — рывок, R — полная Курама, T — обмен чакры. Прокачка до KCM II, без Рикудо."},
} :: {Slot}
K.Sasuke={
 {id="Chidori",name="Молния",line="SasukeLightning",hint="1 — открыть молнию. Q — Чидори, E — Нагаши, R — меч молнии. С зарядом: Q — Сенбон, T — Эйсо. 1 — закрыть."},
 {id="SasukeFireball",name="Катон",line="SasukeFire",hint="2 — меню огня. Q — Гокакью; E — Хосенка, общая перезарядка. R — подготовить Кирин; через 4,5 с R заменяется на применение на 15 с. ЛКМ подтверждает цель."},
 {id="Aoda",name="Аода",line="SasukeSummon",hint="Выберите точку и подтвердите ЛКМ. Аода атакует и отравляет врагов самостоятельно. Взрослая Аода сама защищает раненого Саске или опутывает врага."},
 {id="Sharingan",name="Шаринган",line="SasukeEyes",hint="4 — включить / выключить глаза. III ранг заменяет Шаринган на Мангекё, IV — на Вечный Мангекё. Расход: 10 / 12 чакры в секунду. 5 — техники."},
 {id="SasukeGenjutsu",name="Техники глаз",line="SasukeEyes",hint="5 — подменю глаз. II: Q — гендзюцу. III: E — Аматерасу, T — потушить. Энтон и формы Сусаноо открываются с уровнем. Глаза открываются автоматически за 20 чакры. Кнопка 4 переключает их вручную."},
} :: {Slot}
local Itachi=require("./ItachiDefinitions")
local Neji=require("./NejiDefinitions")
local Zabuza=require("./ZabuzaDefinitions")
local Guy=require("./GuyDefinitions")
local Madara=require("./MadaraDefinitions")
local Obito=require("./ObitoDefinitions")
local Sasuke=require("./SasukeDefinitions")
local Kakashi=require("./KakashiDefinitions")
local noDirectSlots:{Slot}={}
function K.slots(hero:string,form:number?):{Slot}
 if hero=="Itachi" or hero=="Zabuza" or hero=="Neji" or hero=="Guy" or hero=="Madara" or hero=="Obito" or hero=="Kakashi" then return noDirectSlots end
 if hero=="Nagato" then return noDirectSlots end
 return if hero~="Sasuke" then K.Naruto elseif form and form>=3 then Complete.Slots else K.Sasuke
end
function K.index(key:string,modified:boolean,hero:string?):number?
 if modified or hero=="Itachi" or hero=="Zabuza" or hero=="Neji" or hero=="Guy" or hero=="Madara" or hero=="Obito" or hero=="Kakashi" or hero=="Nagato" then return nil end
 return table.find(K.Numbers,key)
end
function K.keyLabel(hero:string,index:number):string
 return tostring(index)
end
function K.learning(hero:string,key:string,form:number?):string?
 if hero=="Sasuke" and form and form>=3 then return nil end
 local index=table.find(K.Numbers,key)
 if hero=="Itachi" then
  local slot=table.find(Itachi.GroupKeys,key)
  return if slot then Itachi.Spells[Itachi.Groups[slot].ids[1]].line else nil
 end
 if hero=="Madara" then return if index then Madara.Spells[Madara.Groups[index].ids[1]].line else nil end
 if hero=="Obito" then return if index then Obito.Spells[Obito.Groups[index].ids[1]].line else nil end
 if hero=="Kakashi" then
  local slot=table.find(Kakashi.GroupKeys,key)
  return if slot then Kakashi.Spells[Kakashi.Groups[slot].ids[1]].line else nil
 end
 if hero=="Nagato" then return if index then Nagato.Slots[index].line else nil end
 if hero=="Sasuke" and index==5 then return nil end
 return if index then K.slots(hero)[index].line else nil
end
function K.quickWanted(index:number,rank:number):string
 return if index==2 then "Rasenshuriken" elseif rank>=2 then "Odama" else "Rasengan"
end
function K.allowed(hero:string,id:string,form:number?):boolean
 if hero=="Itachi" then return Itachi.Spells[id]~=nil end
 if hero=="Neji" then return Neji.Spells[id]~=nil end
 if hero=="Zabuza" then return Zabuza.Spells[id]~=nil end
 if hero=="Guy" then return Guy.Spells[id]~=nil end
 if hero=="Madara" then return Madara.Spells[id]~=nil end
 if hero=="Obito" then return Obito.Spells[id]~=nil end
 if hero=="Kakashi" then return Kakashi.Spells[id]~=nil end
 if hero=="Nagato" then return Nagato.Spells[id]~=nil end
 if hero=="Sasuke" and form and form>=3 then return Complete.allowed(id) end
 for _,slot in K.slots(hero) do if slot.id==id then return true end end
 if hero=="Sasuke" then return Lightning.allowed(id) or Fire.allowed(id) or Eyes.allowed(id) end
 return hero=="OrangeNinja" and Naruto.allowed(id)
end
function K.eyeMode(rank:number):number return if rank>=3 then 2 elseif rank>=1 then 1 else 0 end
-- Preview only. The server commits this plan after validating the requested technique.
export type EyeActivation={read key:string, read mode:number, read mana:number, read cd:number}
local function activation(key:string,mode:number,spell:{read mana:number,read cd:number}):EyeActivation
 return table.freeze({key=key,mode=mode,mana=spell.mana,cd=spell.cd})
end
local sasukeEye=activation("Sharingan",1,Sasuke.Spells.Sharingan)
local sasukeAdvanced=activation("Sharingan",2,Sasuke.Spells.Sharingan)
local kakashiEye=activation("KakashiSharingan",1,Kakashi.Spells.KakashiSharingan)
local kakashiAdvanced=activation("KakashiMangekyo",2,Kakashi.Spells.KakashiMangekyo)
local obitoEye=activation("ObitoEye",1,Obito.Spells.ObitoEye)
local obitoAdvanced=activation("ObitoEye",2,Obito.Spells.ObitoMangekyo)
local itachiEye=activation("ItachiEye",1,Itachi.Spells.ItachiEye)
local itachiAdvanced=activation("ItachiEye",2,Itachi.Spells.ItachiEye)
local madaraEye=activation("MadaraEye",1,Madara.Spells.MadaraEye)
function K.eyeActivation(hero:string,id:string,rank:number,active:boolean):EyeActivation?
 if active or rank<1 then return nil end
 if hero=="Itachi" then
  local spell=Itachi.Spells[id]
  if not spell or spell.eye==0 or rank<spell.eye then return nil end
  return if rank>=3 then itachiAdvanced else itachiEye
 end
 if hero=="Sasuke" then
  local spell=Sasuke.Spells[id]
  if not spell or spell.mode==0 or spell.mode>K.eyeMode(rank) or rank<spell.rank
   or id=="SusanooEnd" or id=="Mangekyo" then return nil end
  return if K.eyeMode(rank)==2 then sasukeAdvanced else sasukeEye
 elseif hero=="Obito" then
  local spell=Obito.Spells[id]
  if not spell or spell.line~="ObitoEye" or id=="ObitoEye" or id=="ObitoMangekyo" or id=="ObitoTravel" then return nil end
  if Obito.eyeAction(rank)=="ObitoMangekyo" then return obitoAdvanced end
  return if id=="ObitoIllusion" then obitoEye else nil
 elseif hero=="Kakashi" then
  local spell=Kakashi.Spells[id]
  if not spell or spell.line~="KakashiEye" or rank<spell.minRank or id=="KakashiSharingan" or id=="KakashiMangekyo" then return nil end
  return if Kakashi.eyeAction(rank)=="KakashiMangekyo" then kakashiAdvanced else kakashiEye
 elseif hero=="Madara" and Madara.Spells[id] and Madara.opensEye(id,active) then
  return madaraEye
 end
 return nil
end
return table.freeze(K)
