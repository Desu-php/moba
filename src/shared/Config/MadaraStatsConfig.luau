--!strict
-- U012, Naruto Legend 1.7a FIX20.3.
local Base=require("./ProgressionConfig")
local Units=require("../Abilities/WorldUnits")
return table.freeze({
	Attributes={Strength=15, StrengthGrowth=1.3, Agility=16, AgilityGrowth=1.3, Intelligence=14, IntelligenceGrowth=.9, BaseMana=400, BaseHealth=300, HealthPerStrength=20},
	NativeMana=table.freeze({ManaPerIntelligence=15,RegenPerIntelligence=.05,BaseManaRegen=.01}),
	HealthPerStrength=20, DamagePerStrength=0, ArmorPerAgility=.2,
	BaseStats={WalkSpeed=Units.toStuds(275),AttackDamageMultiplier=1,Defense=0},
	StartingLevel=Base.StartingLevel,MaxLevel=Base.MaxLevel,XPBase=Base.XPBase,XPPerLevel=Base.XPPerLevel,
	MaxGrant=Base.MaxGrant,MaxGold=Base.MaxGold,DefenseScale=Base.DefenseScale,
})
