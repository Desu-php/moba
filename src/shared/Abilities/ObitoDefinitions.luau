--!strict
-- Nman, the masked war-arc Obito in Naruto Legend 1.7a FIX20.3.
local D = {}
D.ChakraReserve = 30
D.ControlsHint = "3 — глаз · 1, 2, 4, 5 — группы техник"
D.GroupKeys = {"One","Two","Three","Four","Five"}
D.ActionKeys = {"Q","E","R","F","C"}
D.Groups = {
	{name="Катон", ids={"ObitoFire","ObitoBarrier","ObitoGuardSelf"}},
	{name="Мокутон", ids={"ObitoWood","ObitoWoodSpear","ObitoCapture"}},
	{name="Шаринган", ids={"ObitoEye"}},
	{name="Камуи", ids={"ObitoVortex","ObitoDimension","ObitoPhase","ObitoIllusion","ObitoShuriken"}},
	{name="Риннеган", ids={"ReceiverStance","ObitoChains","RinneStatue"}},
}
export type Spell = {id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string}
D.Spells = {} :: {[string]:Spell}
D.Ids = {} :: {string}
local function add(id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
	D.Spells[id]={id=id,name=name,line=line,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
	table.insert(D.Ids,id)
end
add("ObitoFire","Гокакью","ObitoFire","Point",750,500,50,35,4,"Выдохните пламя в направлении прицела. С Мангэкё и готовым Джикукан Идо огонь закручивается в Бакуфу Ранбу.")
add("ObitoBarrier","Учиха Каэндзин","ObitoBarrier","Ally",900,220,90,80,10,"Огненный барьер удерживает и защищает союзника, обжигая противников рядом с ним.")
add("ObitoGuardSelf","Каэндзин на себя","ObitoBarrier","Self",0,220,90,80,10,"Остановитесь под защитой огненного барьера. Перезарядка общая с защитой союзника.")
add("ObitoWood","Древесные шипы","ObitoWood","Point",450,300,110,60,1,"Выберите область земли. Через секунду шипы поражают и замедляют врагов внутри круга. Перезарядка общая с древесным копьём. Пассивно: удар рукой может выпустить ветвь (примерно 8/9/10/11% по рангу, раз в 5 с).")
add("ObitoWoodSpear","Древесное копьё","ObitoWood","Point",1000,100,110,60,1.5,"Укажите направление броска. Первый враг на пути копья получает урон и оглушение на 1,5 с. Перезарядка общая с древесными шипами.")
add("ObitoCapture","Захват Мокутоном","ObitoWood","Enemy",75,0,170,80,4,"Удерживайте врага корнями до 4 с. Движение или оглушение Обито, а также смерть цели прерывают захват.")
add("ObitoEye","Шаринган","ObitoEye","Self",0,0,20,.5,0,"Глазные техники сами открывают глаз за 20 чакры. Кнопка 3 переключает его вручную. С третьего ранга открывается Мангэкё, с пятого — Риннеган.")
add("ObitoMangekyo","Мангэкё Шаринган","ObitoEye","Self",0,0,20,1,0,"Камуи автоматически открывает Мангэкё за 20 чакры. Открытый глаз усиливает Катон. Расход — 12 чакры в секунду. Повторное нажатие закрывает глаз.")
add("ObitoIllusion","Гендзюцу","ObitoEye","Enemy",250,0,90,60,3,"Усыпите врага на три секунды. Атака пробуждает цель и наносит 50 дополнительного чистого урона.")
add("ObitoVortex","Камуи · воронка","ObitoEye","Unit",100,0,110,0,12,"На арене перенесите врага или союзника в Камуи. Внутри Камуи верните перенесённую цель на арену.")
add("ObitoDimension","Смена измерения","ObitoEye","Self",0,0,110,1,0,"Стойте на месте 1 с. Нажмите E, чтобы войти в Камуи и сражаться там, или удерживайте E до входа, чтобы сразу выбрать выход. При 30 чакры вернётесь к месту входа.")
add("ObitoPhase","Дематериализация","ObitoEye","Self",0,0,5,2,0,"Нажмите R, чтобы проходить сквозь препятствия и бойцов. В этом состоянии можно только двигаться. Тело в Камуи уязвимо для врагов. Повторите R для возврата.")
add("ObitoTravel","Джикукан Идо","ObitoEye","Either",99999,0,0,6,1,"Перетащите поле или выберите район на миникарте. Нажмите на землю для выхода или на видимого врага для удара с отбрасыванием. К входу — центр стика или пробел. На ПК работают WASD, край экрана и колесо. Отмена — ×, ПКМ или E.")
add("ObitoShuriken","Камуи-сюрикены","ObitoEye","Point",1500,0,100,20,1,"Выпустите до шести сюрикенов. Каждый дополнительно расходует 8 чакры. Вблизи они наносят 40% урона.")
add("ObitoChains","Мазо но Кусари","ObitoEye","Either",1700,0,120,100,4,"В цель — длинная цепь. В направлении — десять цепей поочерёдно вправо и влево. Попадание приковывает на четыре секунды.")
local nagato=require("./NagatoDefinitions")
for _,id in {"ReceiverStance","RinneStatue"} do
	local spell=nagato.Spells[id]
	add(id,spell.name,"ObitoEye",spell.target,spell.range,spell.radius,spell.mana,spell.cd,spell.duration,
		if id=="ReceiverStance" then "Чёрные стержни могут на четыре секунды приковать врага при атаке." else spell.hint)
end
-- Pasive3 draws a real number from [1,100] and uses a strict comparison.
function D.woodProc(rank:number,roll:number):boolean
	return rank>0 and roll<8+math.min(rank,4)
end
function D.woodProcDamage(rank:number,strength:number):number
	return 40+35*rank+strength
end
function D.eyeAction(rank:number):string
	return if rank>=3 then "ObitoMangekyo" else "ObitoEye"
end
function D.directAction(slot:number,eyeRank:number):string?
	return if slot==3 then D.eyeAction(eyeRank) else nil
end
function D.cost(id:string,rank:number,maximum:number):number
	if id=="ObitoFire" then return 40+10*math.clamp(rank,1,5) end
	if id=="ObitoBarrier" or id=="ObitoGuardSelf" then return 80+10*math.clamp(rank,1,5) end
	if id=="ObitoPhase" then return D.Spells[id].mana+.005*maximum end
	return D.Spells[id].mana
end
function D.castRange(id:string,unitTarget:boolean):number
	if id=="ObitoChains" and not unitTarget then return 1200 end
	return D.Spells[id].range
end
function D.cooldownKey(id:string):string
	if id=="ObitoWoodSpear" then return "ObitoWood" end
	if id=="ObitoMangekyo" then return "ObitoEye" end
	return if id=="ObitoGuardSelf" then "ObitoBarrier" else id
end
function D.gate(id:string,eye:boolean,phase:boolean,dimension:boolean,mangekyo:boolean?,inRealm:boolean?):string?
	if (dimension or inRealm) and id=="ObitoPhase" then return "Тело уже в Камуи" end
	if inRealm and not dimension and (id=="ObitoDimension" or id=="ObitoVortex") then return "Вы в измерении Камуи" end
	if phase then return if id=="ObitoPhase" then nil else "Сначала материализуйтесь" end
	if id=="ObitoEye" or id=="ObitoMangekyo" then return nil end
	if (id=="ObitoVortex" or id=="ObitoDimension" or id=="ObitoPhase" or id=="ObitoShuriken") and not mangekyo then return "Включите Мангэкё" end
	if id=="ObitoTravel" then return if dimension then nil else "Сначала войдите в измерение Камуи" end
	if D.Spells[id].line=="ObitoEye" and not eye then return "Включите Шаринган" end
	return nil
end
return table.freeze(D)
