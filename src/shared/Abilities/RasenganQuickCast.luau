--!strict
-- A requested final technique expands into the existing authoritative casts.
local Kcm=require("./KcmRasenganRules")
local R={}
function R.isKcmFinish(id:string):boolean
 return Kcm.isBranch(id) or id=="MiniRasenshuriken"
end
-- The last step opens targeting only. The player still chooses where to strike.
function R.isAimStep(id:string):boolean
 return id=="PlanetaryRasenganAim" or id=="SageRasenganStrike" or id=="ChoOdama"
end
function R.rank(id:string):number
 return if id=="Rasengan" or id=="SageRasenganStrike" or R.isKcmFinish(id) then 1 elseif id=="Odama" or id=="ChoOdama" then 2 else 3
end
function R.variant(id:string,sage:boolean,kcm:boolean):string
 if id=="Odama" and kcm then return "KcmRasenganBook" end
 if id=="Rasenshuriken" and sage then return "SageShurikenBook" end
 if id=="SageRasenshuriken" then return "Rasenshuriken" end
 return id
end
function R.plan(current:string,wanted:string,sage:boolean,kcm:boolean):{string}?
 if wanted=="SageRasenganStrike" or wanted=="ChoOdama" then
  if not sage or kcm then return nil end
  local steps=R.plan(current,if wanted=="ChoOdama" then "Odama" else "Rasengan",sage,kcm)
  if steps then table.insert(steps,wanted) end
  return steps
 end
 if R.isKcmFinish(wanted) then
  if not kcm then return nil end
  if wanted=="PlanetaryRasengan" then
   if current==wanted then return {"PlanetaryRasenganAim"} end
   if current=="" then return {"Rasengan",wanted,"PlanetaryRasenganAim"} end
   if Kcm.compatible(wanted,current) then return {wanted,"PlanetaryRasenganAim"} end
   return nil
  end
  if current=="" then return {"Rasengan",wanted} end
  if wanted=="MiniRasenshuriken" then
   if current=="Rasengan" or current=="KcmRasenganBook" or current=="PlanetaryRasengan" then return {wanted} end
  elseif Kcm.compatible(wanted,current) then return {wanted} end
  return nil
 end
 if wanted~="Rasengan" and wanted~="Odama" and wanted~="Rasenshuriken" and wanted~="RasenRenShuriken" then return nil end
 if wanted=="RasenRenShuriken" and not sage then return nil end
 if current==R.variant(wanted,false,kcm) then return {} end
 local steps:{string}={}
 if current=="" then table.insert(steps,"Rasengan");current="Rasengan" end
 if wanted=="Rasengan" then return if current=="Rasengan" then steps else nil end
 if wanted=="Odama" then
  if current~="Rasengan" then return nil end;table.insert(steps,"Odama");return steps
 end
 if current=="Rasengan" or current=="Odama" or current=="KcmRasenganBook" then
  table.insert(steps,"Rasenshuriken");current=if sage then "SageShurikenBook" else "Rasenshuriken"
 end
 if current=="SageShurikenBook" and sage then table.insert(steps,if wanted=="RasenRenShuriken" then wanted else "SageRasenshuriken")
 elseif current~="Rasenshuriken" or wanted=="RasenRenShuriken" then return nil end
 return steps
end
return table.freeze(R)
