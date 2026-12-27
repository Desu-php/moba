--!strict
local Config = require("../src/shared/Config/ProgressionConfig")
local Items = require("../src/shared/Config/ItemConfig")
local Progression = require("../src/shared/Game/ProgressionRules")
local Rules = Progression.configure(Config, Items.Items)
local Ledger = require("../src/shared/Game/RewardLedger")
local count = 0
local function check(name: string, value: boolean)
 assert(value, name); count += 1; print("PASS Progression: " .. name)
end
local p = Rules.new()
check("initial profile", p.Level == 1 and p.CurrentXP == 0 and p.TotalKills == 0 and next(p.Owned) == nil)
check("thresholds", Rules.required(1) == 100 and Rules.required(2) == 150 and Rules.required(3) == 200)
check("below threshold", Rules.addXP(p, 99) == 0 and p.CurrentXP == 99)
check("exact threshold", Rules.addXP(p, 1) == 1 and p.Level == 2 and p.CurrentXP == 0)
check("overflow", Rules.addXP(p, 170) == 1 and p.Level == 3 and p.CurrentXP == 20)
check("multiple levels", Rules.addXP(p, 500) == 2 and p.Level == 5 and p.CurrentXP == 70)
local stats = Rules.stats(p)
check("each strength adds 22 health",Rules.stats(p,1).MaxHealth-stats.MaxHealth==22)
check("live mana uses 12 per intelligence",stats.MaxMana==Config.Attributes.BaseMana+12*stats.Intelligence)
check("level five stats", stats.MaxHealth == 762 and math.abs(stats.AttackDamageMultiplier - 1.10) < 0.0001)
check("level leaves speed and defense", stats.WalkSpeed == 16 and math.abs(stats.Defense-3.8)<0.00001)
check("max level cap", Rules.addXP(p, 100000) == 25 and p.Level == 30 and p.CurrentXP == 0)
check("no XP at cap", Rules.addXP(p, 100) == 0 and p.CurrentXP == 0 and Rules.required(p.Level) == 0)
stats = Rules.stats(p)
check("level thirty stats", stats.MaxHealth == 1532 and math.abs(stats.AttackDamageMultiplier - 1.80) < 0.0001)
p.Owned.IronBlade = true; p.Owned.GuardianArmor = true; p.Owned.SwiftBoots = true
stats = Rules.stats(p)
check("equipment health", stats.MaxHealth == 1587)
check("equipment speed", stats.WalkSpeed == 18)
check("starter adds four real attack points", math.abs(stats.AttackDamageMultiplier - 1.80) < 0.0001 and stats.AttackDamageBonus==4)
for _ = 1, 100 do stats = Rules.stats(p) end
check("idempotent recalculation", stats.MaxHealth == 1587 and stats.WalkSpeed == 18)
p.Owned.UnknownItem = true
check("unknown ownership ignored", Rules.stats(p).MaxHealth == 1587)
check("defense mitigation", Rules.mitigate(20, 100) == 10 and Rules.mitigate(20, -5) == 20)
for index, amount in { -1, 0/0, math.huge, -math.huge, 0.5, Config.MaxGrant + 1 } do
 check("invalid amount " .. index, not Rules.validAmount(amount))
 local fresh = Rules.new(); Rules.addXP(fresh, amount)
 check("invalid XP no mutation " .. index, fresh.Level == 1 and fresh.CurrentXP == 0)
 check("invalid gold no mutation " .. index, Rules.balanceAfter(100, amount, false) == nil)
