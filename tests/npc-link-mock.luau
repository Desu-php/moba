--!nocheck
-- Production sender, receiver, packet codec and visibility. CLI doubles for engine APIs.
local P=require("../src/shared/Combat/NpcPacket")
local Visibility=require("../src/shared/Combat/EnemyVisibility")
local clock=os.clock
local now=0
local os={clock=function() return now end}
local workspace={GetServerTimeNow=os.clock}
local task={spawn=function(f) f() end}
local V={}
local Vector3={new=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},V) end}
Vector3.zero=Vector3.new(0,0,0)
V.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
V.__index=function(t,k)
 if k=="Dot" then return dot end
 if k=="Magnitude" then return math.sqrt(t.X^2+t.Y^2+t.Z^2) end
 if k=="Lerp" then return function(a,b,u) return Vector3.new(a.X+(b.X-a.X)*u,0,0) end end
end
local require=function(module) assert(module) return module end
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

local reads=0
local function getAttribute(m,k) reads+=1 return m[k] end
local function setAttribute(m,k,v) m[k]=v end
local function isModel(_,name) return name=="Model" end
local function getPivot(m) return m.PrimaryPart end
local function body(x)
 local m={GetAttribute=getAttribute,SetAttribute=setAttribute,IsA=isModel,GetPivot=getPivot,Parent=true,RoundId=1}
 m.PrimaryPart={Position=Vector3.new(x,0,0),Parent=m}
 m.hp={Health=100}
 return m
end
local function server(onLife,onMotion)
 local function signal()
  return {Connect=function(s,f) s.fire=f end}
 end
 local players={PlayerRemoving=signal()}
 local game={GetService=function(_,name) assert(name=="Players") return players end,
  ReplicatedStorage={Shared={Combat={NpcPacket=P,EnemyVisibility=Visibility}}}}
 local metrics={calls=0,bytes=0,largest=0}
 function metrics.packet(size)
  metrics.bytes+=size
  metrics.largest=math.max(metrics.largest,size)
 end
 local script={Parent={SimulationMetrics=metrics}}
 local ready=signal()
 local Instance={new=function(name)
  return {OnServerEvent=ready,FireClient=if name=="RemoteEvent" then onLife else onMotion}
 end}
 local debug={profilebegin=function() end,profileend=function() end}
 local function loadServer()
-- SERVER_MODULE
 end
 local stream=loadServer()
 stream.start({})
 local function connect(id)
  local client,life,motion=receiver()
  local p={Parent=players,GetAttribute=getAttribute,Character=body(0),id=id,client=client,life=life,motion=motion}
  ready.fire(p)
  ready.fire(p) -- duplicate readiness must not create a second subscription
  return p
 end
 return stream,connect,players.PlayerRemoving.fire,metrics
end

