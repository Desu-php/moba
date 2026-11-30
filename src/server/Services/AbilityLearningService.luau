--!strict
-- Compatibility for older Studio harnesses. The live game has no learning remote.
local Service = {}
function Service.Start() end
function Service.HandleRequest(...: any): (boolean, string)
 return false, "AutomaticProgression"
end
return Service
