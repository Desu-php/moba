--!strict
local blast=require(game:GetService("ReplicatedStorage").Shared.Config.ItemConfig).KunaiBlast
local Slow={}
function Slow.multiplier(model: Model, now: number): number
 local deadline=model:GetAttribute("KunaiSlowUntil")
 return if typeof(deadline)=="number" and deadline>now then blast.SpeedMultiplier else 1
end
return Slow
