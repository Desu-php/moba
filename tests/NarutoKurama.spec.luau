--!strict
local F=require("../src/shared/Abilities/NarutoKuramaState")
local Kcm=require("../src/shared/Abilities/NarutoKcmState")
local D=Kcm.configure(require("../src/shared/Abilities/NarutoKcmConfig"))
local Layers=require("../src/shared/Abilities/StatLayers")
local n=0
local function check(name: string,ok: boolean) assert(ok,name); n+=1 end
local function ctx(): F.Context return {level=21,alive=true,canCast=true,kcm=false,chakra=2500} end
local function new(): F.State return F.new("a",1,1,0) end
local c=ctx(); local s=new(); c.level=20
check("level21 unlock",select(2,F.request(s,0,c))=="Level" and s.active==nil)
c=ctx(); c.chakra=2499
check("not ordinary mana resource",select(2,F.request(s,0,c))=="Chakra" and s.cooldownAt==0)
c=ctx(); c.kcm=true; check("cannot enter in activeKCM",select(2,F.request(s,0,c))=="Form")
c=ctx(); c.alive=false; check("death denied",select(2,F.request(s,0,c))=="Busy")
c=ctx(); c.canCast=false; check("busy denied",select(2,F.request(s,0,c))=="Busy")
c=ctx(); local ok,reason,cost=F.request(s,0,c)
check("entry exact2500",ok and reason=="Accepted" and cost==2500)
check("native duration30 CD160",s.active~=nil and s.active.expiresAt==30 and s.cooldownAt==160)
F.update(s,25,true); check("25 is polling start not lifetime",F.isActive(s) and F.isLocked(s))
F.update(s,29.999,true); check("no early expiry",F.isActive(s))
local events=F.update(s,30,true); check("native30 teardown release",#events==2 and events[1].kind=="Exited" and events[2].kind=="Released" and not F.isLocked(s))
check("cleanup once",#F.update(s,31,true)==0)
check("CD still160 after formend",select(2,F.request(s,159.99,c))=="Cooldown")
check("recast at160",F.request(s,160,c))
s=new(); F.request(s,0,c); check("wrong buff callback stale",not F.buffRemoved(s,2))
F.update(s,5,true); F.buffRemoved(s,1); events=F.update(s,5,true)
check("early removal stops effectiveform",not F.isActive(s) and F.isLocked(s) and #events==1)
F.update(s,24.999,true); check("release stillwaits25",F.isLocked(s))
events=F.update(s,25,true); check("release at25 after earlybuffgone",not F.isLocked(s) and #events==1 and events[1].kind=="Released")
s=new(); F.request(s,0,c); events=F.update(s,2,false)
check("safe immediate death cleanup",not F.isLocked(s) and #events==2 and s.cooldownAt==160)
F.newLife(s,1,2,3); check("respawn preserves CD",s.life==2 and s.cooldownAt==160)
F.newLife(s,2,3,4); check("newepoch resets CD",s.epoch==2 and s.cooldownAt==0)
s=new(); F.request(s,0,c)
check("realroll above12 no proc",not F.attackStart(s,0,12.001,false,true,1,2,3) and s.blockedUntil==0)
check("illusion denied",not F.attackStart(s,0,1,true,true,1,2,3))
check("air swing no admitted target",not F.attackStart(s,0,1,false,false,1,2,3))
check("invalid roll rejected",not F.attackStart(s,0,0/0,false,true,1,2,3))
check("threshold12 inclusive",F.attackStart(s,0,12,false,true,1,2,3) and s.blockedUntil==.7)
check("success suppression no anotherproc",not F.attackStart(s,.1,1,false,true,20,20,20))
local p,damage=F.claimProc(s,.199,1000); check("not before.20",p==nil and damage==nil)
p,damage=F.claimProc(s,.2,2500)
check("snapshotcenter currentmaxHP",p~=nil and p.x==1 and p.y==2 and p.z==3 and damage==100)
check("claim once",F.claimProc(s,.2,2500)==nil)
check(".699 suppressed",not F.attackStart(s,.699,1,false,true,10,10,10))
check(".7 resets after successfulproc",F.attackStart(s,.7,1,false,true,4,5,6))
F.buffRemoved(s,1); check("late proc invalidated byremovedform",F.claimProc(s,1,1000)==nil)
s=new(); F.request(s,0,c); F.attackStart(s,0,1,false,true,0,0,0); F.newLife(s,1,2,.1)
check("newlife cancels pendingproc",F.claimProc(s,.2,1000)==nil)
local other=new(); check("perowner independent",not F.isActive(other))
local m=F.modifier(); local layers: Layers.Layers={Sage={health=300,armor=15,attack=50,speed=6},Items={health=80,armor=2,attack=7,speed=1}}
Layers.set(layers,"Kurama",{health=m.health,armor=m.armor,attack=m.attack,speed=m.speedWarcraft/16})
check("Ewar distinct raw profile",F.RawEwar.health==2800 and F.RawEwar.armor==20 and F.RawEwar.attack==100 and F.RawEwar.mana==1300)
check("rawdelta composition currentledger",Layers.sum(layers).health==2880 and Layers.sum(layers).attack==147)
Layers.set(layers,"Kurama",nil); check("Sage/items retained onexit",Layers.sum(layers).health==380 and Layers.sum(layers).attack==57)
local pool=D.new(0); pool.chakra=3000
check("shared ledger2500 spentonce",D.spend(pool,2500) and pool.chakra==500 and not D.spend(pool,2500))
check("negative nonfinite spends denied",not D.spend(pool,-1) and not D.spend(pool,0/0) and pool.chakra==500)
local rc: Kcm.Context={level=21,rank=1,hagoromo=false,alive=true,fullKurama=true,kuramaCooldown=true,sageRemaining=0,sageAuraPresent=false}
do
 local arena=table.clone(rc)
 arena.level=30
 arena.arenaCombatUntil=2
 local resource=D.new(0)
 local count=0
 for _,e in D.update(resource,3,arena) do if e.kind=="KuramaPulse" then count+=1 end end
 check("arena full form preserves pulses without regenerating Kurama chakra",count==3 and resource.chakra==600)
 arena.fullKurama=false
 D.update(resource,4,arena)
 check("arena rest resumes after full form during cooldown",resource.chakra==912)
end
local pulses=0; for _,e in D.update(pool,3,rc) do if e.kind=="KuramaPulse" then pulses+=1 end end
check("resourcephase pulses3 no20regen no40drain",pulses==3 and pool.chakra==500)
pool.chakra=3000; pulses=0; for _,e in D.update(pool,4,rc) do if e.kind=="KuramaPulse" then pulses+=1 end end
check("threshold suppresses passive",pulses==0 and pool.chakra==3000)
rc.fullKurama=false; check("script lock distinct from nativebuff",select(2,D.canEnter(pool,rc))=="KuramaLocked")
rc.kuramaCooldown=false; check("KCM restored onrelease",D.canEnter(pool,rc))
check("threehead native admission verified",F.Policy.ThreeHeadAdmission=="NativeANclZeroManaOwnedMeditationPair" and F.ThreeHead.Mana==0 and F.ThreeHead.RuntimeReady)
s=new(); F.request(s,0,c)
local pair: {F.Clone}={{id="first",owner="a",life=1,epoch=1,alive=true,mana=123,rawtype="nmbg"},{id="second",owner="a",life=1,epoch=1,alive=true,mana=234,rawtype="nmbg"}}
check("threehead unknown cost not free",select(2,F.consumeThreeHead(s,0,pair,100,nil))=="NativeCostUnknown" and s.threeHeadAt==0)
pair[2].alive=false; check("threehead alloralivepair",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Pair" and s.threeHeadAt==0)
pair[2].alive=true; pair[2].rawtype="nmdr"; check("ordinaryclones cannot be threehead pair",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Pair")
pair[2].rawtype="nmbg"; pair[2].life=2; check("threehead stalelife rejected",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Pair")
pair[2].life=1; pair[2].owner="b"; check("threehead foreignowner rejected",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Pair")
pair[2].owner="a"; pair[2].id="first"; check("threehead duplicatehandle rejected",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Pair")
pair[2].id="second"; check("threehead explicittestpolicy mana",select(2,F.consumeThreeHead(s,0,pair,16,17))=="Mana")
local accepted,detail,debit,plan=F.consumeThreeHead(s,0,pair,100,17)
check("threehead currentordinarymana notchakra",accepted and detail=="PolicyAccepted" and debit==17 and plan~=nil and plan.ordinaryMana==357 and plan.armor==10 and plan.attack==80)
check("threehead paircannot consumedtwice",select(2,F.consumeThreeHead(s,0,pair,100,17))=="Cooldown" and s.threeHeadAt==600)
F.newLife(s,1,2,1); check("threehead600 retainedsameepoch",s.threeHeadAt==600)
F.newLife(s,2,3,2); check("threeheadnewepoch resets",s.threeHeadAt==0)
s=new(); F.request(s,0,c); check("authoritative nativebuff observation",F.observeBuff(s,1,true))
check("observedbuff can persist beyond nominal30",#F.update(s,35,true)==0 and F.isActive(s) and F.isLocked(s))
F.observeBuff(s,1,false); check("observedbuff release after25plus",#F.update(s,35,true)==2 and not F.isLocked(s))
s=new(); F.request(s,0,c); s.threeHeadAt=600
local saved=F.balance(s)
local rejoined=F.new(s.owner,s.epoch,2,5,saved)
check("reconnect retains absolute cooldowns",rejoined.cooldownAt==160 and rejoined.threeHeadAt==600)
check("reconnect does not revive active form or proc",rejoined.active==nil and rejoined.blockedUntil==0)
check("reconnect rejects entry before retained cooldown",select(2,F.request(rejoined,5,c))=="Cooldown")
check("reconnect admits exact retained deadline",F.request(rejoined,160,c))
check("restored values do not alias old state",s.cooldownAt==160 and rejoined.cooldownAt==320)
local freshEpoch=F.new(s.owner,s.epoch+1,1,161)
check("new epoch starts fresh deadlines",freshEpoch.cooldownAt==0 and freshEpoch.threeHeadAt==0)
print("ALL PASS: "..n.." full Kurama lifecycle/proc/resource/retention checks")
