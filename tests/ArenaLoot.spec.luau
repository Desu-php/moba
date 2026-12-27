--!strict
local L=require("../src/shared/Game/ArenaLoot")
local A=require("../src/shared/Game/ArenaRules")
local G=require("../src/shared/Game/EquipmentRules")
local catalog=require("../src/shared/Config/ItemConfig").Items
local n=0
for id,tier in L.Tier do
 local item=assert(catalog[id],id)
 assert(item.Permanent and not item.Supply and not item.Throw and not item.Farm and not item.Stack,id)
 assert((tier==5)==(item.Legendary==true))
 assert(L.expiry(id,12,true)==(if tier==5 then math.huge else 72))
 assert(L.expiry(id,12,false)==(if tier==5 then math.huge else 57))
 n+=1
end
for _,id in {"March","Banner","Oath","Hunt","WildFire","HealingPotion","IronBlade","Herbs"} do assert(not L.Tier[id]) end
assert(L.First==15 and L.Interval==30 and L.Events[1]==300 and L.Events[2]==480 and L.Warning==10)
for i,expected in {{50,35,15,0},{20,35,35,10},{5,20,45,30},{0,10,40,50}} do
 for _,offset in {0,if i==4 then 59 else 179} do
  local counts={0,0,0,0}
  for roll=1,100 do counts[L.tier((i-1)*180+offset,roll)]+=1 end
  for t,v in expected do assert(counts[t]==v) end
 end
end
for players=2,10 do
 local count=if players<=3 then 1 elseif players<=6 then 2 else 3
 local cap=count*2+1
 assert(L.wave(players,0)==count and L.wave(players,cap)==0 and L.wave(players,cap-1)==1)
end
local profile={Owned={},ReadyAt={},RefundUntil={}}
local other={Owned={},ReadyAt={},RefundUntil={}}
L.change(profile,nil,"AsuraBlade",nil)
profile.ReadyAt.AsuraBlade=121
local cd=L.change(profile,"AsuraBlade","RikudoArmor",101)
assert(cd==121 and not profile.Owned.AsuraBlade and not profile.ReadyAt.AsuraBlade)
assert(profile.Owned.RikudoArmor and profile.ReadyAt.RikudoArmor==101)
L.change(other,nil,"AsuraBlade",cd)
assert(other.ReadyAt.AsuraBlade==121 and L.change(other,"AsuraBlade",nil,nil)==121 and not next(other.Owned))
local attrs:any={Arena=true,ItemSaving=20,ItemHaste=10}
local m={GetAttribute=function(_,key) return attrs[key] end}
assert(A.cooldown(m,20)==9 and A.deadline(m,100,120)==109)
assert(G.price(m,"DragonFlames",100)==24 and G.price(m,"KakashiKamui",100)==100)
for _,key in {"ObitoPhase","ObitoRealm","KakashiDimension","CombatDisabled","KakashiBuried"} do
 attrs[key]=true;assert(not L.canTake(m));attrs[key]=nil
end
assert(L.canTake(m))
attrs.Arena=false
assert(not L.canTake(m) and G.price(m,"DragonFlames",100)==80 and A.cooldown(m,20)==20)
print("PASS ArenaLoot",n,"items, 4 distributions, 9 lobby sizes, cooldown transfer, pricing")
