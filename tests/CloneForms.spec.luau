--!strict
local F=require("../src/shared/Abilities/CloneFormRules")
local D=require("../src/shared/Abilities/NarutoDefinitions")
local C=require("../src/shared/Abilities/CloneState")
local W=C.configure(D.Clones)
local normal=F.profile(false,0,false);assert(normal.rawtype=="Hpal" and normal.speed==270 and normal.range==50)
local sage=F.profile(true,0,false);assert(sage.form=="Sage" and sage.rawtype=="Hpal")
local k1,k2=F.profile(false,1,false),F.profile(false,2,false)
assert(k1.speed==320 and k1.attack==35 and k1.armor==5 and k1.cooldown==1.8 and k1.range==0)
assert(k2.speed==370 and k2.attack==60 and k2.armor==10 and k2.cooldown==1.8 and k2.range==0)
local kura=F.profile(true,2,true);assert(kura.rawtype=="Ewar" and kura.speed==375 and kura.attack==100 and kura.range==150)
assert(F.interval(2,46)==2/1.92 and F.interval(1.8,46)<F.interval(2,46))
assert(F.payload(true,"Rasengan")=="Rasengan")
for _,variant in {"Odama","Rasenshuriken","RasenRenShuriken","PlanetaryRasengan"} do
 assert(F.payload(true,variant)=="Odama" and F.payload(false,variant)==nil)
end
for _,variant in {"","KcmRasenganBook","SageShurikenBook","unknown"} do assert(F.payload(true,variant)==nil) end
assert(F.payload(true,"KcmRasenganBook",.99)=="Odama" and F.payload(true,"KcmRasenganBook",1)==nil)
local state=C.new("owner",1,1);local burst=W.begin(state,0,1,30,38);assert(burst)
local n=0
while state.burst and .31>=state.burst.nextAt do local clone=W.spawnOne(state,burst,.31,true,true);assert(clone);n+=1 end
assert(n==30 and state.burst==nil,"burst catches up to source .01s cadence")
assert(D.Clones.OutgoingMultiplier==.3 and D.Clones.IncomingMultiplier==20 and D.Clones.Lifetime==20)
print("PASS CloneForms: source form profiles, buff payload mapping, burst cadence and illusion lifetime")
