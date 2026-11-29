--!strict
-- Hpal / N01H / N00E / Ewar and war3mapMisc.txt (Naruto Legend FIX20.3).
-- Native attribute coefficients apply only where the map has no override.
local Base = require("./ProgressionConfig")
local Naruto = require("../Abilities/NarutoDefinitions")
local Units = require("../Abilities/WorldUnits")
local Config = {
 Attributes = Naruto.Hero, HealthPerStrength = 20,
 NativeMana = table.freeze({ManaPerIntelligence=15,RegenPerIntelligence=.05,BaseManaRegen=.01}),
 DamagePerStrength = 0, ArmorPerAgility = .2,
 BaseStats = {WalkSpeed=Units.toStuds(270),AttackDamageMultiplier=1,Defense=-2},
 StartingLevel=Base.StartingLevel,MaxLevel=Base.MaxLevel,XPBase=Base.XPBase,XPPerLevel=Base.XPPerLevel,
 MaxGrant=Base.MaxGrant,MaxGold=Base.MaxGold,DefenseScale=1/.06,
}
return table.freeze({
 Progression=table.freeze(Config),AttackSpeedPerAgility=.02,MaximumAttackSpeedMultiplier=5,
 BaseHealthRegen=1,HealthRegenPerStrength=.05,
})
