--!strict
local Naruto = require("../Abilities/NarutoDefinitions")
local Attributes = require("./AttributeConfig")
-- Preserve the lane and jungle budgets at 0/6/12/18/24 minutes. The
-- ranged unit carries rounding differences for the three identical melee.
local stages = {
 { Melee = { XP = 75, Gold = 20 }, Ranged = { XP = 100, Gold = 25 } },
 { Melee = { XP = 92, Gold = 25 }, Ranged = { XP = 124, Gold = 30 } },
 { Melee = { XP = 115, Gold = 30 }, Ranged = { XP = 155, Gold = 40 } },
 { Melee = { XP = 133, Gold = 35 }, Ranged = { XP = 176, Gold = 45 } },
 { Melee = { XP = 150, Gold = 40 }, Ranged = { XP = 200, Gold = 50 } },
}
local function laneRewards(elapsed: number): {[string]: {XP: number, Gold: number}}
 return stages[math.clamp(math.floor(elapsed / 360) + 1, 1, #stages)]
end
return table.freeze({
 Attributes = Naruto.Hero, HealthPerStrength = Attributes.HealthPerStrength, NativeMana = Attributes.Mana, DamagePerStrength = 0.02, ArmorPerAgility = 0.2,
 StartingLevel = 1, MaxLevel = 30, StartingGold = 100,
 XPBase = 100, XPPerLevel = 50, MaxGrant = 1000000, MaxGold = 1000000,
 BaseStats = { WalkSpeed = 16, AttackDamageMultiplier = 1, Defense = 0 },
 LevelHeal = 10,
 DefenseScale = 100, XPRange = 70, AttributionWindow = 10,
 PassiveGold = 18, PassiveInterval = 10,
 SingleLanePassive=32, SingleLaneShare=.65, ClassicShare=.20,
 -- 325 XP per opening wave; full nearby XP is awarded to each ally, never split.
 laneRewards = laneRewards,
 MinionRewards = { Melee = stages[1].Melee, Ranged = stages[1].Ranged, Jungle = { XP = 250, Gold = 35 } },
 HeroReward = { XP = 450, Gold = 100 }, AssistReward = { XP = 200, Gold = 25 },
 ShopDistance = 14, ShopPromptDistance = 10, ShopOffset = { X = 0, Y = 1, Z = 10 },
 ShopBurst = 4, ShopRequestsPerSecond = 2, MaxRequestId = 2147483647,
})
