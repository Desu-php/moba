--!strict
-- Udre, Naruto Legend 1.7a FIX20.3. Numbers use Warcraft units.
export type Spell={id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,eye:number,hint:string}
local D={
 GroupKeys={"One","Two","Three","Four","Five","Six","Seven"},
 ActionKeys={"Q","E","R","F","C","T"},
 Direct={[3]="ItachiEye",[4]="ItachiWater",[5]="ItachiCrow"} :: {[number]:string},
 Spells={} :: {[string]:Spell}, Ids={} :: {string},
 Groups={
  {name="Гендзюцу",ids={"ItachiBind","ItachiPaper","ItachiDark","ItachiUtakata","ItachiMirror","ItachiLoop"}},
  {name="Катон",ids={"ItachiFire","ItachiPhoenix","ItachiJump","ItachiBlackFire"}},
  {name="Шаринган",ids={"ItachiEye"}},
  {name="Подмена",ids={"ItachiWater"}},
  {name="Карасу",ids={"ItachiCrow"}},
  {name="Мангэкё",ids={"ItachiFlame","ItachiExtinguish","ItachiTsuki"}},
  {name="Сусаноо",ids={"ItachiRibs","ItachiSusanoo","ItachiYasaka","ItachiYata","ItachiSeal"}},
 }
}
local function add(g:number,i:number,name:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,eye:number,hint:string)
 local id=D.Groups[g].ids[i]
 local line=if g==1 then "ItachiGen" elseif g==2 then "ItachiFire" elseif g==4 or g==5 then id else "ItachiEye"
 D.Spells[id]={id=id,name=name,line=line,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,eye=eye,hint=hint}
 table.insert(D.Ids,id)
end
add(1,1,"Касегуи","Enemy",300,0,70,60,3,1,"Сон на 3 с и потеря 80 чакры. Удар будит цель, вражеская атака добавляет 50 чистого урона.")
add(1,2,"Моеру Ками","Enemy",450,0,80,40,2,1,"Удерживает 2 с даже под ударами и сжигает 50 чакры в секунду.")
add(1,3,"Агаре Куро","Enemy",460,0,100,80,3,1,"Сон на 3 с, потеря 20 чакры в секунду. Если не разбудить, цель замедлится на 40% на 6 с.")
add(1,4,"Утаката","Enemy",500,140,100,60,3.7,1,"После сна вороны бьют по исходной точке. Урон 250 + 4 × интеллект. Союзник может разбудить цель.")
add(1,5,"Кьё Тенчитен","Self",0,0,100,120,8,1,"Первый удар за 8 с открывает 4 с зеркала. Урон возвращается врагу в пределах 2000.")
add(1,6,"Изанами","Enemy",240,0,100,240,5,1,"Пишет движения и атаки 5 с. Петля до 2,5 с. Удар прерывает её с доп. уроном. На 30 с теряются правый глаз и Сусаноо.")
add(2,1,"Гикаку","Point",1000,300,50,35,4,0,"Огненное дыхание. Удержание расходует 25 чакры в секунду. Общий откат Катона.")
add(2,2,"Хосенка","Point",1500,100,50,35,4,0,"Серия из 20 огненных снарядов, урон вблизи снижен.")
add(2,3,"Тсумабени","Point",1500,100,180,35,.5,0,"Отскок назад и веер из 14 огненных снарядов.")
add(2,4,"Чёрный Катон","Point",1000,300,390,100,4,4,"После трёх секунд дыхания поджигает землю чёрным пламенем. Запускает и откат Катона.")
add(3,1,"Шаринган","Self",0,0,20,.5,0,0,"Глазные техники сами открывают глаз. 10 чакры/с, Мангэкё ещё 2. Шанс перемещения с ударом растёт с рангом.")
add(4,1,"Подмена","Self",0,300,50,40,20,0,"Исчезните на 3 с. Клон взрывается при атаке или повторном нажатии 4. Урон 60 × ранг + ловкость.")
add(5,1,"Карасу","Point",400,100,150,100,14,0,"Укажите врага для 4 с помех атакам или свободное место для призыва возле себя. Ворон сам сражается и применяет одну иллюзию с общим откатом.")
add(6,1,"Аматерасу","Point",1000,150,175,100,10,3,"После 1 с подготовки чёрный огонь можно направлять повторным Q в течение 4 с. Горение длится 10 с.")
add(6,2,"Потушить","Point",600,400,50,2,.3,3,"Гасит чёрное пламя вокруг указанной точки.")
add(6,3,"Цукуёми","Enemy",700,0,250,180,3,4,"До 3 с концентрации. Каждые 0,5 с враг теряет половину вашего интеллекта в HP, вы — четверть.")
add(7,1,"Рёбра","Self",0,0,10,2,0,4,"Снижают слабые удары на 40%, сильные на 25%. Расход 4 чакры/с и 20% входящего урона. Повтор снимает.")
add(7,2,"Сусаноо","Self",0,0,200,100,30,4,"Сразу вызывает Сусаноо на 30 с. Снижает слабые удары на 90%, сильные на 30%. Открывает Яту и Тоцуку.")
add(7,3,"Ясака","Point",700,400,120,60,.6,4,"В рёбрах или Сусаноо бросает магатаму. Урон по области 350 + 2 × ловкость.")
add(7,4,"Ята","Self",0,0,75,10,3,4,"В Сусаноо замирает на 3 с и блокирует атаки и магию.")
add(7,5,"Тоцука","Enemy",300,0,320,300,3,4,"Замах 0,7 с в Сусаноо. Запечатывает героя на 3 с. Цель неуязвима и не может действовать.")
function D.key(id:string):string
 return if id=="ItachiJump" or id=="ItachiPhoenix" then "ItachiFire" else id
end
function D.cost(id:string,rank:number,m:any):number
 if m and (id=="ItachiEye" and m:GetAttribute("ItachiEye") or id=="ItachiWater" and m:GetAttribute("ItachiDecoy") or id=="ItachiRibs" and m:GetAttribute("ItachiForm")==1) then return 0 end
 if id=="ItachiWater" or D.key(id)=="ItachiFire" then return 40+10*math.clamp(rank,1,5) end
 return D.Spells[id].mana
end
function D.gate(id:string,m:any,now:number):string?
 local form=m:GetAttribute("ItachiForm") or 0
 if D.Spells[id].eye>=3 and id~="ItachiTsuki" and (m:GetAttribute("ItachiBlindUntil") or 0)>now then return "Правый глаз закрыт" end
 if id=="ItachiYasaka" and form==0 then return "Нужны рёбра или Сусаноо" end
 if (id=="ItachiSeal" or id=="ItachiYata") and form~=2 then return "Нужно Сусаноо" end
 if (id=="ItachiRibs" or id=="ItachiSusanoo") and form==2 then return "Сусаноо активно" end
 if id=="ItachiBlackFire" and (m:GetAttribute("Ready_ItachiFire") or 0)>now then return "Катон восстанавливается" end
 return nil
end
function D.block(amount:number,level:number,form:number):number
 if form==0 then return 0 end
 if amount<60+level then return if form==2 then .9 else .4 end
 return if form==2 then .3 else .25
end
return table.freeze(D)
