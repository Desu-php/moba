--!strict
-- A0JW inherits ANcl Cost1=0/Rng1=500 in native 1.26 AbilityData.slk.
local R={Mana=0,Range=500,Radius=200,Cooldown=1,Duration=100,Strength=15,Agility=15,MoveMultiplier=1.10,SpellMultiplier=.65,CancelCooldown=2}
function R.request(request:number,last:number,now:number,ready:number,rank:number,alive:boolean,busy:boolean,distance:number):(boolean,string)
 if request~=request or request%1~=0 or request<=0 or request==math.huge or now~=now or now==math.huge or distance~=distance or distance<0 or distance==math.huge then return false,"Malformed" end
 if request<=last then return false,"Replay" end
 if not alive then return false,"Unavailable" end
 if rank<1 or rank>2 then return false,"Form" end
 if busy then return false,"Busy" end
 if now<ready then return false,"Cooldown" end
 if distance>R.Range then return false,"Range" end
 return true,"Accepted"
end
function R.spellDamage(amount:number,kind:string?):number
 -- Existing combat tags: Attack is physical, Pure explicitly bypasses defenses.
 return if kind=="Attack" or kind=="Pure" then amount else amount*R.SpellMultiplier
end
return table.freeze(R)
