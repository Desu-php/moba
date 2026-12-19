--!strict
local Balance = require("../Config/BalanceConfig")
-- U012 (clan leader) in Naruto Legend 1.7a FIX20.3. Distances are Warcraft units.
local Nagato = require("./NagatoDefinitions")
local D = {}
D.BloomDelay = 3
D.BurnRadius = 12.5 -- studs
D.GroupKeys = {"One","Two","Three","Four","Five"}
D.ActionKeys = {"Q","E","R","F","C","T","G"}
D.Groups = {
	{name="Катон и Гунбай", ids={"DragonFlames","GreatFireLine","GreatFireFront","AshConceal","GunbaiGuard","UchihaReturn"}},
	{name="Мокутон", ids={"ForestAdvance","FlowerForest","WoodClones","WoodDragon","CellRecovery"}},
	{name="Шаринган", ids={"MadaraEye"}},
	{name="Мангэкё", ids={"MadaraIllusion","SusanooBones","YasakaVolley","MadaraSusanoo","PerfectSusanoo","SwordWaves","SwordCleave"}},
	{name="Риннеган", ids={"LimboPush","LimboBind","KyuinShield","KyuinDrain","RinneStatue","TengaiShinsei","ReceiverStance"}},
}
type Spell = {id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string}
D.Spells = {} :: {[string]:Spell}
D.Ids = {} :: {string}
local function add(id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
	D.Spells[id]={id=id,name=name,line=line,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
	table.insert(D.Ids,id)
end
add("DragonFlames","Рьюэн Хока","MadaraFire","Point",750,100,50,35,2,"Выпускает по одному огненному снаряду каждые 0,2 с, всего до десяти. В упор снаряд наносит 40% урона. Движение прерывает серию.")
add("GreatFireLine","Гока Мэссицу","MadaraFire","Point",750,805,50,35,4,"До четырёх секунд выдыхает огонь. Пламя расширяется впереди Мадары, наносит урон каждые 0,04 с и расходует 25 чакры в секунду.")
add("GreatFireFront","Гока Мэккяку","MadaraFire","Point",750,575,170,35,4,"За первую секунду разворачивает фронт с двумя огненными крыльями. Полный фронт требует ещё 120 чакры, затем 45 в секунду. Если чакры на фронт мало, срабатывает Мэссицу.")
add("AshConceal","Хайдзингакурэ","MadaraFire","Self",0,600,50,35,5,"Пепел расширяется вокруг места применения и один раз обжигает врагов во время расширения. Пять секунд облако скрывает находящихся внутри бойцов и лишает их обычной атаки до выхода.")
add("GunbaiGuard","Барьер Гунбая","MadaraFan","Self",0,0,95,100,2,"Веер парирует входящий урон. Запас барьера — 500, длительность и перезарядка зависят от ранга.")
add("UchihaReturn","Учиха Гаэси","MadaraFan","Self",0,500,180,180,3,"Три секунды парирует входящий удар веером, возвращая его силу врагам перед собой.")
add("ForestAdvance","Джукай Котан","MadaraWood","Point",1000,220,110,60,1,"Корни растут вдоль выбранного направления и замедляют противников на 30% на шесть секунд.")
add("FlowerForest","Каджукай Корин","MadaraWood","Self",0,2250,400,210,30,"Корни расходятся от Мадары. С 4-го ранга при поддержании не менее 3,5 с после завершения появляется пыльца, которая ранит и замедляет врагов. Катон поджигает заросли.")
add("WoodClones","Моку Буншин","MadaraWood","Self",0,0,140,Balance.WoodCooldown,20,"Две секунды стойте на месте. На уровнях 16, 18, 20, 23 и 26 появляются 1, 2, 3, 4 и 5 клонов соответственно.")
add("WoodDragon","Мокурью","MadaraWood","Point",1000,0,250,300,25,"Призывает древесного дракона в выбранную точку. Он сам преследует, удерживает врага и отнимает чакру.")
add("CellRecovery","Сайсэй Норёку","MadaraWood","Self",0,0,0,1,0,"Обменивает чакру на здоровье каждую секунду. Повторное применение прекращает лечение.")
add("MadaraEye","Шаринган","MadaraEye","Self",0,0,20,.5,0,"Глазные техники сами открывают глаз за 20 чакры. Нажмите 3, чтобы открыть или закрыть его вручную. Глаз усиливает обычные удары и эволюционирует с уровнем.")
add("MadaraIllusion","Гендзюцу","MadaraEye","Enemy",250,0,90,60,3,"Усыпляет врага на три секунды. Удар прерывает сон.")
add("SusanooBones","Рёбра Сусаноо","MadaraEye","Self",0,0,10,2,0,"Призывает кости Сусаноо для защиты. Повторное применение снимает их.")
add("YasakaVolley","Ясака но Магатама","MadaraEye","Point",850,90,120,60,1.8,"Сусаноо бросает параллельный ряд магатам. Для броска нужны рёбра или полная форма.")
add("MadaraSusanoo","Сусаноо","MadaraEye","Self",0,0,200,100,30,"Сусаноо на 30 с без рёбер. Поглощает 75% урона при ударе слабее 60 + уровень, иначе 30%. Открывает волны. С 20-го уровня даёт Сусаноо древесным клонам за 15 чакры каждому.")
add("PerfectSusanoo","Завершённое Сусаноо","MadaraEye","Self",0,0,300,300,30,"Подготовка 3 с, доплата 25% максимальной чакры. Поглощает 75% урона при ударе слабее 60 + уровень, иначе 30%. Открывает рассекающий удар.")
add("SwordWaves","Рассекающие волны","MadaraEye","Self",0,1500,200,30,1,"Четыре волны мечей расходятся в разные стороны и отбрасывают врагов.")
add("SwordCleave","Рассекающий удар","MadaraEye","Point",1500,500,100,30,1,"После замаха завершённое Сусаноо посылает ударную волну в выбранном направлении.")
add("LimboPush","Ринбо · отбрасывание","MadaraEye","Point",1000,900,120,100,2,"Тени идут от Мадары по направлению прицела, замедляют и оттесняют противников. Общая перезарядка с удержанием.")
add("LimboBind","Ринбо · удержание","MadaraEye","Enemy",1000,0,120,100,3.5,"Тень оглушает героя на 4 с, обычного бойца на 3,5 с.")
add("TengaiShinsei","Тенгай Шинсей","MadaraEye","Point",1400,1200,175,300,5.6,"Призывает два метеорита. Первый падает через 3,4 секунды, второй ещё через 2,2. Нужно активное Сусаноо.")
for _,id in {"KyuinShield","KyuinDrain","KyuinCancel","RinneStatue","ReceiverStance","ReceiverThrow"} do
	local s=Nagato.Spells[id]
	add(id,s.name,"MadaraEye",s.target,s.range,s.radius,s.mana,s.cd,s.duration,s.hint)
end
function D.cooldownKey(id:string):string
	local s=D.Spells[id]
	if s and s.line=="MadaraFire" then return "DragonFlames" end
	if id=="LimboBind" then return "LimboPush" end
	return Nagato.cooldownKey(id)
end
function D.fireVariant(id:string,rank:number,mana:number):string
	if id=="GreatFireFront" and mana<160+10*rank then return "GreatFireLine" end
	return id
end
function D.opensEye(id:string,eye:boolean):boolean
	return not eye and id~="MadaraEye" and id~="KyuinCancel" and D.Spells[id].line=="MadaraEye"
end
local function baseCost(id:string,rank:number,maximum:number,eye:boolean,avatars:number?):number
	if id=="MadaraSusanoo" then return D.Spells[id].mana + (avatars or 0)*Balance.AvatarMana end
	if id=="MadaraEye" and eye then return 0 end
	if id=="PerfectSusanoo" then return D.Spells[id].mana+math.ceil(maximum*.25) end
	if id=="GreatFireFront" then return 160+10*rank end
	if D.Spells[id].line=="MadaraFire" then return 40+10*rank end
	if Nagato.Spells[id] then return Nagato.cost(Nagato.Spells[id],rank) end
	return D.Spells[id].mana
end
function D.cost(id:string,rank:number,maximum:number,eye:boolean,avatars:number?):number
	return baseCost(id,rank,maximum,eye,avatars) + (if D.opensEye(id,eye) then D.Spells.MadaraEye.mana else 0)
end
function D.canPay(id:string,mana:number,cost:number,maximum:number):boolean
	if mana<cost then return false end
	if id~="PerfectSusanoo" then return true end
	-- Preserve the strict threshold on the unrounded quarter, including any eye fee.
	local quarter=maximum*.25
	local fixedCost=cost-math.ceil(quarter)
	return mana>fixedCost+quarter
end
function D.gate(id:string,form:number):string?
	if (id=="MadaraSusanoo" or id=="SusanooBones") and form>=2 then return "Сусаноо уже активно" end
	if id=="SwordCleave" and form~=3 then return "Нужно завершённое Сусаноо" end
	if (id=="SwordWaves" or id=="TengaiShinsei") and form<2 then return "Призовите Сусаноо" end
	if id=="YasakaVolley" and form==0 then return "Нужны рёбра Сусаноо" end
	return nil
end
function D.eyeName(rank:number):string
	return if rank>=5 then "Риннеган" elseif rank==4 then "Вечный Мангэкё" elseif rank==3 then "Мангэкё" else "Шаринган"
end
return table.freeze(D)
