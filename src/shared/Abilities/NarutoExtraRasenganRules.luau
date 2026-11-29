--!strict
-- Naruto Legend: A0NJ, Esc's A013 enlargement, ACf3. WC distances stay explicit.
local R={
 Mini={Cost=120,Cooldown=60,Range=2000,Preparation=.5,Speed=750,Step=.04,Contact=100,Radius=300,Duration=2,Interval=.1,Slow=.4,SlowLinger=3},
 Aim={Cost=0,Cooldown=10,Range=600,Stun=3.5,Duration=.7,Step=.03,Push=18},
 EnlargeCost=200,
}
-- Server timestamps are Unix-sized (>1e9); finiteness must not impose a world-coordinate bound.
function R.finite(n:number):boolean return n==n and math.abs(n)<math.huge end
function R.isAbility(id:string):boolean return id=="MiniRasenshuriken" or id=="RasenshurikenEnlarge" or id=="PlanetaryRasenganAim" end
function R.allowed(id:string,variant:string,phase:string,now:number,ready:number,expires:number,kcm:number,upgraded:boolean):boolean
 if not R.finite(now) or phase~="Holding" or now<ready or now>=expires then return false end
 if id=="RasenshurikenEnlarge" then return variant=="Rasenshuriken" and not upgraded end
 if kcm~=1 and kcm~=2 then return false end
 if id=="MiniRasenshuriken" then return variant=="Rasengan" or variant=="KcmRasenganBook" or variant=="PlanetaryRasengan" end
 return id=="PlanetaryRasenganAim" and variant=="PlanetaryRasengan"
end
function R.upgradeBase(sageReady:boolean):number return if sageReady then 600 else 520 end
function R.selfDamage(base:number,strength:number):number return 30*math.floor((base+4*math.floor(strength))/87) end
function R.miniPulse(strength:number):number return (200+2*math.floor(strength))*R.Mini.Interval/R.Mini.Duration end
function R.aimDamage(strength:number):number return 350+4*math.floor(strength) end
function R.travelSteps():number return math.ceil(R.Mini.Range/(R.Mini.Speed*R.Mini.Step)) end
return table.freeze(R)
