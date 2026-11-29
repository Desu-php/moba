--!strict
local Config=require("../src/shared/Config/NarutoStatsConfig")
local Rules=require("../src/shared/Game/ProgressionRules").configure(Config.Progression,{})
local Resource=require("../src/shared/Abilities/NarutoResources").configure(Config.Progression.Attributes,Config.Progression.NativeMana)
local Combat=require("../src/shared/Config/CombatConfig")
local Basic=require("../src/shared/Combat/BasicAttackRules")
local Armor=require("../src/shared/Combat/WarcraftArmor")
local Sage=require("../src/shared/Abilities/SageState")
local Kcm=require("../src/shared/Abilities/NarutoKcmGameplay")
local Kurama=require("../src/shared/Abilities/NarutoKuramaState")
local Clone=require("../src/shared/Abilities/CloneFormRules")
local count=0
local function check(ok:boolean,label:string) assert(ok,label);count+=1 end
local function near(a:number,b:number):boolean return math.abs(a-b)<1e-8 end
local p=Rules.new()
for level=1,30 do
 p.Level=level;local s=Rules.stats(p);local pool=Resource.values(level,0)
 local str=math.floor((160+14*(level-1))/10);local agi=math.floor((150+11*(level-1))/10)
 check(s.Strength==str and s.Agility==agi and s.Intelligence==13+level,"attributes "..level)
 check(s.MaxHealth==300+20*str and s.MaxMana==1300+15*(13+level),"capacity "..level)
 check(pool.maxMana==s.MaxMana and pool.regen==s.ManaRegen,"pool agrees with HUD "..level)
 check(near(s.Defense,-2+.2*agi) and s.AttackDamageMultiplier==1,"armor and primary attribute policy")
 check(near(Clone.interval(2,agi),2/Basic.speed(Combat.Profiles.OrangeNinja,agi)),"clone and hero source cadence")
end
local s=Rules.stats(p)
check(s.MaxHealth==1420 and s.MaxMana==1945 and s.Strength==56 and s.Agility==46 and s.Intelligence==43,"level30 source snapshot")
check(near(Config.BaseHealthRegen+Config.HealthRegenPerStrength*s.Strength,3.8) and near(s.ManaRegen,2.16),"normal regeneration")
local cases={
 {Sage.modifier(1),1570,10.2,78,82,375,2},
 {Sage.modifier(2),1620,14.2,98,102,375,2},
 {Sage.modifier(3),1720,22.2,118,122,375,2},
 {Kcm.modifier(1),1420,12.2,93,97,320,1.8},
 {Kcm.modifier(2),1420,17.2,118,122,370,1.8},
 {Kurama.modifier(),3920,27.2,158,162,375,2},
}
for _,c in cases do
 local m=c[1] :: any;assert(m)
 check(s.MaxHealth+m.health==c[2] and near(s.Defense+m.armor,c[3] :: number),"form HP/armor")
 check(10+s.Strength+m.attack+2==c[4] and 10+s.Strength+m.attack+6==c[5],"form weapon range")
 check(near(s.WalkSpeed+m.speedWarcraft/16,(c[6] :: number)/16),"form movement")
end
check(Combat.Profiles.NarutoKcm.AttackCooldown==1.8 and near(1.8/Basic.speed(Combat.Profiles.NarutoKcm,46),.9375),"KCM faster native attack interval")
check(Basic.roll(2,3,function(lo,_hi)return lo end)==2 and Basic.roll(2,3,function(_lo,hi)return hi end)==6,"two independent d3 bounds")
check(Basic.roll(0,0,function()error("no dice requested")end)==0,"other heroes unchanged")
check(near(Armor.mitigate(100,7.2),100/1.432) and near(Armor.mitigate(100,-2),100*(2-.94^2)),"native positive and negative armor")
check(not Sage.Policy.ArmorProvisional and not Sage.Policy.Rank3HealthProvisional,"native ability inheritance resolved")
check(Rules.stats(p,1).MaxHealth==1440,"temporary strength +20 HP")
print("ALL PASS: "..count.." Naruto source stat checks")
