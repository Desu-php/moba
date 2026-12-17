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
 local finish=if id=="PlanetaryRasengan" then id..",PlanetaryRasenganAim" else id
 check("",id,false,true,"Rasengan,"..finish)
 check("Rasengan",id,false,true,finish)
 check("",id,false,false,nil)
 check("Rasenshuriken",id,true,true,nil)
 check("KcmRasenganBook",id,false,true,if id=="RasenKyugan" or id=="RasenRampage" then nil else finish)
end
check("PlanetaryRasengan","MiniRasenshuriken",false,true,"MiniRasenshuriken")
check("PlanetaryRasengan","PlanetaryRasengan",false,true,"PlanetaryRasenganAim")
check("","SageRasenganStrike",true,false,"Rasengan,SageRasenganStrike")
check("Rasengan","SageRasenganStrike",true,false,"SageRasenganStrike")
check("Odama","SageRasenganStrike",true,false,nil)
check("","ChoOdama",true,false,"Rasengan,Odama,ChoOdama")
check("Rasengan","ChoOdama",true,false,"Odama,ChoOdama")
check("Odama","ChoOdama",true,false,"ChoOdama")
for _,id in {"ChoOdama","SageRasenganStrike"} do
 check("",id,false,false,nil)
 check("",id,true,true,nil)
 check("Rasenshuriken",id,true,false,nil)
 assert(R.isAimStep(id))
end
assert(R.isAimStep("PlanetaryRasenganAim") and not R.isAimStep("PlanetaryRasengan"))
assert(R.rank("ChoOdama")==2 and R.rank("SageRasenganStrike")==1)
check("","Unknown",true,false,nil)
assert(R.variant("Rasenshuriken",true,false)=="SageShurikenBook");n+=1
assert(R.variant("Odama",false,true)=="KcmRasenganBook");n+=1
print("PASS RasenganQuickCast: "..n.." routes")
