--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local blast=require(game:GetService("ReplicatedStorage").Shared.Config.ItemConfig).KunaiBlast
local Slow={}
function Slow.multiplier(model: Model, now: number): number
 local deadline=model:GetAttribute("KunaiSlowUntil")
 local dispel=model:GetAttribute("DispelSlowUntil")
 if typeof(dispel)=="number" and dispel>now then return Balance.DispelSpeed end
 return if typeof(deadline)=="number" and deadline>now then blast.SpeedMultiplier else 1
end
return Slow
