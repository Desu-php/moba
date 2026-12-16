--!strict
-- U006. Range and area are in Warcraft units.
local D={}
D.GroupKeys={"One","Two","Three","Four","Five","Six"}
D.ActionKeys={}
D.Groups={} :: {{name:string,ids:{string}}}
D.Ids={} :: {string}
D.Spells={} :: {[string]:any}
local function add(id:string,name:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string,line:string?)
 D.Spells[id]={id=id,name=name,line=line or id,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
 table.insert(D.Ids,id)
 if id~="ZabuzaVanish" then table.insert(D.Groups,{name=name,ids={id}}) end
end
add("ZabuzaClones","Мизу Буншин","Self",0,0,50,20,.55,"1–5 водяных клонов на 10 с. У каждого 10% здоровья и 30% атаки. Кубикирибочо пассивно наносит соседним врагам 55–85% урона обычного удара.")
add("ZabuzaPrison","Водяная тюрьма","Enemy",100,0,30,30,3,"Удерживай противника в сфере 3–5 с, нанося 25–110 урона в секунду. Оглушение и разрыв дистанции прерывают захват.")
add("ZabuzaMist","Скрытый туман","Self",0,1000,0,35,.56,"Туман следует за тобой 20–40 с. Даёт 30% уклонения. Враги теряют 15% скорости движения и 30% скорости атаки. Пока действует туман, нажми 3 ещё раз, чтобы исчезнуть.")
add("ZabuzaVanish","Исчезнуть","Self",0,0,70,15,.25,"Скрывает до 20 с в тумане. Удар из засады получает бонус от силы и ранга меча. По цели ниже 20% здоровья ещё 600 урона. Техника снимает невидимость.","ZabuzaMist")
add("ZabuzaDragon","Суйрьюдан","Point",1025,350,180,40,2,"После 2 с печатей водяной дракон наносит 160–400 + 2 × сила и замедляет на 50% на 4 с. На воде ещё 100 + сила. На воде рядом с тобой враги теряют 55% скорости и 75% скорости атаки.")
add("ZabuzaWave","Дайбакуфу","Point",1000,400,250,120,.9,"Через 0,9 с гигантский водоворот увлекает врагов по направлению волны. До 300–400 + 3 × сила за полный проход.","ZabuzaDragon")
add("ZabuzaDemon","Чакра демона","Self",0,0,0,60,.58,"На 20 с даёт 30 силы, 40% скорости атаки и 20% шанса нанести критический удар ×2,2.")
function D.action(index:number,mist:boolean):string?
 local group=D.Groups[index]
 if not group then return nil end
 local id=group.ids[1]
 return if id=="ZabuzaMist" and mist then "ZabuzaVanish" else id
end
D.Cleave={.55,.62,.69,.76,.85}
D.PrisonDps={25,45,65,85,110}
function D.cost(id:string,r:number):number
 if id=="ZabuzaPrison" then return 20+10*r end
 if id=="ZabuzaClones" then return 20+30*r end
 return D.Spells[id].mana
end
function D.cooldown(id:string,r:number):number
 return if id=="ZabuzaMist" then 30+5*r else D.Spells[id].cd
end
function D.dragon(rank:number,str:number,water:boolean):number
 return 100+60*rank+2*str+(if water then 100+str else 0)
end
function D.wave(rank:number,str:number):number return 150+50*rank+3*str end
function D.ambush(mist:number,sword:number,str:number,fraction:number):number
 return 30*mist+(.5*mist+.4*sword)*str+(if fraction<.2 then 600 else 0)
end
return table.freeze(D)
