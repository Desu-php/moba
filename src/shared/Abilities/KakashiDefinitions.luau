--!strict
-- Hmkg in Naruto Legend 1.7a FIX20.3. The fifth eye rank belongs to Obito's upgrade.
local D = {}
D.LearningOrder = {"KakashiTechniques","KakashiEarthDive","KakashiPack","KakashiEye"}
D.GroupKeys = {"One","Two","Three","Four","Five","Six"}
D.ActionKeys = {"Q","E","R","F","C","Z","X"}
D.Levels = {
	KakashiTechniques={4,8,12,16}, KakashiEarthDive={1,3,5,7,9},
	KakashiPack={1,5,9}, KakashiEye={1,7,13,19},
} :: {[string]:{number}}
export type Spell = {id:string,name:string,line:string,hint:string,target:string,minRank:number,
	range:number,radius:number,mana:number,cd:number,duration:number}
D.Spells = {} :: {[string]:Spell}
D.Slots = {} :: {Spell}
D.Ids = {} :: {string}
D.Groups = {
	{name="Техники",ids={"KakashiRaikiri","KakashiEarthWall","KakashiWaterWall","KakashiClone","KakashiWolf","KakashiRaiden","KakashiKunai"}},
	{name="Шинджу",ids={"KakashiDive","KakashiEmerge"}},
	{name="Захват нинкэнами",ids={"KakashiNinken"}},
	{name="Паккун",ids={"KakashiPakkun"}},
	{name="Шаринган",ids={"KakashiSharingan","KakashiMangekyo"}},
	{name="Техники глаза",ids={"KakashiGenjutsu","KakashiKamui","KakashiRescue","KakashiShelter"}},
}
local function add(group:number,rank:number,id:string,name:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
	local spell:Spell={id=id,name=name,line=D.LearningOrder[group],minRank=rank,hint=hint,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration}
	D.Spells[id]=spell
	table.insert(D.Slots,spell)
	table.insert(D.Ids,id)
end
add(1,1,"KakashiRaikiri","Райкири","Self",0,0,100,50,14.2,"Зарядите правую руку. Скорость +10%. Следующий удар ЛКМ расходует заряд и парализует цель на 3 с.")
add(2,1,"KakashiEarthWall","Дорью Хэки","Point",700,0,20,60,5,"Выберите место для земляной стены. Закрывает проход и снижает урон техник по Какаши на 30%.")
add(1,2,"KakashiWaterWall","Стена воды","Point",700,300,120,60,5,"Поток воды изо рта поднимается стеной и защищает союзников рядом от 40% урона техник на 5 с.")
add(1,2,"KakashiClone","Молниевый клон","Self",0,200,120,65,20,"Оставляет сражающуюся копию и скрывает Какаши на 3 с. Удар по клону вызывает разряд.")
add(1,3,"KakashiWolf","Райкири-волк","Enemy",1800,150,200,60,1,"Сначала зарядите Райкири. Выберите врага. Волк преследует его зигзагом до 4 с и задевает противников на пути.")
add(1,4,"KakashiRaiden","Райден","Point",1000,100,170,60,3,"Зарядите Райкири и укажите направление. Какаши с клоном пробегают вперёд, натянув между руками молнию.")
add(1,1,"KakashiKunai","Кунай с молнией","Enemy",650,0,0,1,.25,"Бросьте заряженный кунай в выбранного врага. Расходует заряд Райкири.")
add(2,1,"KakashiDive","Шинджу","Self",0,120,120,60,6,"Скройтесь под землёй и двигайтесь под противника. Выйдите вручную или через 6 с.")
add(2,1,"KakashiEmerge","Выход из земли","Self",0,120,0,0,.3,"Появитесь под противником, удерживая его на месте на 1–3 с.")
add(3,1,"KakashiNinken","Захват нинкэнами","Enemy",700,0,70,60,6,"Псы прокладывают путь под землёй, удерживают врага и продолжают атаковать.")
add(3,1,"KakashiPakkun","Паккун","Self",0,500,70,60,10,"Вызовите Паккуна для разведки. Он следует за Какаши и отмечает ближайшего врага.")
add(4,1,"KakashiSharingan","Шаринган","Self",0,0,20,.5,0,"Глазные техники открывают левый глаз за 20 чакры. 10 чакры/с. При атаке шанс 18–27% переместиться к врагу и нанести дополнительный удар. Нажмите повторно, чтобы закрыть.")
add(4,2,"KakashiGenjutsu","Гендзюцу","Enemy",250,0,90,60,3,"Автоматически открывает Шаринган и усыпляет врага на 3 с. Атака будит жертву и наносит ещё 50 чистого урона.")
add(4,3,"KakashiMangekyo","Мангэкё","Self",0,0,20,.5,0,"Камуи открывает Мангэкё за 20 чакры. Расход 12 чакры/с. Даёт доступ к Камуи. Повторное нажатие закрывает глаз.")
add(4,3,"KakashiKamui","Камуи · атака","Point",2000,240,250,50,1.5,"Сфокусируйте левый Мангэкё на противнике или точке в пространстве. Через 1,5 с пространство стягивается к фокусу. Цель в центре переносится на 8 с в общее с Обито измерение Камуи.")
add(4,4,"KakashiRescue","Камуи · союзник","Ally",120,0,110,45,2,"Выберите союзника вблизи. Через 2 с союзник попадёт в общее измерение Камуи, а ещё через 8 с вернётся к Какаши.")
add(4,4,"KakashiShelter","Камуи · на себя","Self",0,0,110,45,2,"Стойте неподвижно 2 с, чтобы войти на 8 с в общее с Обито измерение. Внутри можно двигаться и сражаться. Общая перезарядка с защитой союзника.")
function D.eyeAction(rank:number):string
	return if rank>=D.Spells.KakashiMangekyo.minRank then "KakashiMangekyo" else "KakashiSharingan"
end
function D.directAction(slot:number,buried:boolean,eyeRank:number):string?
	if slot==2 then return if buried then "KakashiEmerge" else "KakashiDive" end
	if slot==3 then return "KakashiNinken" end
	if slot==4 then return "KakashiPakkun" end
	if slot==5 then return D.eyeAction(eyeRank) end
	return nil
end
function D.cost(s:Spell,rank:number,eye:boolean):number
	if (s.id=="KakashiSharingan" or s.id=="KakashiMangekyo") and eye then return 0 end
	if s.id=="KakashiDive" then return 130-10*math.clamp(rank,1,5) end
	if s.line=="KakashiPack" then return 60+10*math.clamp(rank,1,3) end
	return s.mana
end
function D.gate(id:string,eye:boolean,mangekyo:boolean,charged:boolean,buried:boolean,inKamui:boolean?):string?
	if inKamui and (id=="KakashiKamui" or id=="KakashiRescue" or id=="KakashiShelter") then return "Вы уже в измерении Камуи" end
	if buried then return if id=="KakashiEmerge" then nil else "Сначала выйдите из земли" end
	if id=="KakashiEmerge" then return "Сначала примените Шинджу" end
	if id=="KakashiGenjutsu" and not eye then return "Включите Шаринган" end
	if (id=="KakashiRescue" or id=="KakashiShelter" or id=="KakashiKamui") and not mangekyo then return "Включите Мангэкё" end
	if (id=="KakashiWolf" or id=="KakashiRaiden" or id=="KakashiKunai") and not charged then return "Зарядите Райкири" end
	if id=="KakashiRaikiri" and charged then return "Райкири уже заряжен" end
	return nil
end
function D.packRange(rank:number):number
	return 400+100*math.clamp(rank,1,3)
end
return table.freeze(D)
