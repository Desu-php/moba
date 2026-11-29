--!strict
-- A requested final technique expands into the existing authoritative casts.
local R={}
function R.variant(id:string,sage:boolean,kcm:boolean):string
 if id=="Odama" and kcm then return "KcmRasenganBook" end
 if id=="Rasenshuriken" and sage then return "SageShurikenBook" end
 if id=="SageRasenshuriken" then return "Rasenshuriken" end
 return id
end
function R.plan(current:string,wanted:string,sage:boolean,kcm:boolean):{string}?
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
