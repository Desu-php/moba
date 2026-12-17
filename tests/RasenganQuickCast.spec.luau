--!strict
local R=require("../src/shared/Abilities/RasenganQuickCast")
local n=0
local function check(current:string,wanted:string,sage:boolean,kcm:boolean,expected:string?)
 local p=R.plan(current,wanted,sage,kcm);assert((if p then table.concat(p,",") else nil)==expected,current.." -> "..wanted);n+=1
end
check("","Rasengan",false,false,"Rasengan")
check("","Odama",false,false,"Rasengan,Odama")
check("","Rasenshuriken",false,false,"Rasengan,Rasenshuriken")
check("","Rasenshuriken",true,false,"Rasengan,Rasenshuriken,SageRasenshuriken")
check("","RasenRenShuriken",true,false,"Rasengan,Rasenshuriken,RasenRenShuriken")
check("Rasengan","Rasenshuriken",true,false,"Rasenshuriken,SageRasenshuriken")
check("Odama","Rasenshuriken",true,false,"Rasenshuriken,SageRasenshuriken")
check("SageShurikenBook","Rasenshuriken",true,false,"SageRasenshuriken")
check("SageShurikenBook","RasenRenShuriken",true,true,"RasenRenShuriken")
check("KcmRasenganBook","Rasenshuriken",false,true,"Rasenshuriken")
check("KcmRasenganBook","Odama",false,true,"")
check("RasenRenShuriken","RasenRenShuriken",true,false,"")
check("Rasenshuriken","Rasenshuriken",true,false,"")
check("Rasenshuriken","Odama",true,false,nil)
check("Rasenshuriken","RasenRenShuriken",true,false,nil)
check("","RasenRenShuriken",false,true,nil)
check("SageShurikenBook","RasenRenShuriken",false,false,nil)
for _,id in {"PlanetaryRasengan","RasenRangan","RasenKyugan","RasenRampage","MiniRasenshuriken"} do
 check("",id,false,true,"Rasengan,"..id)
 check("Rasengan",id,false,true,id)
 check("",id,false,false,nil)
 check("Rasenshuriken",id,true,true,nil)
 check("KcmRasenganBook",id,false,true,if id=="RasenKyugan" or id=="RasenRampage" then nil else id)
end
check("PlanetaryRasengan","MiniRasenshuriken",false,true,"MiniRasenshuriken")
check("","Unknown",true,false,nil)
assert(R.variant("Rasenshuriken",true,false)=="SageShurikenBook");n+=1
assert(R.variant("Odama",false,true)=="KcmRasenganBook");n+=1
print("PASS RasenganQuickCast: "..n.." routes")
