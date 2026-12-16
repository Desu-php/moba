--!nocheck
-- The CLI embeds the production receiver. Only the network, clock and Vector3 are doubles.
local P=require("../src/shared/Combat/NpcPacket")
local now=0
local os={clock=function() return now end}
local workspace={GetServerTimeNow=os.clock}
local task={spawn=function(f) f() end}
local V={}
local Vector3={new=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},V) end}
Vector3.zero=Vector3.new(0,0,0)
V.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
V.__index=function(t,k)
 if k=="Magnitude" then return math.sqrt(t.X^2+t.Y^2+t.Z^2) end
 if k=="Lerp" then return function(a,b,u) return Vector3.new(a.X+(b.X-a.X)*u,0,0) end end
end
local require=function(module) assert(module==P) return P end
local function receiver()
 local callbacks={}
 local state={WaitForChild=function(_,name)
  return {OnClientEvent={Connect=function(_,f) callbacks[name]=f end},FireServer=function() callbacks.ready=true end}
 end}
 local game={GetService=function() return {Shared={Combat={NpcPacket=P}},WaitForChild=function() return state end} end}
 local function loadClient()
-- CLIENT_MODULE
 end
 local client=loadClient()
 assert(callbacks.ready)
 return client, callbacks.NpcLife,callbacks.NpcMotion
end
local function model(id) return {GetAttribute=function() return id end} end
local dropped,stale,delivered=0,0,0
for peer=1,10 do
 now=0
 local client,life,receive=receiver()
 local id=7
 local queue={}
 for seq=1,1200 do
  if seq%10==peer%10 and seq<1200 then dropped+=1 continue end
  local b=P.new(seq,seq*83)
  P.write(b,0,if seq<=600 then id else id+65536,seq/32,0,0,2)
  table.insert(queue,{at=seq*83+180+((seq*61+peer*17)%221)-110,b=P.finish(b,1),seq=seq})
 end
 table.sort(queue,function(a,b) return a.at<b.at end)
 life(1,{id,2},{})
 local reused=false
 local last=-1
 for _,packet in queue do
  now=packet.at/1000
  if not reused and now>=601*.083 then
   life(601,{id+65536,2},{id})
   reused=true
   last=-1
  end
  receive(packet.b)
  delivered+=1
  local sample=client.sample(model(if reused then id+65536 else id))
  assert(sample.X>=last,"out-of-order packet rolled back motion")
  last=sample.X
  if reused then assert(client.sample(model(id)).X==0,"old generation resurrected") end
 end
 now+=.12
 assert(client.sample(model(id+65536)).X==1200/32)
 assert(client.stale>0)
 stale+=client.stale
 now+=1.6
 assert(client.sample(model(id+65536)).X==0)
 local repair=P.new(1225,now*1000)
 P.write(repair,0,id+65536,30,0,0,2)
 receive(P.finish(repair,1))
 assert(client.sample(model(id+65536)).X==30)
 life(1226,{},{id+65536})
 receive(P.finish(repair,1))
 assert(client.sample(model(id+65536)).X==0)
end
print("PASS 10 receivers, 180 +/- 110ms simulated delay, dropped/delivered/rejected",dropped,delivered,stale)
