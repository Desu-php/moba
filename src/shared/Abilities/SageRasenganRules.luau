--!strict
-- Naruto Legend 1.7A FIX20.3: A0I2 / A0HO / A0HT / A0I3 / A0HU.
local R={BookDuration=59,ChoWindow=9,ChoLevel=16}
-- A0I2/A0HO omit native amcs: zero EXTRA mana is an explicit port policy.
R.Costs={SageRasenganStrike=0,ChoOdama=0,SageRasenshuriken=200,RasenRenShuriken=500} :: {[string]:number}
R.Cooldowns={SageRasenganStrike=10,ChoOdama=40,SageRasenshuriken=60,RasenRenShuriken=60} :: {[string]:number}
function R.isBranch(id:string):boolean return R.Costs[id]~=nil end
function R.isShuriken(id:string):boolean return id=="Rasenshuriken" or id=="RasenRenShuriken" end
function R.allowed(id:string,variant:string,phase:string,now:number,ready:number,expires:number,level:number,sage:boolean):boolean
 if not sage or phase=="Consumed" or now>=expires then return false end
 if id=="SageRasenganStrike" then return variant=="Rasengan" and now>=ready end
 if id=="ChoOdama" then return variant=="Odama" and level>=16 and now>=ready and now<ready+9 end
 return (id=="SageRasenshuriken" or id=="RasenRenShuriken") and variant=="SageShurikenBook"
end
return table.freeze(R)
