--!strict
local Config = require("../src/shared/Config/SasukeStatsConfig")
local Items = require("../src/shared/Config/ItemConfig")
local Rules = require("../src/shared/Game/ProgressionRules").configure(Config.Progression, Items.Items)
local Resource = require("../src/shared/Abilities/NarutoResources")
local Resources = Resource.configure(Config.Progression.Attributes, Config.Progression.NativeMana)
local Attacks = require("../src/shared/Combat/BasicAttackRules")
local Combat = require("../src/shared/Config/CombatConfig")
local checks=0
local function check(value:boolean,name:string) assert(value,name);checks+=1 end
local function near(a:number,b:number):boolean return math.abs(a-b)<1e-8 end
-- Udea source snapshots; no equipment, no Rinnegan/A0ML, no form layers.
local cases={
 {1,15,16,14,600,510}, {2,15,17,15,600,525},
 {6,19,23,20,680,600}, {11,24,30,26,780,690},
 {19,31,41,35,920,825}, {25,36,49,42,1020,930}, {30,41,56,48,1120,1020},
}
local p=Rules.new()
for _,c in cases do
 p.Level=c[1]
 local s=Rules.stats(p);local r=Resources.values(p.Level,0)
 check(s.Strength==c[2] and s.Agility==c[3] and s.Intelligence==c[4],"integer source attributes level "..p.Level)
 check(s.MaxHealth==c[5] and s.MaxMana==c[6],"HP/MP source totals level "..p.Level)
 check(s.MaxMana==r.maxMana and s.ManaRegen==r.regen,"HUD and cast pool agree")
 check(near(s.Defense,.2*c[3]) and near(s.WalkSpeed,275/16),"source armor and movement")
 check(s.AttackDamageMultiplier==1,"strength never increases Sasuke attack multiplier")
 check(near(s.ManaRegen,.01+.05*c[4]),"mana regen uses effective intelligence")
 check(near(Attacks.speed(Combat.Profiles.Sasuke,c[3]),1+.02*c[3]),"source attack speed")
end
local maximum=0
for level=1,30 do
 p.Level=level;local s=Rules.stats(p);local r=Resources.values(level,0)
 check(s.MaxMana>=maximum and s.MaxMana==r.maxMana and s.MaxMana%15==0,"every level keeps integer mana and both ledgers agree")
 maximum=s.MaxMana
end
p.Level=30
local s=Rules.stats(p)
check(Rules.stats(p,1).MaxHealth==s.MaxHealth+20,"temporary strength bonus uses source HP coefficient")
check(near(Config.BaseHealthRegen+Config.HealthRegenPerStrength*s.Strength,2.3),"source health regen at 30")
check(near(Combat.Profiles.Sasuke.AttackCooldown/Attacks.speed(Combat.Profiles.Sasuke,s.Agility),2/2.12),"level30 interval")
check(near(Combat.Profiles.SasukeSusanoo.AttackCooldown/Attacks.speed(Combat.Profiles.SasukeSusanoo,s.Agility),3/2.12),"Susanoo uses the same agility coefficient")
p.Owned.GuardianArmor=true
check(Rules.stats(p).MaxHealth==1120+(Items.Items.GuardianArmor.HealthBonus or 0),"equipment retained once")
check(Rules.stats(p).MaxHealth==Rules.stats(p).MaxHealth,"recalculation idempotent")
check(require("../src/shared/Config/AttributeConfig").HealthPerStrength==22,"other hero policy retained")
print("ALL PASS: "..checks.." Sasuke source stat checks")
