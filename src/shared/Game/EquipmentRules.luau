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
-- Only the fixed part of an activation is discounted. Upkeep, absorbed damage
-- and proportional costs never flow through this function.
function Rules.rate(model:any):number
 if not model then return 1 end
 local saving=model:GetAttribute("ItemSaving") or 0
 local scale=if model:GetAttribute("Arena")==true then .3 else 1
 local penalty=model:GetAttribute("ReceiverUntil") or 0
 return scale*(1-saving*.01)*(if penalty>0 and penalty>workspace:GetServerTimeNow() then 1.15 else 1)
end
local freeEye={MadaraEye=true,ItachiEye=true,NejiEye=true,Sharingan=true,Mangekyo=true,
 KakashiSharingan=true,KakashiMangekyo=true,ObitoEye=true,ObitoMangekyo=true}
local fullPrice={KakashiKamui=true,KakashiShelter=true,KakashiRescue=true,ObitoVortex=true,
 ObitoDimension=true,ObitoTravel=true,ObitoShuriken=true,KyuinDrain=true,ChakraAbsorb=true,
 SusanooBones=true,SusanooRibs=true,MadaraSusanoo=true,PerfectSusanoo=true,
 CompleteSusanoo=true,Susanoo=true,ItachiRibs=true,ItachiSusanoo=true,ObitoPhase=true,KyuinShield=true,
 ObitoGuardSelf=true,ObitoBarrier=true,NejiSpin=true}
function Rules.price(model:any,id:string,raw:number,maximum:number?):number
 if raw<=0 then return 0 end
 if model and model:GetAttribute("Arena")==true then
  if freeEye[id] then return 0 end
  if fullPrice[id] then return raw end
 end
 local rate=Rules.rate(model)
 if rate==1 then return raw end
 local max=maximum or (model and model:GetAttribute("MaxMana")) or 0
 local variable=if id=="PerfectSusanoo" then math.ceil(max*.25)
  elseif id=="CompleteSusanoo" then max*.25 elseif id=="ObitoPhase" then max*.005 else 0
 local fixed=math.max(0,raw-variable)
 return variable+math.ceil(fixed*rate-1e-7)
end
function Rules.budget(model:any,mana:number):number
 local rate=Rules.rate(model)
 return if rate==1 then mana else math.floor(mana)/rate+1e-7
end
function Rules.resting(model:any,now:number):boolean
 return now>=(model:GetAttribute("ItemCombatUntil") or 0)
end
function Rules.third(count:number): (number,boolean)
 return (count+1)%3,count==2
end
function Rules.shield(amount:number,remaining:number):(number,number)
 local blocked=math.min(math.max(amount,0),remaining)
 return amount-blocked,remaining-blocked
end
return table.freeze(Rules)
