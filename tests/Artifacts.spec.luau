--!strict
local catalog = require("../src/shared/Config/ItemConfig")
local rules = require("../src/shared/Game/ProgressionRules").configure(require("../src/shared/Config/ProgressionConfig"), catalog.Items)
local shop = require("../src/shared/Game/ShopSuggestions")
local gear = require("../src/shared/Game/EquipmentRules")
local fees = {SixPaths=1020, RikudoArmor=850, AsuraBlade=710}
local count=0
local function occupied(bag)
 local slots=0
 for _,v in bag do if v then slots+=1 end end
 return slots
end

for hero, builds in catalog.Builds do
 for _,build in builds do
  local key=hero.."/"..build.Id
  local profile=rules.new()
  local bag=profile.Owned
  for i,id in build.Items do
   assert(shop.path(bag,build)==build.Items,key)
   rules.recordPurchase(profile,id,i)
   assert(occupied(bag)==i,key.." consumed a core item")
  end
  local legend=build.Late[1]
  local fee=fees[legend]
  assert(catalog.Items[legend].Legendary and fee and #build.Late==3,key)
  assert(rules.purchaseCost(bag,legend)==fee,key.." recipe")
  assert(not rules.purchaseReason(profile,fee,legend,100,100),key)
  assert(#shop.offers(bag,fee-1,build.Late,nil)==0,key)
  local remaining=shop.progress(bag,build.Late,shop.upgrades(bag)).remaining
  for i,id in build.Late do
   assert(shop.path(bag,build)==build.Late,key)
   local cost=rules.purchaseCost(bag,id)
   local offer=shop.offers(bag,cost,build.Late,nil)[1]
   assert(offer and offer.id==id and offer.cost==cost,key.." "..id)
   rules.recordPurchase(profile,id,10+i)
   assert(occupied(bag)==3+i,key.." slots after "..id)
   remaining-=cost
   assert(shop.progress(bag,build.Items,shop.upgrades(bag)).completed==6,key)
  end
  assert(remaining==0 and #shop.offers(bag,99999,shop.path(bag,build),nil)==0,key)
  count+=1
 end
end

local model={GetAttribute=function(_,k) return ({ItemSaving=20,ItemCombatUntil=6})[k] end}
assert(not gear.resting(model,5.99) and gear.resting(model,6))
assert(gear.price(model,"MadaraSusanoo",220)==176)
assert(gear.price(model,"PerfectSusanoo",470,1000)==426)
assert(gear.price(model,"CompleteSusanoo",250,1000)==250)
assert(gear.price(model,"ObitoPhase",5,1000)==5)
assert(gear.price(model,"Free",0)==0)
assert(gear.budget(model,175.99)<220 and gear.budget(model,176)>=220)
local data=rules.new()
data.Owned={SixPaths=true, EconomySeal=true, SageBeads=true}
local stats=rules.stats(data)
assert(stats.Saving==25 and stats.RestMana==25)
local price=catalog.Items.SixPaths.Cost
assert(rules.purchaseCost({ChakraPaper=true},"SixPaths")==price-catalog.Items.ChakraPaper.Cost)
local charges=0
for i=1,9 do
 local n,proc=gear.third(charges)
 assert(proc==(i%3==0))
 charges=n
end
local hit,left=gear.shield(180,250)
assert(hit==0 and left==70)
hit,left=gear.shield(100,left)
assert(hit==30 and left==0)
print("Artifact paths passed",count)
