--!strict
-- A011 / Trig_Bidjudama: ordinary Ewar branch, Warcraft distances.
local R={Mana=300,Cooldown=100,Charge=2.02,Tick=.02,Range=2500,Spawn=200,Step=40,Contact=500,Radius=1000}
export type Flight={remaining:number,stop:number,steps:number}
function R.new():Flight return {remaining=2500,stop=59,steps=0} end
-- Test collision at the old projectile position, then advance. First contact
-- replaces the remaining distance; later contacts never restart the fuse.
function R.step(f:Flight,contact:boolean):boolean
 if f.remaining<=f.stop then return true end
 f.remaining-=40;f.steps+=1
 if contact and f.stop>10 then f.remaining=f.stop+360;f.stop=0 end
 return false
end
function R.damage(maxHealth:number):number return 200+maxHealth/10 end
return table.freeze(R)
