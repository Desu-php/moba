--!strict
-- Naruto Legend 1.7a FIX20_3: A0HR book; A0HQ/A0HS/Aenw.
local cooldowns:{[string]:number}={PlanetaryRasengan=100,RasenRangan=100,RasenKyugan=30,RasenRampage=30}
local R={
 Cooldowns=cooldowns,
 -- Native SLK mana inheritance is absent from the extracted map. Explicit Roblox
 -- policy: no second debit after the paid preparation, pending native-data evidence.
 Cost=0,
}
function R.isBranch(id:string):boolean return R.Cooldowns[id]~=nil end
function R.compatible(id:string,variant:string):boolean
 if not R.isBranch(id) then return false end
 if id=="RasenKyugan" or id=="RasenRampage" then return variant=="Rasengan" end
 return variant=="Rasengan" or variant=="KcmRasenganBook"
end
function R.allowed(id:string,variant:string,phase:string,now:number,ready:number,expires:number):boolean
 return phase~="Consumed" and now>=ready and now<expires and R.compatible(id,variant)
end
function R.cooldownKey(id:string):string return if id=="RasenRampage" then "RasenKyugan" else id end
function R.damage(id:string,strength:number):number
 return if id=="RasenKyugan" or id=="RasenRampage" then 300+2*strength else 350+4*strength
end
return table.freeze(R)
