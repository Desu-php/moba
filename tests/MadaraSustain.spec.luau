--!strict
local Catalog = require("../src/shared/Config/ItemConfig")
local Config = require("../src/shared/Config/MadaraStatsConfig")
local Rules = require("../src/shared/Game/ProgressionRules").configure(Config, Catalog.Items)
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")

local build = assert(Catalog.Builds.Madara[3])
assert(build.Id == "sustain" and build.Name == "Затяжной бой")
assert(table.concat(build.Items, " ") == "AkatsukiCloak DeepWell SageBeads EconomySeal MistTabi DispelScroll")
assert(table.concat(build.Situational, " ") == "RiverShell SuppressionSeal MistMantle Fort Cinder BlackReceiver Indra")

local profile = Rules.new()
profile.Level = 30
Learning.apply(profile.Learned, "Madara", profile.Level)
assert(profile.Learned.MadaraEye == 5)

-- Buy in the displayed order. Each completed item must survive subsequent recipes.
local prices = {950, 1180, 1350, 1450, 1220, 1450}
local gold = 7600
for i, id in build.Items do
 local cost = Rules.purchaseCost(profile.Owned, id)
 assert(cost == prices[i], id)
 assert(Rules.purchaseReason(profile, gold, id, 100, 100) == nil, id)
 gold -= cost
 Rules.recordPurchase(profile, id, i)
end
assert(gold == 0)
for _, id in build.Items do assert(profile.Owned[id], id) end

local stats = Rules.stats(profile)
assert(stats.Intelligence == 60)
assert(stats.Saving == 20)
assert(stats.MaxMana == 2425)
assert(math.abs(stats.ManaRegen - 33.01) < 1e-8)
print("Madara sustain passed", 7600 - gold, "gold", stats.MaxMana, "chakra", stats.ManaRegen, "regen/s")
