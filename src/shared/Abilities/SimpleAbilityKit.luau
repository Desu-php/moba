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
 {id="ShadowClones",name="Клоны",line="ShadowClones",hint="2 — меню клонов. Q — призыв, E — цель для атаки, R — ко мне, F — стоять. Число и усиления клонов зависят от ранга и формы."},
 {id="Gamakichi",name="Гамакичи",line="Gamakichi",hint="3 — меню призыва. Q — Гамакичи, E — масло; R — удары мечом взрослой жабы. ЛКМ подтверждает цель."},
 {id="SageMode",name="Мудрец",line="SageMode",hint="4 — режим мудреца. Q — включить, E — медитирующие клоны, R — вернуть их чакру. Усиленные Расенганы находятся на 1."},
 {id="KCM",name="Чакра Курамы",line="KCM",hint="5 — KCM и Курама. Q — включить / выйти из KCM, E — рывок, R — полная Курама, T — обмен чакры. Прокачка до KCM II, без Рикудо."},
} :: {Slot}
K.Sasuke={
 {id="Chidori",name="Молния",line="SasukeLightning",hint="1 — открыть молнию. Q — Чидори, E — Нагаши, R — меч молнии. С зарядом: Q — Сенбон, T — Эйсо. 1 — закрыть."},
 {id="SasukeFireball",name="Катон",line="SasukeFire",hint="2 — меню огня. Q — Гокакью; E — Хосенка, общая перезарядка. R — подготовить Кирин; через 4,5 с R заменяется на применение на 15 с. ЛКМ подтверждает цель."},
 {id="Aoda",name="Аода",line="SasukeSummon",hint="Выберите точку и подтвердите ЛКМ. Аода атакует и отравляет врагов самостоятельно. Пока взрослая Аода жива, повторное нажатие просит защитить Саске."},
 {id="Sharingan",name="Шаринган",line="SasukeEyes",hint="4 — включить / выключить глаза. III ранг заменяет Шаринган на Мангекё, IV — на Вечный Мангекё. Расход: 10 / 12 чакры в секунду. Ctrl+4 — прокачка; 5 — техники."},
 {id="SasukeGenjutsu",name="Техники глаз",line="SasukeEyes",hint="5 — подменю глаз. II: Q — гендзюцу. III: E — Аматерасу, T — потушить. IV: Энтон и формы Сусаноо. Для применения включите глаза на 4. Прокачка — Ctrl+4."},
} :: {Slot}
local Kakashi=require("./KakashiDefinitions")
local noDirectSlots:{Slot}={}
function K.slots(hero:string,form:number?):{Slot}
 if hero=="Kakashi" then return noDirectSlots end
 if hero=="Nagato" then return noDirectSlots end
 return if hero~="Sasuke" then K.Naruto elseif form and form>=3 then Complete.Slots else K.Sasuke
end
function K.index(key:string,modified:boolean,hero:string?):number?
 if modified or hero=="Kakashi" or hero=="Nagato" then return nil end
 return table.find(K.Numbers,key)
end
function K.keyLabel(hero:string,index:number):string
 return tostring(index)
end
function K.learning(hero:string,key:string,form:number?):string?
 if hero=="Sasuke" and form and form>=3 then return nil end
 local index=table.find(K.Numbers,key)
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
 if hero=="Kakashi" then return Kakashi.Spells[id]~=nil end
 if hero=="Nagato" then return Nagato.Spells[id]~=nil end
 if hero=="Sasuke" and form and form>=3 then return Complete.allowed(id) end
 for _,slot in K.slots(hero) do if slot.id==id then return true end end
 if hero=="Sasuke" then return id=="AodaGuardSelf" or Lightning.allowed(id) or Fire.allowed(id) or Eyes.allowed(id) end
 return hero=="OrangeNinja" and Naruto.allowed(id)
end
function K.eyeMode(rank:number):number return if rank>=3 then 2 elseif rank>=1 then 1 else 0 end
return table.freeze(K)
