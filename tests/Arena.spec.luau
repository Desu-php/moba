--!strict
local A=require("../src/shared/Game/ArenaRules")
local Roster=require("../src/shared/Game/MatchRoster")
local Match=require("../src/shared/Game/MatchState")
local Gear=require("../src/shared/Game/EquipmentRules")
local Rewards=require("../src/shared/Game/RewardRules")
local Ledger=require("../src/shared/Game/RewardLedger")
assert(#A.Scrolls==6 and A.Scrolls[A.RefreshScroll]=="Обновление")
assert(A.Scrolls[A.HealScroll]=="Исцеление")
local lobby=Roster.new({"Blue","Red"},5)
for i=1,10 do assert(Roster.join(lobby,i)) end
assert(not Roster.setMode(lobby,2,"Arena"))
assert(Roster.setMode(lobby,1,"Arena"))
Roster.lock(lobby)
assert(not Roster.setMode(lobby,1,"Classic"))
local ids,rows,players={},{},{}
for i=1,10 do
 local id=A.team(i)
 table.insert(ids,id)
 table.insert(rows,{id=i,k=0,d=0,damage=0,best=0,streak=0,last=-100,combo=0})
 table.insert(players,{userId=i,teamId=id,active=true,alive=true,inRange=true})
end
local match=Match.new(ids)
for i=1,10 do for j=1,10 do assert(Match.enemy(match,ids[i],ids[j])==(i~=j)) end end
assert(A.Duration==600 and A.radius(2)==70 and A.radius(3)==70 and A.radius(4)==100 and A.radius(7)==130)
assert(A.zone(100,100)==100 and A.zone(100,30)==85 and A.zone(100,0)==70)
assert(A.respawn(61)==4 and A.respawn(60)==2 and A.interval(181)==40 and A.interval(180)==25)
assert(A.regen(true,false)==.04 and A.regen(false,false)==.15 and A.regen(false,true)==0)
local arena={GetAttribute=function(_,key) return if key=="Arena" then true else nil end}
assert(Gear.price(arena,"DragonFlames",100)==30 and Gear.price(nil,"DragonFlames",100)==100)
for _,key in {"ObitoPhase","Susanoo","MadaraSusanoo","ItachiRibs","PerfectSusanoo","KakashiKamui","ObitoDimension","ObitoVortex","ObitoShuriken"} do assert(Gear.price(arena,key,100)==100) end
for _,key in {"NejiEye","KakashiMangekyo","ObitoEye","ItachiEye","MadaraEye","Sharingan"} do
 assert(Gear.price(arena,key,20)==0 and Gear.price(nil,key,20)==20)
end
assert(A.stun(1)==1 and A.stun(2)==.6 and A.stun(3)==.3 and A.stun(4)==0)
assert(not A.rank(rows))
local first=rows[1]
A.kill(first,1);A.kill(first,7);A.kill(first,13.1)
assert(first.combo==1 and first.best==3 and A.rank(rows)==1 and A.hunted(rows)==1)
rows[2].k=3;rows[2].d=1;rows[2].damage=500
assert(A.rank(rows)==1 and not A.hunted(rows))
first.d=1;assert(A.rank(rows)==2)
first.damage=500;assert(A.rank(rows)==nil)
local reward={Gold=0,XP=0}
local start=os.clock()
for n=1,10000 do
 local l=Ledger.new()
 for i=1,9 do Ledger.record(l,{userId=i,teamId=ids[i]},ids[10],n) end
 local ok,last,assist=Ledger.claim(l,n,10)
 assert(ok and last and last.userId==9 and #assist==8)
 assert(not Ledger.claim(l,n,10))
 local grants=Rewards.plan({kind="Hero",teamId=ids[10],victimUserId=10,killer=last,assists=assist},players,nil,reward,reward,true)
 assert(grants[9].Kills==1 and grants[10].Deaths==1 and grants[1].Assists==1)
 A.kill(rows[9],n);A.rank(rows)
end
print("Arena PASS | 10 players, 10000 ledger + leaderboard cycles",os.clock()-start)