end
check("gold add", Rules.balanceAfter(100, 20, false) == 120)
check("gold cap", Rules.balanceAfter(Config.MaxGold - 2, 20, false) == Config.MaxGold)
check("spend exact balance", Rules.balanceAfter(100, 100, true) == 0)
check("cannot overspend", Rules.balanceAfter(100, 101, true) == nil)
check("zero safe", Rules.balanceAfter(100, 0, false) == 100)
local wallet = 200
local first = Rules.balanceAfter(wallet, 200, true); assert(first); wallet = first
check("second spend refused", Rules.balanceAfter(wallet, 200, true) == nil)
check("equipment duplicate refused", Rules.purchaseReason(p, 999, "IronBlade", 50, 230) == "Purchased")
local fresh = Rules.new()
check("unknown item refused", Rules.purchaseReason(fresh, 999, "Fake", 50, 100) == "UnknownItem")
check("poor player refused", Rules.purchaseReason(fresh, Items.Items.IronBlade.Cost - 1, "IronBlade", 50, 100) == "NotEnoughGold")
check("full health potion refused", Rules.purchaseReason(fresh, 100, "HealingPotion", 100, 100) == "FullHealth")
check("injured potion accepted", Rules.purchaseReason(fresh, 100, "HealingPotion", 99, 100) == nil)
check("equipment accepted", Rules.purchaseReason(fresh, Items.Items.IronBlade.Cost, "IronBlade", 100, 100) == nil)
check("reset profile removes equipment", fresh.Level == 1 and next(fresh.Owned) == nil and Rules.stats(fresh).MaxHealth == 652)
-- All three purchase routes must cost the same and leave precisely the final stats.
for _, id in Items.Order do
 local item = Items.Items[id]
 if not item.Recipe then continue end
 local recipe = item.Recipe
 assert((#recipe == 3 and item.Legendary and recipe[3]~=recipe[1] and recipe[3]~=recipe[2]) or (#recipe == 2 and recipe[1] ~= recipe[2]) or (#recipe == 1 and Items.Items[recipe[1]].Recipe))
 for index, component in recipe do
  assert(Items.Items[component].Permanent and component ~= id)
  local partial = Rules.new()
  Rules.equip(partial.Owned, component)
  check(id .. " credits component " .. index, Rules.purchaseCost(partial.Owned, id) == item.Cost - Items.Items[component].Cost)
 end
 local bag = Rules.new()
 local paid = 0
 for _, component in recipe do
  paid += Rules.purchaseCost(bag.Owned, component)
  Rules.equip(bag.Owned, component)
 end
 local remainder = Rules.purchaseCost(bag.Owned, id)
 check(id .. " has a positive combine price", remainder > 0 and paid + remainder == item.Cost)
 check(id .. " rejects short payment", Rules.purchaseReason(bag, remainder - 1, id, 1, 2) == "NotEnoughGold" and bag.Owned[recipe[1]] and (#recipe == 1 or bag.Owned[recipe[2]]))
 check(id .. " accepts exact balance", Rules.purchaseReason(bag, remainder, id, 1, 2) == nil)
 Rules.equip(bag.Owned, id)
 check(id .. " replaces ingredients", bag.Owned[id] and not bag.Owned[recipe[1]] and (#recipe == 1 or not bag.Owned[recipe[2]]))
 local direct = Rules.new()
 check(id .. " direct cost", Rules.purchaseCost(direct.Owned, id) == item.Cost and Rules.purchaseReason(direct, item.Cost, id, 1, 2) == nil)
 Rules.equip(direct.Owned, id)
 local crafted, bought = Rules.stats(bag), Rules.stats(direct)
 for key, value in crafted :: any do assert(value == (bought :: any)[key], id .. key) end
end
local full = Rules.new()
for _, id in {"IronBlade", "JoninVest", "SageScroll", "AkatsukiCloak", "AnbuMask", "FumaShuriken"} do full.Owned[id] = true end
check("full bag blocks a new component", Rules.purchaseReason(full, 999, "ChakraPaper", 10, 100) == "InventoryFull")
check("full bag allows immediate healing", Rules.purchaseReason(full, 100, "HealingPotion", 10, 100) == nil)
check("full bag allows partial recipe", Rules.purchaseReason(full, Items.Items.Kusanagi.Cost - Items.Items.IronBlade.Cost, "Kusanagi", 10, 100) == nil)
Rules.equip(full.Owned, "Kusanagi")
check("unrelated gear kept", full.Owned.Kusanagi and full.Owned.FumaShuriken and not full.Owned.IronBlade)
for _, id in {"RiverShell", "ReturnKnot", "WatchBell", "SparkTanto", "SuppressionSeal", "ReleaseBand", "DispelScroll", "SamuraiArmor"} do
 local item = Items.Items[id]
 local component = assert(item.Recipe)[1]
 local ingredients = assert(Items.Items[component].Recipe)
 local bag = Rules.new()
 for _, filler in {"CourierSash", "RainBeads", "EmberSeal", "StoneWraps", "ThreadRing"} do bag.Owned[filler] = true end
 Rules.recordPurchase(bag, ingredients[1], 10)
 check(id.." credits a nested component in a full bag",
  Rules.hasRoom(bag.Owned,id) and Rules.purchaseCost(bag.Owned,id)==item.Cost-Items.Items[ingredients[1]].Cost)
 Rules.recordPurchase(bag, component, 18)
 local before = Rules.stats(bag)
 local premium = item.Cost-Items.Items[component].Cost
 check(id.." accepts only the upgrade premium", Rules.purchaseReason(bag,premium,id,1,2)==nil and Rules.purchaseReason(bag,premium-1,id,1,2)=="NotEnoughGold")
 Rules.recordPurchase(bag, id, 19)
 check(id.." inherits original refund window", bag.RefundUntil[id]==20 and not bag.Owned[component])
 local after = Rules.stats(bag)
 for k,v in before :: any do assert(math.abs((after :: any)[k]-v)<1e-9, id.." changed inherited "..k) end
end
local ward = Rules.new()
Rules.equip(ward.Owned, "SealLining")
check("seal multiplies remaining magic damage", Rules.stats(ward).MagicResistance == 32.5)
Rules.equip(ward.Owned, "MistMantle")
local mantle = Rules.stats(ward)
check("mantle replaces seal resistance", mantle.MagicResistance == 43.75 and mantle.MaxHealth == Rules.stats(Rules.new()).MaxHealth + 240)
Rules.equip(ward.Owned, "MistTabi")
check("mantle and tabi stack multiplicatively", math.abs(Rules.stats(ward).MagicResistance - 53.875) < .0001)
local caster = Rules.new()
local base = Rules.stats(caster)
Rules.equip(caster.Owned, "AkatsukiCloak")
local cloak = Rules.stats(caster)
check("chakra pool, regeneration and armor apply", cloak.MaxMana == base.MaxMana + 220 and cloak.ManaRegen == base.ManaRegen + 5 and cloak.Defense == base.Defense + 5 and cloak.Power==10)
local heroes = require("../src/shared/Config/HeroConfig").Heroes
local listed: {[string]: boolean} = {}
for _,id in Items.Order do
 assert(Items.Items[id] and not listed[id],id)
 listed[id] = true
 local found = false
 for _,key in Items.Groups do
  if Items.Members[key][id] then found = true end
 end
 check("filter covers "..id,found)
end
for id in Items.Items do assert(listed[id],id) end
for _,key in Items.Groups do assert(next(Items.Members[key]),key) end
check("attack and mobility overlap",Items.Members["Физ. урон"].ThreadRing and Items.Members["Скорость"].ThreadRing)
check("chakra alone does not boost magic damage",Items.Members["Чакра"].ChakraPaper and not Items.Members["Маг. урон"].ChakraPaper)
check("damage types",Items.Members["Маг. урон"].ThrowTag and not Items.Members["Физ. урон"].ThrowTag and Items.Members["Физ. урон"].ThrowKunai)
check("inherited armor",Items.Members["Броня"].RiverShell and Items.Members["Маг. защита"].MistMantle)
for hero in Items.Builds do assert(heroes[hero],"Unknown hero in shop: "..hero) end
for hero in heroes do
 local builds = assert(Items.Builds[hero],hero)
 local ids: {[string]: boolean} = {}
 local names: {[string]: boolean} = {}
 assert(#builds > 0,hero.." has no default build")
 for _,build in builds do
  assert(build.Id:find("%S") and not ids[build.Id],hero.." invalid or repeated build ID")
  assert(build.Name:find("%S") and not names[build.Name],hero.." invalid or repeated tab")
  ids[build.Id], names[build.Name] = true, true
  local label = hero.." / "..build.Id
  assert(build.Description:find("%S"),label.." missing description")
  check(label.." has a full build and alternatives", #build.Items == Items.Slots and #build.Situational > 0)
  local distinct: {[string]: boolean} = {}
  local bag = Rules.new()
  for _,row in {build.Items,build.Situational} do
   for _,id in row do
    assert(listed[id] and not distinct[id] and Items.advice(id):find("%S"),label.." "..id)
    distinct[id] = true
    assert(Items.Items[id].Permanent and Items.Items[id].Recipe,id)
    if row == build.Items then
     assert(Rules.purchaseReason(bag,Config.MaxGold,id,10,100)==nil,id)
     Rules.recordPurchase(bag,id,0)
    end
   end
  end
  for _,id in build.Items do assert(bag.Owned[id],label.." lost "..id.." as an ingredient") end
 end
end
local madara = Items.Builds.Madara
assert(madara[1].Id=="katon" and madara[1].Name=="Катон" and madara[2].Id=="susanoo" and madara[2].Name=="Сусаноо")
local configs: {[string]: Progression.Configuration} = {
 Guy=require("../src/shared/Config/GuyStatsConfig"),
 OrangeNinja=require("../src/shared/Config/NarutoStatsConfig").Progression,
 Sasuke=require("../src/shared/Config/SasukeStatsConfig").Progression,
 Nagato=require("../src/shared/Config/NagatoStatsConfig"), Madara=require("../src/shared/Config/MadaraStatsConfig"),
 Obito=require("../src/shared/Config/ObitoStatsConfig"), Kakashi=require("../src/shared/Config/KakashiStatsConfig"),
}
for hero,config in configs do
 local rules = Progression.configure(config, Items.Items)
 for _,level in {1,15,30} do
  local bag = rules.new()
  bag.Level = level
  local before = rules.stats(bag)
  local id = Items.Builds[hero][1].Items[1]
  rules.recordPurchase(bag,id,0)
  local after = rules.stats(bag)
  local firstItem=Items.Items[id]
  assert(after.Strength==before.Strength+(firstItem.StrengthBonus or 0))
  assert(after.Agility==before.Agility+(firstItem.AgilityBonus or 0))
  assert(after.Intelligence==before.Intelligence+(firstItem.IntelligenceBonus or 0))
  assert(after.MaxHealth==before.MaxHealth+(firstItem.HealthBonus or 0)+20*(firstItem.StrengthBonus or 0))
  assert(after.MaxMana==before.MaxMana+(firstItem.ManaBonus or 0)+15*(firstItem.IntelligenceBonus or 0))
  assert(after.Power==(firstItem.Power or 0))
  bag.Owned[id]=nil
  local sold = rules.stats(bag)
  for key,value in before :: any do assert((sold :: any)[key]==value) end
  check(hero.." signature equipment at level "..level,true)
 end
end
local contact = require("../src/shared/Game/ThrowContact")
check("opposing fast shots meet between frames", contact(40000,-2000,99,.1)==.045)
check("crossed paths at different times miss", contact(2,-6,20,10)==nil)
check("earlier wall or expiry beats clash", contact(40000,-2000,99,.04)==nil)
check("overlapping stationary tools clash", contact(0,0,-1,.1)==0)
check("disjoint lifetimes never clash", contact(0,0,-1,-.01)==nil)
check("Naruto Legend shop prices",Items.Items.ThrowShuriken.Cost==20 and Items.Items.ThrowKunai.Cost==25 and Items.Items.ThrowTag.Cost==450)
local blast=Items.KunaiBlast
local tag=assert(Items.Items.ThrowTag.Throw)
check("sman explosion and AIae slow",tag.Cooldown==6 and tag.Damage==100 and blast.Radius==18.75 and blast.SpeedMultiplier==.7 and blast.Duration==4 and blast.AuraLife==.6)
local pouch=Rules.new()
for _,id in Items.ThrowOrder do
 for index=1,Items.StackLimit do
  assert(not Rules.purchaseReason(pouch,999,id,100,100))
  Rules.addCharge(pouch,id,index)
 end
 check(id.." stack capped in one shared inventory slot", Rules.purchaseReason(pouch,999,id,100,100)=="StackFull" and pouch.Owned[id])
end
assert(Rules.consumeThrow(pouch,"ThrowKunai",100))
check("oldest charge spent; other receipts retain their deadlines", pouch.Charges.ThrowKunai[1]==12 and #pouch.Charges.ThrowKunai==7)
check("changing type does not bypass shared recovery", not Rules.consumeThrow(pouch,"ThrowSenbon",101))
check("per-tool cooldown survives restocking", not Rules.consumeThrow(pouch,"ThrowKunai",104))
check("next type ready after short shared lock", Rules.consumeThrow(pouch,"ThrowSenbon",104))
check("new round empties pouch", not Rules.consumeThrow(Rules.new(),"ThrowKunai",110))
local mixed=Rules.new()
for _,id in {"IronBlade","GuardianArmor","SignalWire","FieldFlask","AnbuGuard"} do Rules.equip(mixed.Owned,id) end
Rules.addCharge(mixed,"ThrowKunai",0)
check("six occupied slots reject new type",Rules.purchaseReason(mixed,999,"ThrowTag",1,2)=="InventoryFull")
check("six occupied slots accept an existing stack",Rules.purchaseReason(mixed,999,"ThrowKunai",1,2)==nil)
Rules.addCharge(mixed,"ThrowKunai",3)
Rules.removeCharge(mixed,"ThrowKunai",2)
check("selling one preserves slot and earlier receipt",mixed.Owned.ThrowKunai and mixed.Charges.ThrowKunai[1]==10)
assert(Rules.consumeThrow(mixed,"ThrowKunai",20))
check("last throw frees shared slot",not mixed.Owned.ThrowKunai and Rules.purchaseReason(mixed,999,"ThrowTag",1,2)==nil)
Rules.addCharge(mixed,"ThrowKunai",20)
check("buying back last charge cannot reset cooldown",not Rules.consumeThrow(mixed,"ThrowKunai",21.5))
local purchase = Rules.new()
Rules.recordPurchase(purchase,"SignalWire",100)
check("unused item refunds full price", Rules.saleValue("SignalWire",purchase.RefundUntil.SignalWire,109.99)==Items.Items.SignalWire.Cost)
check("refund expires at ten seconds", Rules.saleValue("SignalWire",purchase.RefundUntil.SignalWire,110)==math.floor(Items.Items.SignalWire.Cost/2))
Rules.recordPurchase(purchase,"WireGauntlet",105)
check("upgrade consumes component receipt", not purchase.Owned.SignalWire and purchase.RefundUntil.SignalWire==nil)
check("upgrade retains earliest purchase deadline", purchase.RefundUntil.WireGauntlet==110
 and Rules.saleValue("WireGauntlet",purchase.RefundUntil.WireGauntlet,110)==math.floor(Items.Items.WireGauntlet.Cost/2))
check("equipment without receipt sells at half value", Rules.saleValue("FieldFlask",nil,50)==math.floor(Items.Items.FieldFlask.Cost/2))
local a: Ledger.Actor = { userId = 1, teamId = "Blue" }; local b: Ledger.Actor = { userId = 2, teamId = "Blue" }
local ledger = Ledger.new()
Ledger.record(ledger, b, "Red", 1); Ledger.record(ledger, b, "Red", 2); Ledger.record(ledger, a, "Red", 3)
local claimed, killer, assists = Ledger.claim(ledger, 4, 10)
check("last hit attribution", claimed and killer ~= nil and killer.userId == 1)
check("assistant deduplicated", #assists == 1 and assists[1].userId == 2)
check("ledger cleared", ledger.last == nil and next(ledger.contributions) == nil)
check("death consumed once", not Ledger.claim(ledger, 4, 10))
ledger = Ledger.new(); Ledger.record(ledger, a, "Blue", 1)
claimed, killer, assists = Ledger.claim(ledger, 2, 10)
check("friendly kill no attribution", claimed and killer == nil and #assists == 0)
ledger = Ledger.new(); Ledger.record(ledger, b, "Red", 1); Ledger.record(ledger, a, "Red", 12)
claimed, killer, assists = Ledger.claim(ledger, 13, 10)
check("expired assist excluded", #assists == 0 and killer ~= nil and killer.userId == 1)
ledger = Ledger.new(); Ledger.record(ledger, a, "Red", 1)
claimed, killer = Ledger.claim(ledger, 10.9, 10)
check("knockback death within window", killer ~= nil and killer.userId == 1)
ledger = Ledger.new(); Ledger.record(ledger, a, "Red", 1)
claimed, killer = Ledger.claim(ledger, 11.1, 10)
check("expired killer excluded", killer == nil)
ledger = Ledger.new(); Ledger.record(ledger, a, "Red", 1); Ledger.record(ledger, { teamId = "Blue" }, "Red", 2)
claimed, killer, assists = Ledger.claim(ledger, 3, 10)
check("NPC last hit has no player gold recipient", killer ~= nil and killer.userId == nil and killer.teamId == "Blue")
check("NPC hero kill permits player assist", #assists == 1 and assists[1].userId == 1)
ledger = Ledger.new(); Ledger.record(ledger, a, "Red", 1); Ledger.forget(ledger, 1)
claimed, killer, assists = Ledger.claim(ledger, 2, 10)
check("departure forgets contribution", killer == nil and #assists == 0)
ledger = Ledger.new(); claimed, killer, assists = Ledger.claim(ledger, 2, 10)
check("new life has no stale credit", claimed and killer == nil and #assists == 0)
print("ALL PASS: " .. count .. " progression/economy/attribution checks")
