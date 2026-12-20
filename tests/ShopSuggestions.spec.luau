--!strict
local Catalog = require("../src/shared/Config/ItemConfig")
local Economy = require("../src/shared/Config/ProgressionConfig")
local Progression = require("../src/shared/Game/ProgressionRules")
local Rules = Progression.configure(Economy,Catalog.Items)
local Suggestions = require("../src/shared/Game/ShopSuggestions")

local function offers(p: Progression.Profile, gold: number, path: {string}, priority: string?)
 local rows = Suggestions.offers(p.Owned,gold,path,priority)
 assert(#rows <= 2)
 if #rows == 2 then assert(rows[1].id ~= rows[2].id) end
 for _,row in rows do
  assert(Catalog.Items[row.id].Permanent and row.cost > 0 and row.cost <= gold,row.id)
  assert(row.cost == Rules.purchaseCost(p.Owned,row.id),row.id)
  assert(Rules.purchaseReason(p,gold,row.id,50,100) == nil,row.id)
 end
 return rows
end

-- Follow the first suggestion as income arrives, including the final slot.
local paths, purchases, switches = 0, 0, 0
for hero,builds in Catalog.Builds do
 for _,build in builds do
  local path = build.Items
  local label = hero.." / "..build.Id
  local p = Rules.new()
  local gold = Economy.StartingGold
  assert(#path == Catalog.Slots,label)
  local ready = offers(p,10000,path,nil)
  assert(#ready == 2 and ready[1].id == path[1] and ready[2].id == path[2],label)
  for _,id in path do
   local spent = 0
   while not p.Owned[id] do
    local offer = offers(p,gold,path,nil)[1]
    if not offer then
     assert(gold < Rules.purchaseCost(p.Owned,id),label.." stuck on "..id)
     gold += 50
     continue
    end
    assert(offer.target == id,label.." skipped "..id)
    spent += offer.cost
    assert(spent <= Catalog.Items[id].Cost,id)
    gold -= offer.cost
    Rules.recordPurchase(p,offer.id,0)
    purchases += 1
   end
   assert(spent == Catalog.Items[id].Cost,id)
  end
  for _,id in path do assert(p.Owned[id],id) end
  assert(#offers(p,10000,path,nil) == 0,label)
  paths += 1

  -- Reuse the same partial inventory across every pair of tabs. A preview
  -- must neither consume the component nor keep the previous build's target.
  local part = assert(Catalog.Items[path[1]].Recipe)[1]
  while Catalog.Items[part].Recipe do part = assert(Catalog.Items[part].Recipe)[1] end
  local partial = Rules.new()
  Rules.recordPurchase(partial,part,0)
  for _,other in builds do
   if other == build then continue end
   local alternative = offers(partial,Economy.MaxGold,other.Items,nil)[1]
   assert(alternative.target == other.Items[1],label.." -> "..other.Id)
   local resumed = offers(partial,Economy.MaxGold,path,nil)[1]
   assert(resumed.id == path[1] and resumed.cost == Catalog.Items[path[1]].Cost-Catalog.Items[part].Cost,label)
   assert(partial.Owned[part] and not partial.Owned[resumed.id],label)
   switches += 1
  end
 end
end

local path = Catalog.Builds.OrangeNinja[1].Items
local p = Rules.new()
for id,item in Catalog.Items do
 if not item.Permanent then
  -- Even when affordable, base supplies never appear as quick purchases.
  assert(#offers(p,10000,{},id) == 0,id)
 end
end
assert(#offers(p,99,path,nil) == 0) -- The next item has a cheaper component.
assert(offers(p,100,path,nil)[1].id == "AnbuGuard")
local parts = offers(p,80,path,"SparkTanto")
assert(#parts == 2 and parts[1].id == "IronBlade" and parts[2].id == "ChakraPaper")
for _,part in parts do
 assert(part.target == "SparkTanto")
 Rules.recordPurchase(p,part.id,0)
end
-- Prioritizing an upgrade overrides cheaper purchases from the default path.
assert(#offers(p,969,path,"SparkTanto") == 0)
assert(offers(p,969,path,nil)[1].target == "StoneWraps")
local base = offers(p,970,path,"SparkTanto")
assert(#base == 1 and base[1].id == "Kusanagi" and base[1].cost == 970)
Rules.recordPurchase(p,"Kusanagi",0)
assert(#offers(p,574,path,"SparkTanto") == 0)
assert(offers(p,575,path,"SparkTanto")[1].id == "SparkTanto")
Rules.recordPurchase(p,"SparkTanto",0)
assert(offers(p,100,path,"SparkTanto")[1].id == "AnbuGuard")
assert(offers(p,100,path,"Kusanagi")[1].id == "AnbuGuard")
-- Base equipment is upgraded, but a shared ingredient may be needed again.
local other = {"Kusanagi","FumaShuriken"}
assert(offers(p,75,other,nil)[1].id == "IronBlade")

-- A full bag permits a recipe only if it will replace at least one slot.
local full = Rules.new()
for _,id in {"GuardianArmor","Clock","FocusInk","FieldFlask","Fang","IronBlade"} do
 Rules.recordPurchase(full,id,0)
end
assert(#offers(full,9999,path,"StoneWraps") == 0)
assert(offers(full,1035,path,nil)[1].id == "FumaShuriken")
assert(#offers(full,1049,path,"SparkTanto") == 0)
assert(offers(full,1050,path,"SparkTanto")[1].id == "Kusanagi")
assert(offers(full,1625,path,"SparkTanto")[1].id == "SparkTanto")
print("Shop suggestions passed",paths,"builds",purchases,"purchases",switches,"switches")
