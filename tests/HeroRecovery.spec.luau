--!strict
local Recovery = require("../src/shared/Game/HeroRecovery")
local values = {MaxMana=1000,ManaRegen=10,RestMana=4,RestHealth=3,Strength=20,Recovery=1}
local config = {BaseHealthRegen=2,HealthRegenPerStrength=.1}
local m:any = {GetAttribute=function(self:any,key:string) return self[key] end}
assert(Recovery.health(m,values,config,5)==8)
assert(Recovery.mana(m,values,5)==14)
m.SpiritUntil=9
m.ReceiverUntil=9
m.ItemCombatUntil=9
assert(Recovery.mana(m,values,5)==6.25)
assert(Recovery.health(m,values,config,5)==5)
m.Arena=true
m.ArenaGearRegen=5
m.ArenaCombat=9
-- The higher arena rate replaces the ordinary rate. It never stacks.
assert(Recovery.mana(m,values,5)==22.5)
assert(Recovery.mana(m,values,10)==159)
m.SusanooForm=1
assert(Recovery.mana(m,values,5)==6.25)
print("PASS hero HP/MP regeneration, rest, debuff, protected form")
