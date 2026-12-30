--!strict
local A = {
 Duration=600, Final=60, CooldownScale=.5, Rest=7, SpawnShield=2, PickupTime=12, Warning=5,
 Scrolls={"Огонь","Ветер","Исцеление","Молния","Защита","Обновление"},
 HealScroll=3, RefreshScroll=6,
 Titles={[2]="Чунин",[3]="Джонин",[5]="Анбу",[7]="Каге",[10]="Легендарный шиноби",[15]="Бог шиноби"},
 Combos={"","Double Kill","Triple Kill","Quadra Kill","Penta Kill","Massacre"},
}
-- Recast windows, channel times and autonomous attacks use their own clocks.
function A.cooldown(model:any,seconds:number):number
 if model:GetAttribute("Arena")~=true then return seconds end
 local haste=if seconds>=1 then model:GetAttribute("ItemHaste") or 0 else 0
 return seconds*A.CooldownScale*(1-math.clamp(haste,0,35)*.01)
end
function A.deadline(model:any,now:number,finish:number):number
 return if model:GetAttribute("Arena")==true then now+A.cooldown(model,finish-now) else finish
end
function A.radius(count:number):number
 return if count<=3 then 70 elseif count<=6 then 100 else 130
end
function A.zone(radius:number,left:number):number
 return radius*(.7+.3*math.clamp(left/A.Final,0,1))
end
-- The shared Kamui room has no safe area. A forced transfer never makes
-- the victim pay for an opponent's cast. Phase still uses the field position.
function A.outside(model:any,left:number,distance:number,zone:number):boolean
 if left<=0 or left>A.Final then return false end
 if model:GetAttribute("ObitoRealm") or model:GetAttribute("KakashiDimension") then
  return model:GetAttribute("ObitoDimension")==true or model:GetAttribute("ArenaSelfKamui")==true
 end
 return distance>zone
end
function A.respawn(left:number):number
 return if left<=A.Final then 2 else 4
end
function A.interval(left:number):number
 return if left<=180 then 25 else 40
end
function A.regen(inCombat:boolean,protected:boolean):number
 return if protected then 0 elseif inCombat then .04 else .15
end
function A.stun(n:number):number
 return ({1,.6,.3})[n] or 0
end
function A.better(a:any,b:any):boolean
 if a.k~=b.k then return a.k>b.k end
 if a.d~=b.d then return a.d<b.d end
 return a.damage>b.damage
end
function A.rank(rows:{any}):number?
 table.sort(rows,function(a,b)
  if A.better(a,b) then return true end
  if A.better(b,a) then return false end
  return (a.id :: number)<(b.id :: number)
 end)
 if #rows<2 or not A.better(rows[1],rows[2]) then return nil end
 return rows[1].id
end
function A.hunted(rows:{any}):number?
 return if #rows>=2 and rows[1].k-rows[2].k>=3 then rows[1].id else nil
end
function A.kill(row:any,now:number)
 row.k+=1
 row.streak+=1
 row.best=math.max(row.best,row.streak)
 row.combo=if now-row.last<=6 then row.combo+1 else 1
 row.last=now
end
function A.team(id:number):string return "Arena_"..id end
function A.badge(streak:number,hunted:boolean,shielded:boolean):string
 if shielded then return "◇  ЩИТ" end
 local rank=0
 for threshold in A.Titles do
  if threshold<=streak and threshold>rank then rank=threshold end
 end
 local title=if rank>0 then A.Titles[rank].." ×"..streak else ""
 if hunted then return if title=="" then "◆  ЛИДЕР" else "◆ "..title end
 return title
end
function A.active(model:any,kind:number,now:number):boolean
 return model:GetAttribute("ArenaBuff")==kind and (model:GetAttribute("ArenaBuffUntil") or 0)>now
end
function A.protected(model:any,now:number?):boolean
 return (model:GetAttribute("SusanooForm") or 0)>0 or (model:GetAttribute("ItachiForm") or 0)>0
  or (model:GetAttribute("MadaraForm") or 0)>0 or model:GetAttribute("ObitoPhase")==true
  or (model:GetAttribute("KyuinUntil") or 0)>(now or workspace:GetServerTimeNow())
end
return table.freeze(A)
