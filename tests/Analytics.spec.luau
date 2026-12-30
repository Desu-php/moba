--!strict
local Core=require("../src/server/Services/AnalyticsCore")
local Combat=require("../src/server/Services/CombatMetrics")
local guid="3F8BA2A4-DA6A-4FED-999C-13B70542FA44"
local other="212CA2A4-DA6A-4FED-999C-13B70542FA22"
local names=0
for name in Combat.names do assert(not (Core.metrics :: {[string]:boolean})[name]);names+=1 end
for _ in Core.metrics :: {[string]:boolean} do names+=1 end
assert(names<=100)
assert(Core.format("Arena",2,false)=="Arena2" and Core.format("Arena",8,false)=="Arena8")
assert(Core.format("SingleLane",10,false)=="SingleLane10" and Core.format("SingleLane",2,true)=="SingleLane2Bots")
assert(Core.format("Arena",4,true)=="Arena4Bots" and Core.format("Classic",6,false)=="Village")
local first=Core.open(guid,100,nil)
assert(Core.open(other,103,Core.pack(first,"Party")).new==nil)
local sent:{any}={}
local adapter=Core.new(57,function(_p,e) table.insert(sent,e) end,function() return true end,Combat.names)
local function step(i:number) adapter.funnel(true,first,"Onboarding",i,nil,nil) end
Core.advance(first,2,step)
assert(first.step==0)
for i=1,6 do Core.advance(first,i,step) end
assert(#sent==0)
Core.identify(first,true,step)
Core.identify(first,true,step)
assert(#sent==6)
first.format=Core.format("Arena",8,false)
first.device="Phone"
first.search=115
local trace=Core.pack(first,"Party")
local nextVisit=Core.open(other,121,trace)
assert(nextVisit.id==guid and nextVisit.origin==100 and nextVisit.search==115 and nextVisit.device=="Phone")
assert(nextVisit.new and nextVisit.step==6)
first=nextVisit
for i=6,11 do Core.advance(first,i,step);Core.advance(first,i,step) end
assert(#sent==11)
for i,e in sent do assert(e.step==i and e.kind=="Funnel" and #e.fields==3) end
assert(Core.open(other,130,{"not-an-id",120,1,2,"Arena2","Match"}).id==other)
assert(Core.open(other,130,{guid,120,1,2,"name","Match"}).id==other)
assert(Core.open(other,130,{guid,120,1,2,"Arena2","Match","ChatText"}).device=="Other")
assert(Core.open(other,100000,trace).id==other)
assert(Core.once(first,"result") and not Core.once(first,"result"))
for i=1,300 do Core.once(first,"m"..i) end
assert(#first.recent<=96)
local permits=0
for _=1,100 do if Core.accept(first,101) then permits+=1 end end
assert(permits==10 and Core.accept(first,102))
local limit=Core.limiter()
for i=1,119 do assert(limit(30,1,false)) end
assert(not limit(31,1,false))
for i=1,21 do assert(limit(32,1,true)) end
assert(not limit(89,1,true) and limit(90,1,true))
local bad=Core.new(57,function() error("offline") end,function() return true end,Combat.names)
bad.custom(true,first,"Pick",1,"Guy")
assert(bad.errors==1 and bad.sent==0)
local count=#sent
adapter.custom(true,first,"PlayerName",1,nil)
adapter.custom(true,first,"Win",0/0,nil)
adapter.custom(true,first,"Win",math.huge,nil)
adapter.custom(true,first,"Win",1,"1234567")
adapter.custom(true,first,"Win",1,"free text")
adapter.coins(true,first,-4,5,true)
adapter.funnel(true,first,"NewFunnel",1,guid,nil)
adapter.funnel(true,first,"Transfer",2,"bad",nil)
assert(#sent==count)
adapter.coins(true,first,75,120,false)
adapter.coins(true,first,45,75,true)
assert(sent[count+1].value==75 and sent[count+2].spent and sent[count+2].balance==75)
print("PASS analytics schema, "..names.." names, session handoff, ordering, budget, privacy, faults")
