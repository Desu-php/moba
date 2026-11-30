--!strict
-- Nman, the masked war-arc Obito in Naruto Legend 1.7a FIX20.3.
local D = {}
D.GroupKeys = {"One","Two","Three","Four","Five"}
D.ActionKeys = {"Q","E","R","F","C"}
D.Groups = {
	{name="Катон", ids={"ObitoFire","ObitoBarrier","ObitoGuardSelf"}},
	{name="Мокутон", ids={"ObitoWood","ObitoCapture"}},
	{name="Додзюцу", ids={"ObitoEye","ObitoIllusion"}},
	{name="Камуи", ids={"ObitoVortex","ObitoDimension","ObitoPhase","ObitoTravel","ObitoShuriken"}},
	{name="Риннеган", ids={"ReceiverStance","ObitoChains","RinneStatue"}},
}
export type Spell = {id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string}
D.Spells = {} :: {[string]:Spell}
D.Ids = {} :: {string}
local function add(id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
	D.Spells[id]={id=id,name=name,line=line,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
	table.insert(D.Ids,id)
end
add("ObitoFire","Гокакью","ObitoFire","Point",1000,500,90,35,4,"Выдохните пламя в направлении прицела. С Мангэкё и готовым Джикукан Идо огонь закручивается в Бакуфу Ранбу.")
add("ObitoBarrier","Учиха Каэндзин","ObitoBarrier","Ally",900,220,130,80,10,"Огненный барьер защищает союзника и обжигает противников рядом с ним.")
add("ObitoGuardSelf","Каэндзин на себя","ObitoBarrier","Self",0,220,130,80,10,"Окружите себя огненным барьером. Перезарядка общая с защитой союзника.")
add("ObitoWood","Сашики но дзюцу","ObitoWood","Either",1000,150,110,60,1.5,"В землю — древесное копьё с оглушением. Во врага в пределах 450 ед. — ряд шипов с замедлением.")
add("ObitoCapture","Захват Мокутоном","ObitoWood","Enemy",75,0,170,80,4,"Вблизи удерживайте противника корнями до четырёх секунд. Движение прерывает захват.")
add("ObitoEye","Шаринган","ObitoEye","Self",0,0,20,.5,0,"Включите глаз для усиления атак и глазных техник. С третьего ранга открывается Мангэкё, с пятого — Риннеган.")
add("ObitoIllusion","Гендзюцу","ObitoEye","Enemy",250,0,90,60,3,"Усыпите врага на три секунды. Атака пробуждает цель и наносит 50 дополнительного чистого урона.")
add("ObitoVortex","Камуи · воронка","ObitoEye","Unit",120,0,110,0,12,"После подготовки перенесите ближайшего врага или союзника в Камуи. Союзник возвращается к Обито.")
add("ObitoDimension","Смена измерения","ObitoEye","Self",0,0,110,1,0,"Стойте неподвижно, чтобы уйти в Камуи. Повторите для возврата или выберите Джикукан Идо.")
add("ObitoPhase","Дематериализация","ObitoEye","Self",0,0,5,2,0,"Пропускайте атаки сквозь тело ценой чакры. Нажмите ещё раз для материализации.")
add("ObitoTravel","Джикукан Идо","ObitoEye","Either",99999,0,0,6,1,"Из измерения Камуи переместитесь к точке или врагу. При выходе у врага нанесите удар и оттолкните его.")
add("ObitoShuriken","Камуи-сюрикены","ObitoEye","Point",1500,0,100,20,1,"Выпустите веер сюрикенов из Камуи. Вблизи они наносят 40% урона.")
add("ObitoChains","Мазо но Кусари","ObitoEye","Either",2000,0,120,100,4,"В цель — длинная цепь. В направлении — десять цепей за три секунды. Попадание приковывает на четыре секунды.")
local nagato=require("./NagatoDefinitions")
for _,id in {"ReceiverStance","RinneStatue"} do
	local spell=nagato.Spells[id]
	add(id,spell.name,"ObitoEye",spell.target,spell.range,spell.radius,spell.mana,spell.cd,spell.duration,
		if id=="ReceiverStance" then "Чёрные стержни могут на четыре секунды приковать врага при атаке." else spell.hint)
end
function D.cooldownKey(id:string):string
	return if id=="ObitoGuardSelf" then "ObitoBarrier" else id
end
function D.gate(id:string,eye:boolean,phase:boolean,dimension:boolean):string?
	if dimension then return if id=="ObitoDimension" or id=="ObitoTravel" then nil else "Вы в измерении Камуи" end
	if phase then return if id=="ObitoPhase" then nil else "Сначала материализуйтесь" end
	if id=="ObitoTravel" then return "Сначала войдите в измерение Камуи" end
	if D.Spells[id].line=="ObitoEye" and id~="ObitoEye" and not eye then return "Включите Шаринган" end
	return nil
end
return table.freeze(D)