-- One-way delays on both the ready handshake and snapshots. Deliver reliable life events
-- first at equal timestamps. Only server-to-viewer motion packets can be lost.
local function transport(oneWay,period)
 now=oneWay
 local sent,lost,restored=0,0,0
 local queue={}
 local stream,connect,remove=server(function(_,p,seq,enter,leave)
  table.insert(queue,function() p.life(seq,enter,leave) end)
 end,function(_,p,b)
  sent+=1
  p.sent=(p.sent or 0)+1
  if period and (p.sent-1)%period==0 then lost+=1 return end
  table.insert(queue,function() p.motion(b) end)
 end)
 local peers={}
 for id=1,10 do peers[id]=connect(id) end
 local m=body(4)
 stream.track(m,m.PrimaryPart,m.hp)
 local function tick(i)
  now=oneWay+i*.084
  stream.update(now)
  now+=oneWay
  for _,deliver in queue do deliver() end
  table.clear(queue)
 end
 local steps=math.max(100,period or 0)
 for i=0,steps-1 do
  stream.move(m,Vector3.new(i+1,0,0))
  tick(i)
  for _,p in peers do
   local point,flag=p.client.sample(m)
   assert(flag==1)
   if period and i%period==0 then
    assert(point.X<i+1)
   else
    assert(math.abs(p.client.age-oneWay*1000)<1.01)
   end
  end
  if period and i%period==1 then
   now+=.084 -- finish the interpolation before the next delivery
   for _,p in peers do
    assert(p.client.sample(m).X==i+1)
    restored+=1
   end
  end
 end
 assert(sent==steps*#peers and lost==(if period then sent/period else 0) and restored==lost)
 print("PASS stream simulated RTT ms, motion packets, lost, repaired on next change",oneWay*2000,sent,lost,restored)

 -- A dropped *unchanged* first snapshot needs the periodic absolute refresh.
 remove(peers[1])
 peers[1]=connect(1)
 local function after(i) tick(steps+i) end
 after(0)
 if period then assert(peers[1].client.sample(m).X==0) end
 for i=1,12 do after(i) end
 assert(peers[1].client.sample(m).X==steps)
 local function flags(p) return select(2,p.client.sample(m)) end
 peers[1].Character.TeamId="Red"
 m.TeamId,m.ZabuzaHidden,m.RevealedTo="Blue",42,"Red"
 after(13)
 assert(flags(peers[1])==1 and flags(peers[2])==0)
 m.ZabuzaHidden,m.RevealedTo,m.BrushHidden,m.EntityKind=nil,nil,true,"Hero"
 peers[2].Character.NejiEye=true
 after(14)
 assert(flags(peers[1])==0 and flags(peers[2])==1)
 m.BrushHidden,m.ObitoRealm=nil,1
 peers[1].Character.ObitoRealm=1
 after(15)
 assert(flags(peers[1])==1 and flags(peers[2])==0)
 local target=body(10)
 target.ItachiHidden=true
 stream.aim(m,target.PrimaryPart)
 m.ObitoRealm,peers[1].Character.ObitoRealm=nil,nil
 after(16)
 assert(flags(peers[1])==1 and flags(peers[2])==1)
 target.ItachiHidden=nil
 after(17)
 assert(flags(peers[1])==2 and flags(peers[2])==2)
 stream.aim(m,nil)
 stream.move(m,Vector3.zero)
 after(18)
 for _,p in peers do assert(flags(p)==0) end
 local atStop=sent
 for i=19,32 do after(i) end
 assert(sent==atStop,"idle body sent new motion")
 stream.move(m,Vector3.new(2,0,0))
 after(33)
 for _,p in peers do assert(flags(p)==1) end
 m.hp.Health=0
 after(34)
 for _,p in peers do assert(flags(p)==0) end
 print("PASS reconnect, stationary refresh, reveal, brush, realm, hidden aim, idle, restart and death")
end
transport(0)
transport(.075,200)
transport(.075,50)

-- Time only Stream.update, with sink events. A warm run then three measured rounds.
local function bench(viewers,creeps,clones,attacking)
 now=0
 local enters,exits,packets=0,0,0
 local stream,connect,_,metrics=server(function(_,p,seq,first,gone)
  enters+=#first/2
  exits+=#gone
 end,function() packets+=1 end)
 for id=1,viewers do connect(id) end
 for round=0,3 do
  local timings={}
  local actors={}
  local target=body(15)
  for i=1,creeps+clones do
   local m=body(i%40)
   stream.track(m,m.PrimaryPart,m.hp)
   if i<=attacking then stream.aim(m,target.PrimaryPart) end
   actors[i]=m
  end
  reads,metrics.bytes,enters,exits,packets=0,0,0,0,0
  for tick=1,150 do
   now+=.084
   target.PrimaryPart.Position=Vector3.new(15+tick%8,0,0)
   for i=creeps+1,#actors do stream.move(actors[i],Vector3.new(1+(i+tick)%4,0,0)) end
   local start=clock()
   stream.update(now)
   local ms=(clock()-start)*1000
   table.insert(timings,ms)
  end
  local records=attacking+clones
  assert(enters==records*viewers and exits==0)
  assert(packets==math.ceil(records/P.capacity)*viewers*150)
  assert(metrics.bytes==packets*P.header+records*viewers*150*P.stride)
  assert(metrics.largest<=888)
  stream.reset()
  assert(enters==exits)
  table.sort(timings)
  local function q(f) return timings[math.ceil(f*#timings)] end
  print(string.format("Stream %d peers %d minions (%d aiming) %d clones | cycle %d (0 warmup) | 150 calls ms p50/p95/p99/max %.4f %.4f %.4f %.4f | attrs/tick %.0f | motion B/peer/s %.1f | peak B %d | live %d",
   viewers,creeps,attacking,clones,round,q(.5),q(.95),q(.99),q(1),reads/150,metrics.bytes/viewers/(150*.084),metrics.largest,enters-exits))
 end
end
bench(1,24,30,12)
for _,peers in {2,6,10} do bench(peers,108,30,54) end
bench(10,108,30,0)
for _,peers in {2,4,6,8} do bench(peers,0,30*peers,0) end
bench(10,108,300,54)
