--!strict
-- Udea + war3mapMisc.txt; native Warcraft coefficients where the map has no override.
-- A0ML (+1000 mana) belongs to the excluded Rinnegan awakening, not level growth.
local Base = require("./ProgressionConfig")
local Sasuke = require("../Abilities/SasukeDefinitions")
local Units = require("../Abilities/WorldUnits")
local Config = {
 Attributes = Sasuke.Hero, HealthPerStrength = 20,
 NativeMana = table.freeze({ ManaPerIntelligence = 15, RegenPerIntelligence = .05, BaseManaRegen = .01 }),
 DamagePerStrength = 0, ArmorPerAgility = .2,
 BaseStats = { WalkSpeed = Units.toStuds(275), AttackDamageMultiplier = 1, Defense = 0 },
 StartingLevel = Base.StartingLevel, MaxLevel = Base.MaxLevel,
 XPBase = Base.XPBase, XPPerLevel = Base.XPPerLevel,
 MaxGrant = Base.MaxGrant, MaxGold = Base.MaxGold, DefenseScale = Base.DefenseScale,
}
return table.freeze({
 Progression = table.freeze(Config),
 AttackSpeedPerAgility = .02,
 MaximumAttackSpeedMultiplier = 5,
 BaseHealthRegen = .25,
 HealthRegenPerStrength = .05,
})
