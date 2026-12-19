--!strict
local Catalog = require("../Config/ItemConfig")
local Rules = require("./ProgressionRules").configure(require("../Config/ProgressionConfig"), Catalog.Items)

type Inventory = {[string]: boolean}
export type Offer = {id: string, cost: number, target: string}
local Suggestions = {}

-- Treat a finished upgrade as progress on a build, without hiding starter
-- components that may also be needed by another piece of equipment.
function Suggestions.upgrades(owned: Inventory): {[string]: string}
 local result: {[string]: string} = {}
 for id,present in owned do
  if not present then continue end
  local parts: {string} = Catalog.Items[id].Recipe or {}
  for _,part in parts do
   if Catalog.Items[part].Recipe then result[part] = id end
  end
 end
 return result
end

function Suggestions.offers(owned: Inventory, gold: number, picks: {Catalog.Pick}, priority: string?): {Offer}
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
 for _,pick in picks do
  local id = pick.Id
  if owned[id] or upgraded[id] or not Rules.hasRoom(owned,id) then continue end
  add(id,id)
  if #offers == 2 or not offers[1] or offers[1].id ~= id then break end
 end
 return offers
end
return table.freeze(Suggestions)
