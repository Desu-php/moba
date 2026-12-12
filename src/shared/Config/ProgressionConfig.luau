--!strict
local Naruto = require("../Abilities/NarutoDefinitions")
local Attributes = require("./AttributeConfig")
return table.freeze({
 Attributes = Naruto.Hero, HealthPerStrength = Attributes.HealthPerStrength, NativeMana = Attributes.Mana, DamagePerStrength = 0.02, ArmorPerAgility = 0.2,
 StartingLevel = 1, MaxLevel = 30, StartingGold = 100,
 XPBase = 100, XPPerLevel = 50, MaxGrant = 1000000, MaxGold = 1000000,
 BaseStats = { WalkSpeed = 16, AttackDamageMultiplier = 1, Defense = 0 },
 LevelHeal = 10,
 DefenseScale = 100, XPRange = 70, AttributionWindow = 10,
 PassiveGold = 10, PassiveInterval = 10,
 -- 325 XP per opening wave; full nearby XP is awarded to each ally, never split.
 MinionRewards = { Melee = { XP = 75, Gold = 20 }, Ranged = { XP = 100, Gold = 25 }, Jungle = { XP = 250, Gold = 35 } },
 HeroReward = { XP = 450, Gold = 100 }, AssistReward = { XP = 200, Gold = 25 },
 ShopDistance = 14, ShopPromptDistance = 10, ShopOffset = { X = 0, Y = 1, Z = 10 },
 ShopBurst = 4, ShopRequestsPerSecond = 2, MaxRequestId = 2147483647,
})
