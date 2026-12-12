--!strict
-- U005, Naruto Legend 1.7a. Distances in Warcraft units.
local D = {}
D.GroupKeys={"One","Two","Three","Four","Five","Six","Seven"}
D.ActionKeys={}
D.Groups={
 {name="Сенпу",ids={"GuySenpu"}}, {name="Нунчаки",ids={"GuyNunchaku"}},
 {name="Нингаме",ids={"GuyNingame"}}, {name="Врата",ids={"GuyGate"}},
 {name="Лотос",ids={"GuyOmote","GuyUra","GuyAsa","GuySekizo"}},
 {name="Тигр",ids={"GuyTiger","GuyNight"}}, {name="Прыжок",ids={"GuyJump"}},
}
D.Gates={"Начала","Покоя","Жизни","Боли","Предела","Вида","Потрясения","Смерти"}
D.Seconds={30,29,28,27,26,25,24,32}
D.Senpu=table.freeze({damagePerRank=40,strengthScale=2.5,slowPercent=35,slowSeconds=2})
D.Ningame=table.freeze({attackInterval=1.6,reflect=.7,shellSeconds=5,shellCooldown=30,shellArmor=150,shellRegen=120,shellMagic=.8})
function D.turtleArmor(adult:boolean,shell:boolean):number
 return (if adult then 20 else 10)+5+(if shell then D.Ningame.shellArmor else 0)
end
D.Barrage=table.freeze({hits=14,interval=.1})
D.Tiger=table.freeze({launch=.44,flight=.61,travelRadius=350,startRadius=400,growth=200,seconds=5,core=500})
function D.tigerRadius(elapsed:number):number
 return D.Tiger.startRadius+D.Tiger.growth*math.clamp(elapsed,0,D.Tiger.seconds)
end
function D.passive(roll:number,taijutsu:number,nunchaku:number):string?
 if roll<=taijutsu*5 then return "Taijutsu" end
 if nunchaku>0 and roll<=18+2*nunchaku then return "Flurry" end
 return nil
end
D.Ids={} :: {string}
D.Spells={} :: {[string]:any}
local function add(id:string,name:string,line:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string)
 D.Spells[id]={id=id,name=name,line=line,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
 table.insert(D.Ids,id)
end
add("GuySenpu","Горики Сенпу","GuySenpu","Point",750,230,0,30,1,
 string.format("Прыжок с разворота. Отбрасывает врагов и замедляет на %d%% на %d с. Обычные удары могут нанести дополнительный чистый урон тайдзюцу.",D.Senpu.slowPercent,D.Senpu.slowSeconds))
add("GuyNunchaku","Нунчаки","GuyNunchaku","Self",0,0,0,70,.35,"На 15–20 с усиливает атаки на 10–30%. При попадании есть шанс ускорить серию на 2 с.")
add("GuyNingame","Нингаме","GuyNingame","Self",0,0,50,60,.65,"Возвращает 70% полученного урона ближних атак. Лечится в панцире 5 с. С VI ранга плюёт патокой, замедляя на 40% и давая 30% промаха на 6 с.")
add("GuyGate","Восемь врат","GuyGate","Self",0,0,0,120,.6,"Повторяйте 4 для следующих врат. III лечат, V восстанавливают чакру, VI отбрасывают врагов. VIII полностью лечат. При закрытии VIII оглушение на 1 с и потеря 64% здоровья за 9 с.")
add("GuyOmote","Омоте Ренге","GuyGate","Enemy",400,0,0,80,1.55,"Подбросить врага и врезать в землю. Оба получают чистый урон.")
add("GuyUra","Ура Ренге","GuyGate","Enemy",500,0,150,80,2.2,"Серия ударов в воздухе. В конце оба получают урон и замедляются на 40% на 6 с.")
add("GuyAsa","Асакуджаку","GuyGate","Enemy",100,350,150,80,1.8,"Утренний павлин. 14 огненных ударов за 1,4 с в упор с отдачей.")
add("GuyTiger","Хирудора","GuyGate","Point",1700,D.tigerRadius(D.Tiger.seconds),200,100,1.15,"Полуденный тигр. Волна бьёт на пути и расширяется 5 с. Каждая цель получает урон один раз. В центре замедляет на 40% на 11 с.")
add("GuySekizo","Секизо","GuyGate","Enemy",450,200,0,.1,.75,"До 5 ударов за VIII врата. Каждый стоит 10% здоровья и оглушает на 1,5 с. Пять подряд по одной цели дают ей дополнительный урон и замедление на 90% на 5 с.")
add("GuyNight","Ночной Гай","GuyGate","Enemy",1500,500,0,100,2.55,"Две секунды на подготовку, затем удар огненного дракона. Отбрасывает врагов и отнимает 30% максимального здоровья Гая.")
add("GuySix","Сразу VI","GuyGate","Self",0,400,0,120,.6,"С уровня 25 открыть сразу шестые врата, восстановить 25% здоровья и всю чакру. Общая перезарядка с первыми вратами.")
add("GuyJump","Шаги","GuyGate","Point",1000,0,0,.45,.32,"Прыгнуть в указанную точку на восьмых вратах.")
function D.action(index:number,gate:number):string?
 if index==5 then
  if gate==0 then return "GuySix" end
  if gate==7 then return nil end
  return if gate==8 then "GuySekizo" elseif gate==6 then "GuyAsa" elseif gate>=3 then "GuyUra" else "GuyOmote"
 end
 if index==6 then return if gate==8 then "GuyNight" elseif gate==7 then "GuyTiger" else nil end
 if index==7 and gate~=8 then return nil end
 return D.Groups[index].ids[1]
end
function D.available(id:string,gate:number,rank:number,steps:number):boolean
 if id=="GuySix" then return gate==0 and rank>=8 end
 if id=="GuyGate" then return gate<rank and gate<8 end
 if id=="GuySekizo" and steps>=5 then return false end
 for index in D.Groups do if D.action(index,gate)==id then return true end end
 return false
end
function D.range(id:string,rank:number):number
 if id=="GuySenpu" then return ({400,500,600,750})[math.clamp(rank,1,4)] end
 return D.Spells[id].range
end
function D.cost(id:string,rank:number):number
 if id=="GuyNingame" then return if rank>=9 then 300 elseif rank>=5 then 150 else 50 end
 return D.Spells[id].mana
end
function D.damage(id:string,strength:number,rank:number,step:number):(number,number)
 if id=="GuySenpu" then return math.floor(D.Senpu.damagePerRank*rank+D.Senpu.strengthScale*strength),0 end
 if id=="GuyOmote" then return 150+1.5*strength,75+.6*strength end
 if id=="GuyUra" then return 190+1.5*strength,110+1.1*strength end
 if id=="GuyAsa" then return 15+.08*strength,150+1.1*strength end
 if id=="GuyTiger" then return 450+2.2*strength,0 end
 if id=="GuyNight" then return 525+4*strength,0 end
 if id=="GuySekizo" then return 113+.75*strength+(if step==5 then 75+.8*strength else 0),0 end
 return 0,0
end
return table.freeze(D)
