--!strict
local Catalog = require("../Config/ItemConfig")
local Rules = require("./ProgressionRules").configure(require("../Config/ProgressionConfig"), Catalog.Items)

type Inventory = {[string]: boolean}
export type Offer = {id: string, cost: number, target: string}
local Suggestions = {}

-- The caller owns the per-round selection. No player, character or inventory state here.
function Suggestions.build(hero: string, selectedId: string?): Catalog.Build?
 local builds = Catalog.Builds[hero]
 if not builds then return nil end
 if selectedId then
  for _,build in builds do
   if build.Id == selectedId then return build end
  end
 end
 return builds[1]
end

-- Treat a finished upgrade as progress on a build, without hiding starter
-- components that may also be needed by another piece of equipment.
function Suggestions.upgrades(owned: Inventory): {[string]: string}
 local result: {[string]: string} = {}
 local function visit(id:string,final:string)
  for _,part in Catalog.Items[id].Recipe or {} do
   if Catalog.Items[part].Recipe then result[part]=final; visit(part,final) end
  end
 end
 for id,present in owned do if present then visit(id,id) end end
 return result
end

-- Simulate the purchase order on a copy. Two recipes can share an ingredient,
-- but only the first can consume it. Individual quotes still use the live bag.
function Suggestions.progress(owned: Inventory, items: {string}, upgraded: {[string]: string})
 local bag = table.clone(owned)
 local total, remaining, completed = 0, 0, 0
 local first, nextBuy = nil :: string?, nil :: string?
 for _,id in items do
  total += Catalog.Items[id].Cost
  if owned[id] or upgraded[id] then
   completed += 1
  else
   first = first or id
   if not nextBuy and Rules.hasRoom(owned,id) then nextBuy = id end
   remaining += Rules.purchaseCost(bag,id)
   Rules.equip(bag,id)
  end
 end
 return {total=total,remaining=remaining,completed=completed,nextBuy=nextBuy or first}
end

function Suggestions.path(owned: Inventory, build: Catalog.Build): {string}
 local upgraded=Suggestions.upgrades(owned)
 for _,id in build.Items do
  if not owned[id] and not upgraded[id] then return build.Items end
 end
 return build.Late
end

function Suggestions.offers(owned: Inventory, gold: number, items: {string}, priority: string?): {Offer}
 local offers: {Offer} = {}
 local upgraded = Suggestions.upgrades(owned)
 local function add(id: string, target: string)
  if owned[id] or #offers == 2 then return end
  local item = Catalog.Items[id]
  if not item.Permanent or not Rules.hasRoom(owned,id) then return end
  local cost = Rules.purchaseCost(owned,id)
  if cost <= gold then
   if not offers[1] or offers[1].id ~= id then
    table.insert(offers,{id=id,cost=cost,target=target})
   end
  else
   local parts: {string} = item.Recipe or {}
   for _,part in parts do add(part,target) end
  end
 end
 if priority and Catalog.Items[priority] and not owned[priority] and not upgraded[priority] then
  add(priority,priority)
  return offers
 end
 -- Finish the current recipe before proposing more loose components.
 for _,id in items do
  if owned[id] or upgraded[id] or not Rules.hasRoom(owned,id) then continue end
  add(id,id)
  if #offers == 2 or not offers[1] or offers[1].id ~= id then break end
 end
 return offers
end
return table.freeze(Suggestions)
