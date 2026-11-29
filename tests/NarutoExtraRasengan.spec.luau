--!strict
local R=require("../src/shared/Abilities/NarutoExtraRasenganRules")
local Pulse=require("../src/shared/Abilities/RasenshurikenThrowRules")
local count=0
local function check(ok:boolean,name:string) assert(ok,name);count+=1 end
for _,id in {"MiniRasenshuriken","RasenshurikenEnlarge","PlanetaryRasenganAim"} do
 check(R.isAbility(id),id.." recognized")
 for _,phase in {"Preparing","Consumed","Expired"} do check(not R.allowed(id,"Rasenshuriken",phase,10,9,20,1,false),"only prepared charges admitted") end
 check(not R.allowed(id,"PlanetaryRasengan","Holding",20,9,20,1,false),"deadline exclusive")
 check(not R.allowed(id,"PlanetaryRasengan","Holding",8,9,20,1,false),"preparation cannot be skipped")
end
local variants:{string}={"Rasengan","KcmRasenganBook","PlanetaryRasengan","Odama","SageShurikenBook","RasenRenShuriken","Rasenshuriken"}
for rank=0,3 do
 for _,variant in variants do
  local eligible=(rank==1 or rank==2) and (variant=="Rasengan" or variant=="KcmRasenganBook" or variant=="PlanetaryRasengan")
  check(R.allowed("MiniRasenshuriken",variant,"Holding",10,9,20,rank,false)==eligible,"mini respects KCM book")
  check(R.allowed("PlanetaryRasenganAim",variant,"Holding",10,9,20,rank,false)==((rank==1 or rank==2) and variant=="PlanetaryRasengan"),"directed strike consumes only planetary")
 end
end
check(R.allowed("RasenshurikenEnlarge","Rasenshuriken","Holding",10,9,20,0,false),"ordinary enlargement works without KCM")
check(not R.allowed("RasenshurikenEnlarge","Rasenshuriken","Holding",10,9,20,0,true),"one enlargement per charge")
check(not R.allowed("RasenshurikenEnlarge","RasenRenShuriken","Holding",10,9,20,0,false),"paired has no Esc upgrade")
check(R.upgradeBase(false)==520 and R.upgradeBase(true)==600,"ordinary and sage Esc snapshots distinct")
for _,strength in {16,32,56,100} do
 check(math.abs(R.miniPulse(strength)*20-(200+strength*2))<.0001,"mini twenty pulses total")
 check(R.selfDamage(520,strength)==30*math.floor((520+4*strength)/87),"ordinary self damage snapshot")
 check(R.selfDamage(600,strength)==30*math.floor((600+4*strength)/87),"sage self damage snapshot")
 check(Pulse.pulse(strength)==math.floor((600+4*strength)/87),"upgrade does not invent new victim formula")
 check(R.aimDamage(strength)==350+4*strength,"planetary delayed damage")
end
check(R.travelSteps()==67,"mini checks old position before 30WC step; bounded max67")
check(R.Aim.Cost==0 and R.Aim.Cooldown==10 and R.Aim.Range==600,"explicit ACf3 object fields")
check(R.Mini.Cost==120 and R.Mini.Cooldown==60 and R.Mini.Range==2000,"explicit A0NJ object fields")
check(R.finite(1794079000) and R.allowed("MiniRasenshuriken","Rasengan","Holding",1794079000,1794078999,1794079015,2,false),"real Unix-sized server time admitted")
check(not R.finite(math.huge) and not R.finite(0/0),"nonfinite timestamps rejected")
print("ALL PASS: "..count.." additional Rasengan checks")
