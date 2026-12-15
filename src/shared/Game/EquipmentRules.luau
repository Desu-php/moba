--!strict
-- Pure combat arithmetic shared with the shop comparison and balance tests.
local Rules={}
function Rules.technique(power:number,kind:string?):number
 if kind=="Attack" or kind=="Physical" or kind=="Reflected" or kind=="Fixed" or kind=="Tool" then return 1 end
 return 1+math.clamp(power,0,100)*(if kind=="Pure" then .005 else .01)
end
function Rules.critical(chance:number,roll:number):number
 return if roll<chance/100 then 1.65 else 1
end
function Rules.leech(dealt:number,drain:number,hero:boolean):number
 return dealt*drain*(if hero then .01 else .003)
end
function Rules.magic(resistance:number,breach:number):number
 return 1-math.clamp(resistance,0,100)*.01*(1-breach*.01)
end
-- Keep the native curve (including existing forms). Gear adds the same 4% physical
-- effective health per point on every hero, including item-derived agility.
function Rules.physical(native:number,gear:number,pierce:number,warcraft:boolean):number
 local factor=1-pierce*.01
 local natural=if warcraft and native<0 then 2-.94^(-native)
  else 1/(1+math.max(0,native)*factor*(if warcraft then .06 else .01))
 return natural/(1+.04*gear*factor)
end
function Rules.healing(model:any,now:number):number
 return if ((model:GetAttribute("WoundedUntil") or 0) :: number)>now then .6 else 1
end
function Rules.recovery(seconds:number,haste:number,spirit:boolean):number
 if seconds<1 then return seconds end
 return seconds*(1-math.min(.35,haste*.01+(if spirit then .1 else 0)))
end
return table.freeze(Rules)
