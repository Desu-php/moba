--!strict
-- U019, Naruto Legend 1.7a FIX20.3. Range and radius use Warcraft units.
local D = {}
D.ChibakuHeight = 30 -- studs above the selected ground point
D.SummonContact = .62
D.SummonRecovery = 1.08
D.StatueContact = .36 -- from the start of the two-handed strike
D.StatueSpeed = 300/16 -- WC3 walking variant, in studs per second
D.SpiritDragon = table.freeze({
	duration=15, speed=500/16, radius=300/16, interval=.5, scan=.35,
	acquire=50, pursue=62.5, launch=600/16,
})
function D.greatShinraReach(radius: number, phase: number): number
	return radius * ((1350 + 3600 * math.clamp(phase, 0, 1)) / 4950)
end
D.Hero = {UnitRawcode="U019", Strength=15, StrengthGrowth=.85, Agility=11, AgilityGrowth=.7,
	Intelligence=19, IntelligenceGrowth=1.95, BaseHealth=300, BaseMana=300, HealthPerStrength=20}
D.LearningOrder = {"DevaPath", "HumanPath", "NarakaPath", "PlanetaryDevastation", "NagatoRinnegan"}
D.Levels = {
	NagatoRinnegan={8,12,16,20}, DevaPath={1,6,11,16,21}, HumanPath={1,3,5,7,9}, NarakaPath={1,3,5,7,9}, PlanetaryDevastation={20},
} :: {[string]: {number}}
export type Spell = {id:string, name:string, line:string, hint:string, target:string, range:number, radius:number, mana:number, cd:number, duration:number, minRank:number?}
D.Slots = {
	{id="ShinraTensei", name="Шинра Тенсей", line="DevaPath", target="Self", range=0, radius=400, mana=100, cd=5, duration=0,
		hint="Отталкивает окружающих врагов. Чем ближе противник, тем сильнее толчок. Общая прокачка с Баншоо Теннин."},
	{id="BanshoTenin", minRank=2, name="Баншоо Теннин", line="DevaPath", target="Enemy", range=800, radius=0, mana=200, cd=5, duration=.5,
		hint="Выберите врага или союзника и подтвердите ЛКМ. Через полсекунды притягивает его к Нагато."},
	{id="SoulExtraction", name="Вытягивание души", line="HumanPath", target="Enemy", range=100, radius=0, mana=100, cd=60, duration=4,
		hint="Удерживает ближайшую выбранную цель до 4 с. Каждую секунду отнимает 1–5% максимального здоровья. Ниже 20% здоровья извлекает душу."},
	{id="KingOfHell", name="Адская статуя", line="NarakaPath", target="Self", range=0, radius=500, mana=160, cd=100, duration=10,
		hint="Оставляет статую на 8–10 с. Лечит союзников внутри статуи и каждые 2 с добивает вражеских героев с запасом здоровья ниже 20%."},
	{id="NagatoChibaku", name="Чибаку Тенсей", line="PlanetaryDevastation", target="Point", range=1000, radius=700, mana=500, cd=220, duration=9,
		hint="С уровня 20. Выберите точку на земле. Ядро поднимает врагов с 2,3 до 7 с. На 9-й секунде сфера падает, нанося 480 + 4 × разум чистого урона. Расходует 20% максимального здоровья."},
} :: {Spell}
D.Spells = {} :: {[string]: Spell}
for _, spell in D.Slots do D.Spells[spell.id] = spell end
D.GroupKeys={"One","Two","Three","Four","Five","Six"}
D.ActionKeys={"Q","E","R","F","C","Z","X"}
D.Groups = {
	{name="Гравитация", ids={"BanshoTenin","ShinraTensei","StrongShinra","GreatShinra","NagatoChibaku"}},
	{name="Арсенал", ids={"KyuinShield","KyuinDrain","KyuinCancel","ShuraCannon","ReceiverThrow","ReceiverStance","RainTiger"}},
	{name="Души", ids={"SoulExtraction","SoulMode","KingOfHell","RinneRebirth"}},
	{name="Призывы", ids={"RinneBird","RinneHound","RinneStatue"}},
	{name="Хамелеон", ids={"RinneChameleon"}},
	{name="Звери", ids={"RinneRhino","RinneOx","RinnePanda","RinneCrab","RinneCentipede"}},
}
local function add(id:string,name:string,line:string,rank:number,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
	D.Spells[id]={id=id,name=name,line=line,minRank=rank,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
end
add("StrongShinra","Сильная Шинра","DevaPath",3,"Self",0,700,320,35,1,"Мощная ударная волна. Цена — 10% максимального здоровья.")
add("GreatShinra","Великая Шинра","DevaPath",5,"Self",0,4950,1000,500,4,"Нагато поднимается над землёй. Волна расширяется примерно до 309 студов. Цена — 40% максимального здоровья. Строения получают 30% урона, максимум 60% их здоровья за применение.")
add("ShuraCannon","Шура но Ко","Innate",0,"Point",2000,400,150,40,1.5,"Пушка пути Асуры. После подготовки лазер летит вперёд и взрывается при попадании в противника.")
add("KyuinShield","Кьюин · барьер","Innate",0,"Self",0,250,0,50,4,"Поглощает урон техник по союзникам рядом. За поглощение восстанавливает до 100 чакры.")
add("KyuinDrain","Кьюин · поглощение","Innate",0,"Enemy",200,0,0,50,4,"Четыре секунды перекачивает чакру выбранного врага. Общая перезарядка с барьером.")
add("KyuinCancel","Прервать Кьюин","Innate",0,"Self",0,0,0,0,0,"Завершает поглощение или барьер.")
add("SoulMode","Режим Нингендо","HumanPath",1,"Self",0,0,0,0,0,"Переключает комбинацию вытягивания души: обычная, с пушкой, с пушкой и Кьюином.")
add("RinneRebirth","Ринне Тенсей","NarakaPath",5,"Self",0,0,1400,297.33,2.33,"Воскрешает павших союзных героев ценой жизни Нагато. На арене вместо жертвы восстанавливает себе 45% здоровья.")
add("ReceiverThrow","Куройбо · бросок","NagatoRinnegan",2,"Point",800,0,0,10,.25,"Один бросок за первые 11 с стойки. Чёрный стержень поражает первого врага на линии, наносит 70 урона и оглушает на 2 с.")
add("ReceiverStance","Куройбо · ограничители","NagatoRinnegan",2,"Self",0,0,150,100,15,"На 15 с удары получают шанс около 11% пронзить цель. После успешного притяжения есть 1 с на гарантированное срабатывание при атаке.")
add("RinneBird","Крылатый призыв","NagatoRinnegan",1,"Self",0,0,100,90,25,"Птица сама находит врагов и сбрасывает бомбы. На IV ранге растут здоровье и урон.")
add("RinneHound","Адский Цербер","NagatoRinnegan",3,"Self",0,0,100,90,25,"Цербер бьёт по площади. При гибели делится на четырёх псов на 15 секунд.")
add("RinneChameleon","Хамелеон","NagatoRinnegan",3,"Self",0,0,100,120,35,"Сам хватает врага языком, маскируется при ранении и укрывает тяжелораненого союзника поблизости.")
add("RinneStatue","Гедо Мазо","NagatoRinnegan",2,"Self",0,0,300,300,30,"Статуя Обито преследует врагов. У Нагато и Мадары она атакует с места. Статуя Нагато один раз выпускает дракона. Он летает независимо от статуи 15 с и отнимает у ближайших врагов 3% максимального здоровья в секунду. У Нагато между статуей и призывом зверей должно пройти 15 с.")
add("RainTiger","Укотора Дзидзай","NagatoRinnegan",2,"Self",0,800,100,45,8,"Дождь на 8 с. Светлая рябь возле Нагато подсказывает, что в зоне есть вражеский герой.")
-- The five additional Animal Path summons share a recovery, like choices of one jutsu.
local animals={
	RinneRhino={"Гигантский носорог","Бросается к врагу, при первом ударе оглушает его."},
	RinneOx={"Гигантский бык","Бьёт рогами и задевает врагов рядом с целью."},
	RinnePanda={"Каменная панда","Неподвижная панда принимает половину обычного урона хозяина в радиусе 10 студов."},
	RinneCrab={"Гигантский рак","Поражает врага струёй пены на расстоянии."},
	RinneCentipede={"Сороконожка","Сегментированный призыв быстро преследует и кусает врагов."},
}
for id,info in animals do add(id,info[1],"NagatoRinnegan",2,"Self",0,0,120,65,18,info[2].." Общая перезарядка этой страницы — 65 с.") end
function D.isCreatureSummon(id:string):boolean
	return animals[id]~=nil or id=="RinneBird" or id=="RinneHound" or id=="RinneChameleon" or id=="RinneStatue"
end
function D.cooldownKey(id:string):string
	if animals[id] then return "RinneRhino" end
	return if id=="KyuinDrain" then "KyuinShield" else id
end
function D.cost(spell: Spell, rank: number): number
	local extra = math.clamp(rank,1,5)-1
	return spell.mana + (if spell.id=="SoulExtraction" then 50*extra elseif spell.id=="KingOfHell" then 10*extra else 0)
end
return table.freeze(D)
