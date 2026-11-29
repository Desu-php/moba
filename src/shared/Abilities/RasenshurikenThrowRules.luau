--!strict
local R={Speed=93.75,Range=125,Windup=.2,Cooldown=30,FlightInterval=.03,Step=45,SpawnOffset=150,ContactRadius=180,LegDuration=1,Duration=3.5,ImpactDelay=.5,Interval=.04,Radius=300,MaxRadius=500}
function R.allowed(rank:number,sage:boolean,variant:string,phase:string,now:number,ready:number,expires:number):boolean
 return rank>=3 and sage and (variant=="Rasenshuriken" or variant=="RasenRenShuriken") and phase=="Holding" and now>=ready and now<expires
end
-- Fixed JASS timer phase per cast: 33 outbound ticks, 33 return ticks.
-- Collision queries the OLD position against the chosen unit, not all path occupants.
function R.offset(tick:number,returns:boolean):number
 local outbound=math.min(tick,33)
 local inbound=if returns then math.clamp(tick-33,0,33) else 0
 return R.SpawnOffset+R.Step*(outbound-inbound)
end
function R.angle(x:number,z:number):number
 local degrees=math.deg(math.atan2(z,x))
 return math.rad(if degrees>=0 then math.floor(degrees) else math.ceil(degrees))
end
function R.finite(x:number):boolean return x==x and math.abs(x)<1e7 end
-- war3map.j: A013 sets scale120/radius300; shared trigger increments scale2/radius5
-- BEFORE enumeration, until scale200 (40 ticks). All radii here are Warcraft units.
function R.radiusForTick(tick:number):number return 300+5*math.clamp(tick,0,40) end
function R.radius(elapsed:number):number
 if elapsed<0 or elapsed>=R.Duration then return 0 end
 return R.radiusForTick(math.floor((elapsed+1e-5)/R.Interval)+1)
end
function R.pulse(strength:number):number return math.floor((600+4*math.floor(strength))/87) end
return table.freeze(R)
