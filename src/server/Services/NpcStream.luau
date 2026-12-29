--!strict
-- Engine physics owns contact positions. Only unreplicated presentation points travel here.
local Players=game:GetService("Players")
local Combat=game.ReplicatedStorage.Shared.Combat
local Packet=require(Combat.NpcPacket)
local Visibility=require(Combat.EnemyVisibility)
local Metrics=require(script.Parent.SimulationMetrics)
type Actor={token:number,root:BasePart,hp:Humanoid,aim:BasePart?,moving:boolean,step:Vector3}
type Sent={at:number, value:Vector3, flags:number}
type Viewer={known:{[number]:Sent}, sequence:number, nextFar:number}
local actors: {[Model]:Actor}={}
local viewers: {[Player]:Viewer}={}
local Stream={}
local serial=0
local nextAt=0
local events=Instance.new("RemoteEvent")
events.Name="NpcLife"
local updates=Instance.new("UnreliableRemoteEvent")
updates.Name="NpcMotion"
function Stream.start(folder: Folder)
 events.OnServerEvent:Connect(function(p)
  if not viewers[p] and p.Parent==Players then viewers[p]={known={},sequence=0,nextFar=0} end
 end)
 Players.PlayerRemoving:Connect(function(p) viewers[p]=nil end)
 updates.Parent=folder
 events.Parent=folder
end
function Stream.track(m: Model, root: BasePart, hp: Humanoid)
 if actors[m] then return end
 serial=serial%4294967295+1
 m:SetAttribute("NpcToken",serial)
 actors[m]={token=serial,root=root,hp=hp,aim=nil,moving=false,step=Vector3.zero}
end
function Stream.aim(m: Model, target: BasePart?)
 local actor=actors[m]
 if actor then actor.aim=target end
end
function Stream.move(m: Model, step: Vector3)
 local actor=actors[m]
 if actor then actor.step=step actor.moving=step.Magnitude>.001 end
end
-- A nil viewer has no detection or special sight. Only reuse that public
-- result within one synchronous broadcast, never a player's private reveal.
local public: {[Model]:boolean}={}
local live: {[number]:boolean}={}
local function send(p: Player, v: Viewer, now: number)
 local viewer=p.Character
 local eye=viewer and viewer.PrimaryPart
 local freeCamera=p:GetAttribute("Spectating") or (viewer and viewer:GetAttribute("NejiForward"))
 local origin=if eye and not freeCamera then eye.Position else nil
 local realm=viewer and viewer:GetAttribute("ObitoRealm")
 local function visible(m: Model): boolean
  if viewer and realm~=m:GetAttribute("ObitoRealm") then return false end
  local open=public[m]
  if open==nil then
   open=not Visibility.hidden(nil,m)
   public[m]=open
  end
  return open or (viewer~=nil and not Visibility.hidden(viewer,m))
 end
 local far=now>=v.nextFar
 if far then v.nextFar=now+.25 end
 local seq=(v.sequence+1)%4294967296
 local stamp=math.floor(now*1000)
 local first: {number}={}
 local gone: {number}={}
 local payload: buffer?=nil
 local n=0
 table.clear(live)
 local function flush()
  if not payload or n==0 then return end
  local b=Packet.finish(payload,n)
  Metrics.packet(buffer.len(b))
  updates:FireClient(p,b)
  n=0
 end
 for m,a in actors do
  local key=a.token
  local prev=v.known[key]
  -- Idle bodies use normal replication. A known token still needs its stop/leave.
  if not prev and not a.moving and not a.aim then continue end
  local offset=if origin then origin-a.root.Position else Vector3.zero
  local dist=offset:Dot(offset)
  if dist>320*320 then continue end
  if dist>140*140 and not far and prev then live[key]=true continue end
  if not visible(m) then continue end
  local target=a.aim
  local data=a.step
  local flags=if a.moving then 1 else 0
  if target and target.Parent and target.Parent:IsA("Model") and visible(target.Parent) then
   data=target.Position-a.root.Position
   flags=2
  end
  if flags==0 and (not prev or (prev.flags==0 and now-prev.at>=1)) then continue end
  live[key]=true
  if prev then
   if prev.flags==flags and (prev.value-data).Magnitude<.05 and now-prev.at<1 then continue end
  else
   table.insert(first,key)
   table.insert(first,flags)
   prev={at=0,value=Vector3.zero,flags=0}
   v.known[key]=prev
  end
  local sent=prev :: Sent
  sent.at,sent.value,sent.flags=now,data,flags
  if not payload then payload=Packet.new(seq,stamp) end
  Packet.write(payload :: buffer,n,key,data.X,data.Y,data.Z,flags)
  n+=1
  if n==Packet.capacity then flush() end
 end
 for key in v.known do
  if not live[key] then v.known[key]=nil table.insert(gone,key) end
 end
 if #first+#gone>0 then
  Metrics.calls+=1
  events:FireClient(p,seq,first,gone)
 end
 flush()
 v.sequence=seq
end
function Stream.reset()
 -- Retire all subscriptions reliably, without reusing tokens or sequence
 -- numbers. Late motion packets from an older round must stay obsolete.
 table.clear(actors)
 table.clear(public)
 table.clear(live)
 nextAt=0
 for p,v in viewers do
  v.nextFar=0
  if p.Parent==Players and next(v.known) then send(p,v,workspace:GetServerTimeNow()) end
 end
end
function Stream.update(now: number)
 if now<nextAt then return end
 nextAt=now+1/12
 debug.profilebegin("NPC.Stream")
 for m,a in actors do
  if not m.Parent or not a.root.Parent or a.hp.Health<=0 then actors[m]=nil end
 end
 for p,v in viewers do send(p,v,now) end
 table.clear(public)
 debug.profileend()
end
return Stream
