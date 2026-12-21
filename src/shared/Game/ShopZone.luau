--!strict
local Map = require(script.Parent.Parent.Config.MapConfig)
local FountainZone = require(script.Parent.FountainZone)
local ShopZone = {}

-- Supplies are sold throughout the allied courtyard, including the fountain.
function ShopZone.contains(teamId: unknown, position: Vector3): boolean
 local map = workspace:FindFirstChild("Map")
 local teams = Map.teamsFor(map and map:GetAttribute("BattlefieldMode"))
 local team = if teamId == "Blue" then teams.Blue elseif teamId == "Red" then teams.Red else nil
 return team ~= nil and FountainZone.Contains(Map.Origin + team.Frame.Position, position, team.CourtyardRadius)
end

return table.freeze(ShopZone)
