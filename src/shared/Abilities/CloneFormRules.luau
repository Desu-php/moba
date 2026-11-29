--!strict
-- Native unit identity + Clones_Handler / Rasen_attack_klon, FIX20.3.
local R={}
local Stats=require("../Config/NarutoStatsConfig")
export type Profile={form:string,rawtype:string,speed:number,cooldown:number,attack:number,armor:number,range:number}
function R.profile(sage:boolean,kcmRank:number,kurama:boolean):Profile
 if kurama then return {form="Kurama",rawtype="Ewar",speed=375,cooldown=2,attack=100,armor=20,range=150} end
 if kcmRank>=2 then return {form="KCM",rawtype="N00E",speed=370,cooldown=1.8,attack=60,armor=10,range=0} end
 if kcmRank==1 then return {form="KCM",rawtype="N01H",speed=320,cooldown=1.8,attack=35,armor=5,range=0} end
 return {form=if sage then "Sage" else "Normal",rawtype="Hpal",speed=270,cooldown=2,attack=10,armor=0,range=50}
end
-- B00L copies a large Rasengan even when the owner's charge is a shuriken.
-- Book-only states have removed both markers and grant no clone payload.
function R.payload(marker:boolean,variant:string,age:number?):string?
 if not marker then return nil end
 if variant=="Rasengan" then return "Rasengan" end
 if variant=="KcmRasenganBook" and age and age>=0 and age<1 then return "Odama" end
 if variant=="Odama" or variant=="Rasenshuriken" or variant=="RasenRenShuriken" or variant=="PlanetaryRasengan" then return "Odama" end
 return nil
end
function R.interval(base:number,agility:number):number return base/math.clamp(1+math.floor(agility)*Stats.AttackSpeedPerAgility,.2,Stats.MaximumAttackSpeedMultiplier) end
return table.freeze(R)
