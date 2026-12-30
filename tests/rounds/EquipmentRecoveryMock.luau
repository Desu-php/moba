--!nocheck
-- Appended to the common player, progression and recovery harness by run-reconnect.ps1.
Shared.Config.BalanceConfig = {}
local function typeof(obj)
	return if type(obj)=="table" and obj.IsA then "Instance" else type(obj)
end
local gear = (function()
-- MODULE EquipmentEffects
end)()
services.EquipmentEffects.capture = gear.capture
services.EquipmentEffects.resume = gear.resume
local fighters = {}
services.FighterStateService.GetAll = function() return fighters end
function Players:GetPlayerFromCharacter(m) return m.owner end

local function enemy(life)
	local target = object({EntityKind="Hero", RoundId=active.roundId, LifeId=life})
	fighters[target] = {humanoid={Health=500}}
	return target
end
local first, second = enemy(31), enemy(32)
local serial = 0
local function enter(saved)
	local player = join(9)
	if saved then assert(Resume.restore(player,saved,active.roundId)) end
	local m = spawn(player,900,450)
	serial += 1
	m.owner = player
	m:SetAttribute("EntityKind","Hero")
	m:SetAttribute("LifeId",serial)
	Resume.update()
	assert(not m:GetAttribute("Restoring"))
	return m
end

local hero = enter()
for _, id in {"BlackReceiver","GateGloves","MuteClaws"} do
	assert(Progression.Equip(hero.owner,id))
end
gear.contact(hero,first,false,true,now)
gear.contact(hero,first,true,false,now)
now += 1
gear.contact(hero,second,false,true,now)
gear.contact(hero,first,true,false,now)
local saved = leave(hero.owner,true)
local memory = saved.life.gear
assert(memory.lastLife==31 and memory.strikes==2 and memory.gloves==2)
assert(memory.receivers[31]==115 and memory.receivers[32]==116)
for life in memory.receivers do assert(type(life)=="number") end

now = 102
hero = enter(saved)
assert(gear.tempo(hero,hero.hp,0,now)==16)
gear.contact(hero,first,true,false,now)
assert(gear.tempo(hero,hero.hp,0,now)==24 and first:GetAttribute("ItemSilenceUntil")==103.5)
assert(Progression.Get(hero.owner).ReadyAt.MuteClaws==127)
print("PASS living reconnect keeps same-target attack chains and triggers the third strike once")

now = 106
hero = enter(leave(hero.owner,false))
assert(gear.tempo(hero,hero.hp,0,now)==0)
gear.contact(hero,first,false,true,now)
gear.contact(hero,second,false,true,now)
assert(first:GetAttribute("ReceiverUntil")==104 and second:GetAttribute("ReceiverUntil")==105)
now = 115
saved = leave(hero.owner,true)
assert(not saved.life.gear.receivers[31] and saved.life.gear.receivers[32]==116)
hero = enter(saved)
gear.contact(hero,first,false,true,now)
gear.contact(hero,second,false,true,now)
assert(first:GetAttribute("ReceiverUntil")==119 and second:GetAttribute("ReceiverUntil")==105)
assert(Progression.Get(hero.owner).ReadyAt.MuteClaws==127)
print("PASS repeated returns keep independent Black Receiver deadlines and expire old stacks")

now = 128
gear.contact(hero,first,true,false,now)
gear.contact(hero,first,true,false,now)
saved = leave(hero.owner,false)
first:SetAttribute("LifeId",33)
first:SetAttribute("ItemSilenceUntil",nil)
now = 129
hero = enter(saved)
assert(gear.tempo(hero,hero.hp,0,now)==0)
gear.contact(hero,first,true,false,now)
gear.contact(hero,first,false,true,now)
assert(gear.tempo(hero,hero.hp,0,now)==8 and not first:GetAttribute("ItemSilenceUntil"))
assert(first:GetAttribute("ReceiverUntil")==133)
gear.contact(hero,first,true,false,now)
hero = enter(leave(hero.owner,true))
gear.contact(hero,second,true,false,now)
assert(gear.tempo(hero,hero.hp,0,now)==8 and not second:GetAttribute("ItemSilenceUntil"))
print("PASS respawned enemies and different targets cannot inherit a previous attack chain")

-- The two reverse calls are bound once. No lazy require of hero modules on hit.
local reflected, refreshed, later = 0, 0, nil
gear.bindCombat(function(target)
	assert(target==first)
	refreshed+=1
end,function(source,at)
	assert(source==hero and at==now)
	reflected+=1
end)
task.delay=function(duration,callback) assert(duration==2); later=callback end
first.Parent=workspace
hero:SetAttribute("BlinkStrikeUntil",now+1)
gear.contact(hero,first,true,false,now)
assert(refreshed==1 and first:GetAttribute("BlinkSlowUntil")==now+2)
later()
assert(refreshed==2)
local other=join(8)
assert(Progression.Equip(other,"Yata"))
first.owner=other
first:SetAttribute("TeamId","Red")
function first:IsA(name) return name=="Model" end
assert(gear.block(hero,first,"ItachiBind",now))
assert(not gear.block(hero,first,"ItachiBind",now) and reflected==1)
print("PASS blink slows and refreshes at expiry, illusion reflected once per Yata cooldown")
