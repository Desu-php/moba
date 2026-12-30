--!strict
local Identity = require("../Game/CloneIdentity")
-- Oshd / Naruto Legend 1.7a. Distances are Warcraft units.
local studs=require("./WorldUnits").toStuds
local D = {}
D.Palms=table.freeze({pulses=16,interval=.14})
-- gg_rct_128 is axis aligned. Use its half-extents for both the field and the outline.
D.Field=table.freeze({halfX=studs(352),halfZ=studs(336),step=studs(100),push=studs(30),interval=.3})
function D.inField(x:number,z:number):boolean
 return math.abs(x)<=D.Field.halfX and math.abs(z)<=D.Field.halfZ
end
function D.fieldDamage(agi:number):number
 return 10+.5*agi
end
function D.fieldBurn(int:number):number
 -- B029 subtracts INT * .23, then adds 20 to the victim in the original trigger.
 return .23*int-20
end
D.GroupKeys={"One","Two","Three","Four","Five","Six","Seven"}
D.ActionKeys={}
D.Groups={} :: {{name:string,ids:{string}}}
D.Ids={} :: {string}
D.Spells={} :: {[string]:any}
local function add(id:string,name:string,target:string,range:number,radius:number,mana:number,cd:number,duration:number,hint:string,line:string?)
 D.Spells[id]={id=id,name=name,line=line or id,target=target,range=range,radius=radius,mana=mana,cd=cd,duration=duration,hint=hint}
 table.insert(D.Ids,id)
 if id~="NejiSight" then table.insert(D.Groups,{name=name,ids={id}}) end
end
add("NejiSpin","Кайтен","Self",0,300,5,13,50,"Блокирует урон и непрерывно отталкивает и ранит врагов вокруг. Расход — 7 + 1% запаса чакры каждые 0,25 с. Ещё раз 1 — остановить.")
-- A0G0 / kayten2. Distances stay in map units until the point of use.
D.Spin=table.freeze({tick=.04,push=2,drain=.25,breakDistance=10})
function D.spinRadius(elapsed:number):number
 return math.clamp(200+10*elapsed/D.Spin.tick,200,D.Spells.NejiSpin.radius)
end
function D.spinDamage(rank:number,agi:number):number
 return (15+10*rank+agi)*D.Spin.tick
end
-- Accelerate into the spin, then keep the original 300 ms cadence.
function D.spinTurns(elapsed:number):number
 local t=math.max(0,elapsed)
 return (if t<.16 then t*t/.32 else t-.08)/.30
end
add("NejiPalm","Хакке Кушо","Point",300,200,75,25,.45,"Удар ладонью в выбранном направлении. Волна отбрасывает и оглушает на 1,5 с. Бьякуган сжигает чакру. На V ранге доступен Хасангеки.")
add("NejiEye","Бьякуган","Self",0,0,10,.5,.24,"Видит врагов в кустах и за стенами. Джукен даёт 18–27% шанса нанести 1,5 × ловкость и сжечь чакру. 10 чакры/с. Колесо вверх — вдаль на 5–8 с, вниз — вокруг.")
add("Neji64","64 ладони","Enemy",96,0,120,80,2.2,"Сразу захватывает противника и наносит 16 серий по 4 касания. Бьякуган сжигает чакру. После серии цель оглушена на 3 с и ещё 3 с не может применять техники.")
add("NejiBurst","Джукенпо","Self",0,240,150,50,.7,"Блокирует урон на 0,7 с. Расширяющаяся волна чакры отбрасывает врагов вокруг Неджи.")
add("Neji128","128 ладоней","Self",0,0,120,60,8,"На 8 с создаёт неподвижное поле. Каждые 0,3 с бьёт одного случайного врага и отталкивает от центра. Без целей возвращается в центр. Уклоняется от физических атак и получает на 80% меньше урона от техник.")
add("NejiTwin","Хасангеки","Self",0,300,175,25,.45,"Усиленный двойной удар прямо перед собой. Отбрасывает по широкой дуге и оглушает на 0,9 с. Общий откат с Кушо.","NejiPalm")
add("NejiSight","Режим обзора","Self",0,0,0,.3,0,"Круговой обзор или дальний взгляд на 5–8 с.","NejiEye")
function D.switchSight(wheel:number,forward:boolean):boolean
 return (wheel>0 and not forward) or (wheel<0 and forward)
end
function D.cost(id:string,rank:number,active:boolean):number
 if id=="NejiEye" then return if active then 0 else 10*rank end
 if id=="NejiBurst" then return 200-50*rank end
 if id=="NejiSpin" and active then return 0 end
 return D.Spells[id].mana
end
function D.cooldown(id:string,rank:number):number
 if id=="NejiSpin" then return 15-2*rank end
 if id=="Neji64" then return 90-10*rank end
 if id=="NejiBurst" then return 60-10*rank end
 return D.Spells[id].cd
end
function D.key(id:string):string
 return if id=="NejiTwin" then "NejiPalm" else id
end
function D.pulse64(rank:number,agi:number,int:number):(number,number)
 return .24*rank*agi,5+5*rank+int*rank/16
end
-- The shared catalog runs in CLI tests too. Only two model operations are used.
type Observer = {GetAttribute:(any,string)->any, GetPivot:(any)->any}
function D.sees(viewer:Observer?,target:Observer):boolean
 if not viewer or not viewer:GetAttribute("NejiEye") or Identity.targetKind(target)~="Hero"
  or viewer:GetAttribute("ObitoRealm")~=target:GetAttribute("ObitoRealm") or target:GetAttribute("ObitoPhase") then return false end
 local rank=(viewer:GetAttribute("NejiEyeRank") or 0) :: number
 local frame=viewer:GetPivot()
 local delta=target:GetPivot().Position-frame.Position
 if viewer:GetAttribute("NejiForward") then
  return delta.Magnitude<=(1000+1000*rank)/16 and frame.LookVector:Dot(delta)>=delta.Magnitude*.8
 end
 return delta.Magnitude<=(1700+100*rank)/16
end
return table.freeze(D)
