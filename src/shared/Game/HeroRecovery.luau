--!strict
-- Passive recovery per second for a hero, regardless of the input source.
-- Fountain pulses, kills and arena health pulses are settled by their services.
local Gear = require("./EquipmentRules")
local Arena = require("./ArenaRules")
local Recovery = {}

function Recovery.mana(model:any, stats:any, now:number):number
	if not model then return stats.ManaRegen end
	local rest = if stats.RestMana>0 and Gear.resting(model,now) then stats.RestMana else 0
	local penalty = if (model:GetAttribute("ReceiverUntil") or 0)>now then .5 else 1
	if model:GetAttribute("Arena") then
		local rate = Arena.regen((model:GetAttribute("ArenaCombat") or 0)>now,Arena.protected(model,now))
		if rate>0 then return (stats.MaxMana*rate+rest+(model:GetAttribute("ArenaGearRegen") or 0))*penalty end
	end
	local spirit = if (model:GetAttribute("SpiritUntil") or 0)>now then 1.25 else 1
	return (stats.ManaRegen+rest)*penalty*spirit
end

function Recovery.health(model:any, stats:any, config:any, now:number):number
	local rest = if stats.RestHealth>0 and Gear.resting(model,now) then stats.RestHealth else 0
	return (rest+config.BaseHealthRegen+config.HealthRegenPerStrength*stats.Strength+stats.Recovery)*Gear.healing(model,now)
end

return table.freeze(Recovery)
