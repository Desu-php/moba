--!strict
local Catalog = require("../src/shared/Config/ItemConfig")
local Suggestions = require("../src/shared/Game/ShopSuggestions")
local Rules = require("../src/shared/Game/ProgressionRules").configure(require("../src/shared/Config/ProgressionConfig"),Catalog.Items)
local preview = require("../src/shared/Game/EquipmentPreview")

local checks = 0
for hero,builds in Catalog.Builds do
 assert(Suggestions.build(hero,nil) == builds[1])
 assert(Suggestions.build(hero,"missing") == builds[1])
 for _,build in builds do
  assert(Suggestions.build(hero,build.Id) == build)
  local bag: {[string]: boolean} = {}
  local total,spent = 0,0
  for _,id in build.Items do total += Catalog.Items[id].Cost end
  for i,id in build.Items do
   local function checkStep()
    local progress = Suggestions.progress(bag,build.Items,Suggestions.upgrades(bag))
    assert(progress.total == total and progress.remaining == total-spent,hero.." / "..build.Id)
    assert(progress.completed == i-1 and progress.nextBuy == id,id)
    assert(not bag[id],id)
    -- A passive-only upgrade can have the same stats as its base.
    if not bag[assert(Catalog.Items[id].Recipe)[1]] then assert(preview(hero,30,bag,id) ~= "",id) end
    checks += 1
   end
   checkStep()
   local recipe = assert(Catalog.Items[id].Recipe)
   local component = recipe[1]
   spent += Rules.purchaseCost(bag,component)
   Rules.equip(bag,component)
   checkStep()
   assert(bag[component] and not bag[id])
   spent += Rules.purchaseCost(bag,id)
   Rules.equip(bag,id)
   assert(not bag[component])
  end
  local complete = Suggestions.progress(bag,build.Items,Suggestions.upgrades(bag))
  assert(complete.remaining == 0 and complete.nextBuy == nil and complete.completed == #build.Items)
 end
end

-- Paper fits four recipes. A single copy must never be credited four times.
local path = assert(Suggestions.build("Madara","sustain")).Items
local partial = {ChakraPaper=true,Jade=true,SwiftBoots=true}
local p = Suggestions.progress(partial,path,Suggestions.upgrades(partial))
assert(p.remaining == 7620-80-275-165 and p.nextBuy == "AkatsukiCloak")
assert(partial.ChakraPaper and partial.Jade and partial.SwiftBoots)
assert(Rules.purchaseCost(partial,"MistTabi") == 1220-165-80)
local upgraded = {DispelScroll=true}
local done = Suggestions.progress(upgraded,{"SageScroll","AkatsukiCloak"},Suggestions.upgrades(upgraded))
assert(done.completed == 1 and done.remaining == Catalog.Items.AkatsukiCloak.Cost)
print("Shop progress passed",checks,"before/after component checks")
