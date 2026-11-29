--!strict
local R=require("../src/shared/Abilities/NarutoComboRules")
local B=require("../src/shared/Abilities/KuramaBombRules")
local count=0
local function check(ok:boolean,label:string)assert(ok,label);count+=1 end
check(R.helperReady("Rasenshuriken","Holding",true,false),"Sage shuriken helper")
check(R.helperReady("RasenRenShuriken","Holding",true,false),"paired source B00L accepted")
for _,v in {"Rasengan","Odama","KcmRasenganBook","SageShurikenBook"} do check(not R.helperReady(v,"Holding",true,false),"no helper from book/rasengan "..v)end
check(not R.helperReady("Rasenshuriken","Preparing",true,false) and not R.helperReady("Rasenshuriken","Holding",false,false),"requires charge and Sage-technique ready")
check(not R.helperReady("Rasenshuriken","Holding",true,true),"full Kurama uses own combination")
check(R.CloneMana+R.HelperExtraMana==1000,"base200 plus800 source admission")
check(R.helperRadius(1)==555 and R.helperRadius(40)==750 and R.helperRadius(87)==750,"helper expanding source radius")
check(math.abs(R.helperDamage(56)*87-674)<1e-8,"helper total450+4STR")
check(math.abs(R.pairDamage(56,false)*130-924)<1e-8,"fallback total700+4STR")
check(math.abs(R.pairDamage(56,true)*130-1080)<1e-8,"two clones total800+5STR")
check(R.pairRadius(1)==697 and R.pairRadius(130)==1987,"pair source blast grows each tick")
check(R.headBombReady(10,10,false) and R.headBombReady(10,10.499,false),"head continuation window")
check(not R.headBombReady(10,10.5,false) and not R.headBombReady(10,10.1,true),"head timeout and one shot")
check(R.HeadCost==100 and R.HeadBombCost==200 and R.HeadCooldown==52.5 and R.HeadDuration==2.5,"private resource and source timeline")
check(B.damage(1420)==342 and B.damage(3920)==592,"head caster redirects to Naruto HP")
check(R.PairPrepare==1.5 and R.HelperPrepare==1.3,"source choreography")
check(R.HelperTicks*R.HelperTick==3.48 and R.PairTicks*R.PairTick==3.9,"bounded native periodic ticks")
print("ALL PASS: "..count.." Naruto combo checks")
