--!strict
-- U006, Naruto Legend 1.7a.
local Base=require("./ProgressionConfig")
local Units=require("../Abilities/WorldUnits")
return table.freeze({
	Attributes={Strength=17, StrengthGrowth=1.1, Agility=14, AgilityGrowth=.95, Intelligence=14, IntelligenceGrowth=1.45, BaseMana=300, BaseHealth=300, HealthPerStrength=20},
	NativeMana=table.freeze({ManaPerIntelligence=15,RegenPerIntelligence=.05,BaseManaRegen=.01}),
	HealthPerStrength=20, DamagePerStrength=0, ArmorPerAgility=.2,
	BaseStats={WalkSpeed=Units.toStuds(270),AttackDamageMultiplier=1,Defense=0},
	StartingLevel=Base.StartingLevel,MaxLevel=Base.MaxLevel,XPBase=Base.XPBase,XPPerLevel=Base.XPPerLevel,
	MaxGrant=Base.MaxGrant,MaxGold=Base.MaxGold,DefenseScale=Base.DefenseScale,
})
