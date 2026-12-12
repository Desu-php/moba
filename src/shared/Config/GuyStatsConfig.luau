--!strict
-- U005, Naruto Legend 1.7a.
local Base=require("./ProgressionConfig")
local Units=require("../Abilities/WorldUnits")
return table.freeze({
	Attributes={Strength=17, StrengthGrowth=1.5, Agility=15, AgilityGrowth=1.2, Intelligence=13, IntelligenceGrowth=.8, BaseMana=300, BaseHealth=300, HealthPerStrength=20},
	NativeMana=table.freeze({ManaPerIntelligence=15,RegenPerIntelligence=.05,BaseManaRegen=.01}),
	HealthPerStrength=20, DamagePerStrength=0, ArmorPerAgility=.2,
	BaseStats={WalkSpeed=Units.toStuds(275),AttackDamageMultiplier=1,Defense=0},
	StartingLevel=Base.StartingLevel,MaxLevel=Base.MaxLevel,XPBase=Base.XPBase,XPPerLevel=Base.XPPerLevel,
	MaxGrant=Base.MaxGrant,MaxGold=Base.MaxGold,DefenseScale=Base.DefenseScale,
})
