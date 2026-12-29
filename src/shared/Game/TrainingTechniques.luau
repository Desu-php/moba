--!strict
-- The planner only reads the caster and the currently visible target. It
-- never predicts enemy inputs or inspects a clone's owner, kit or cooldowns.
local Guy = require("../Abilities/GuyDefinitions")
local Neji = require("../Abilities/NejiDefinitions")
local Zabuza = require("../Abilities/ZabuzaDefinitions")
local Learning = require("../Abilities/HeroAbilityProgression")
local studs = require("../Abilities/WorldUnits").toStuds
local Gear = require("./EquipmentRules")
local Identity = require("./CloneIdentity")
local definitions:{[string]:any} = {Guy=Guy,Neji=Neji,Zabuza=Zabuza}
local follow:{[string]:string} = {
	GuyNunchaku="GuySenpu", GuyGate="GuyOmote", GuyOmote="GuySenpu",
	NejiEye="Neji64", Neji64="NejiBurst",
	ZabuzaMist="ZabuzaDragon", ZabuzaDragon="ZabuzaWave",
}
local Plan = {}

local function usable(b:any,id:string,heroTarget:boolean,distance:number,gap:number,now:number):boolean
	local m,profile,hero=b.model,b.profile,b.spec.hero
	local kit=definitions[hero]
	local spell=kit.Spells[id]
	local rank=profile.Learned[spell.line] or 0
	if rank<1 or not Learning.unlocked(hero,id,profile.Level)
		or (m:GetAttribute("Ready_"..id) or 0)>now then return false end
	-- Aim at the target's current location. Only a unit-targeted technique
	-- can use the extra reach of a large combat body.
	if spell.target=="Enemy" and gap>studs(spell.range) then return false end
	if spell.target=="Point" then
		local range=if hero=="Guy" then Guy.range(id,rank) else spell.range
		if distance>studs(range) then return false end
	end
	if hero=="Guy" then
		local gate=m:GetAttribute("GuyGate") or 0
		if not Guy.available(id,gate,profile.Learned.GuyGate or 0,0) then return false end
		if id=="GuyGate" then
			-- Open the first gate for Lotus. Never advance into another
			-- form implicitly or take recoil in a losing trade.
			if not heroTarget or gate~=0 or gap>studs(Guy.Spells.GuyOmote.range)
				or (m:GetAttribute("Ready_GuyOmote") or 0)>now then return false end
		end
		if id=="GuyGate" or id=="GuyOmote" then
			local _,recoil=Guy.damage("GuyOmote",b.values.Strength,rank,1)
			if not heroTarget or b.hp.Health-recoil<=b.hp.MaxHealth*.25 then return false end
		elseif id=="GuyNunchaku" and (distance>28 or m:GetAttribute("GuyNunchakuBonus")) then return false
		elseif id=="GuySenpu" and not heroTarget and distance>14 then return false end
	elseif hero=="Neji" then
		if id=="NejiEye" and (m:GetAttribute("NejiEye") or distance>28) then return false end
		if id=="Neji64" and not heroTarget then return false end
		if id=="NejiBurst" and distance>studs(spell.radius) then return false end
	elseif hero=="Zabuza" then
		if id=="ZabuzaMist" and (m:GetAttribute("ZabuzaMist") or distance>studs(spell.radius)) then return false end
		if id=="ZabuzaPrison" and not heroTarget then return false end
	end
	return b.pool.mana>=Gear.price(m,id,kit.cost(id,rank,false))
end

function Plan.pick(b:any,enemy:any,distance:number,gap:number,now:number):(string?,string?)
	local heroTarget=Identity.targetKind(enemy)=="Hero"
	local combo=b.combo
	local priority=if combo and combo.target==enemy and combo.life==enemy:GetAttribute("LifeId")
		and now<=combo.expires then follow[combo.id] else nil
	local kit=definitions[b.spec.hero]
	if priority and table.find(b.spec.spells,priority) and usable(b,priority,heroTarget,distance,gap,now) then
		return priority,kit.Spells[priority].target
	end
	for _,id in b.spec.spells do
		if id~=priority and usable(b,id,heroTarget,distance,gap,now) then return id,kit.Spells[id].target end
	end
	return nil,nil
end

return table.freeze(Plan)
