--!strict
-- FIX20.3 JASS 45268–45467 / 45781–45970 / 33119 / 36288–36426.
local R={
 CloneRange=2000,CloneMana=200,HelperExtraMana=800,HelperPrepare=1.3,HelperFlight=1,
 HelperStep=40,HelperFlightTick=.03,HelperDelay=.5,HelperTicks=87,HelperTick=.04,
 PairRange=500,PairPrepare=1.5,PairFlight=3.25,PairStep=35,PairTick=.03,PairContact=500,PairTicks=130,
 HeadCost=100,HeadBombCost=200,HeadWindow=.5,HeadDuration=2.5,HeadCooldown=52.5,
}
function R.helperReady(variant:string,phase:string,sage:boolean,kurama:boolean):boolean
 return not kurama and sage and phase=="Holding" and (variant=="Rasenshuriken" or variant=="RasenRenShuriken")
end
function R.helperDamage(strength:number):number return (450+4*strength)/R.HelperTicks end
function R.helperRadius(tick:number):number return 550+5*math.min(40,tick) end
function R.pairDamage(strength:number,empowered:boolean):number
 return (if empowered then 800+5*strength else 700+4*strength)/R.PairTicks
end
function R.pairRadius(tick:number):number return 687+10*tick end
function R.pairPush(tick:number):number
 local step=(tick-1)%26
 return if step<11 then 11-step elseif step<24 then step-24 else 13-(step-24)
end
function R.headBombReady(started:number,now:number,used:boolean):boolean
 return not used and now>=started and now<started+R.HeadWindow
end
return table.freeze(R)
