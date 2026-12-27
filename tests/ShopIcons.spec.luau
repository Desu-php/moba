--!strict
local shop = require("../src/shared/Config/ItemConfig")
local rules = require("../src/shared/Game/ProgressionRules").configure(require("../src/shared/Config/ProgressionConfig"),shop.Items)
local materials = require("../src/client/Controllers/ItemIconPixels")
local equipment = require("../src/client/Controllers/FieldcraftIconPixels")
local art: {[string]: boolean} = {}
for _,sheet in {materials,equipment,require("../src/client/Controllers/ArtifactIconPixels")} do
 local slots: {[number]: boolean} = {}
 for id,slot in sheet.index do
  assert(shop.Items[id] and not art[id],id)
  assert(slot%1 == 0 and slot >= 0 and slot < sheet.rows*9 and not slots[slot],id)
  art[id],slots[slot] = true,true
 end
end
local recipes = 0
for _,id in shop.Order do
 assert(art[id],id)
 local item = shop.Items[id]
 if not item.Recipe then continue end
 recipes += 1
 assert(#item.Recipe <= 3,id)
 for _,first in item.Recipe do
  local profile = rules.new()
  local spent = 0
  local function buy(key: string)
   assert(not rules.purchaseReason(profile,10000,key,100,100),key)
   spent += rules.purchaseCost(profile.Owned,key)
   rules.recordPurchase(profile,key,0)
   assert(rules.purchaseReason(profile,10000,key,100,100) ~= nil)
  end
  buy(first)
  assert(rules.purchaseCost(profile.Owned,id) == item.Cost-spent,id)
  for _,part in item.Recipe do
   if part ~= first then buy(part) end
  end
  buy(id)
  assert(spent == item.Cost and profile.Owned[id],id)
  for _,part in item.Recipe do assert(not profile.Owned[part],part) end
 end
end
local p = rules.new()
rules.recordPurchase(p,"SwiftBoots",0)
assert(rules.purchaseCost(p.Owned,"Chase") == 1065)
rules.recordPurchase(p,"SilkCord",0)
assert(rules.purchaseCost(p.Owned,"Chase") == 790)
assert(rules.purchaseReason(p,789,"Chase",100,100) == "NotEnoughGold")
assert(not rules.purchaseReason(p,790,"Chase",100,100))
rules.recordPurchase(p,"Chase",0)
assert(p.Owned.Chase and not p.Owned.SwiftBoots and not p.Owned.SilkCord)
print("Shop icons and recipe purchases passed",#shop.Order,recipes)
