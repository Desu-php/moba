--!strict
-- One session per round. The replicated values are presentation only.
local Players=game:GetService("Players")
local CombatMetrics = require(script.Parent.CombatMetrics)
local Shared=game.ReplicatedStorage.Shared
local items=require(Shared.Config.ItemConfig).Items
local L=require(Shared.Game.ArenaLoot)
local A=require(Shared.Game.ArenaRules)
local origin=require(Shared.Config.MapConfig).Origin+Vector3.yAxis
local Service={}
type Drop={node:Vector3Value,id:string,expires:number,wave:boolean,ready:number?,memory:any}
type Held={id:string,since:number,profile:any,model:Model}
function Service.start(state:Folder,match:any,board:{[number]:any},count:number,radius:number,Progress:any,Stats:any,Effects:any,changed:()->())
 local folder=Instance.new("Folder")
 folder.Name="ArenaLoot"
 local exchange=Instance.new("RemoteEvent")
 exchange.Name="Exchange"
 exchange.Parent=folder
 folder.Parent=state
 local started=match.startedAt
 local finish=started+A.Duration
 local waveAt=started+L.First
 local serial,event=0,1
 local rng=Random.new()
 local legends=table.clone(L.Pools[5])
 local drops:{[Vector3Value]:Drop}={}
 local held:{[number]:Held}={}
 local history:{[number]:{[string]:boolean}}={}
 local nextSwap:{[number]:number}={}
 local closed=false
 local session={}
 local rocks={}
 for i=1,6 do
  local a=math.pi*i/3+math.pi/6
  table.insert(rocks,origin-Vector3.new(math.sin(a),0,math.cos(a))*radius*.59)
 end
 local function free(pos:Vector3):boolean
  for _,rock in rocks do if (rock-pos).Magnitude<8 then return false end end
  return true
 end
 local function safe(pos:Vector3,zone:number):Vector3
  local delta=(pos-origin)*Vector3.new(1,0,1)
  if delta.Magnitude>zone-3 then delta=delta.Unit*(zone-3) end
  local ground=origin+delta
  for _,rock in rocks do
   if (rock-ground).Magnitude<8 then
    local away=ground-rock
    if away.Magnitude<.01 then away=origin-rock end
    ground=rock+away.Unit*8.2
    if (ground-origin).Magnitude>zone-2 then ground=rock+(origin-rock).Unit*8.2 end
   end
  end
  return ground
 end
 local function spawnDrop(id:string,pos:Vector3,now:number,wave:boolean,ready:number?,memory:any)
  serial+=1
  local node=Instance.new("Vector3Value")
  node.Name=tostring(serial)
  node.Value=pos
  node:SetAttribute("Item",id)
  node:SetAttribute("Ready",ready)
  local expiry=L.expiry(id,now,wave)
  drops[node]={node=node,id=id,expires=expiry,wave=wave,ready=ready,memory=memory}
  node.Parent=folder
 end
 local function remove(d:Drop)
  drops[d.node]=nil
  d.node:Destroy()
 end
 local function wave(zone:number,now:number,waiting:number)
  for _=1,L.wave(count,waiting) do
   for _=1,32 do
    local a=rng:NextNumber(0,2*math.pi)
    local pos=origin+Vector3.new(math.cos(a),0,math.sin(a))*rng:NextNumber(.46,.86)*zone
    if not free(pos) then continue end
    local clear=true
    for node in drops do if (pos-node.Value).Magnitude<12 then clear=false;break end end
    if not clear then continue end
    local pool=L.Pools[L.tier(now-started,rng:NextInteger(1,100))]
    spawnDrop(pool[rng:NextInteger(1,#pool)],pos,now,true,nil,nil)
    break
   end
  end
 end
 local function credit(uid:number,now:number):boolean
  local slot=held[uid]
  if not slot or L.Tier[slot.id]~=5 then return false end
  board[uid].guardTime+=math.max(0,now-slot.since)
  slot.since=now
  return true
 end
 local function release(uid:number,now:number,pos:Vector3,incoming:Drop?):boolean
  local slot=held[uid]
  if not slot then return false end
  -- credit() advances the legendary timer. Capture the full holding interval first.
  if not board[uid].bot then CombatMetrics.release(uid,slot.id,now-slot.since,true) end
  local legendary=credit(uid,now)
  slot.model:SetAttribute("ArenaGearToken",nil)
  slot.model:SetAttribute("ArenaGearRegen",nil)
  local memory=Effects.detachArena(slot.model,slot.id)
  local ready=L.change(slot.profile,slot.id,if incoming then incoming.id else nil,if incoming then incoming.ready else nil)
  held[uid]=nil
  board[uid].item=nil
  spawnDrop(slot.id,safe(pos,A.zone(radius,finish-now)),now,false,ready,memory)
  return legendary
 end
 function session.drop(uid:number,now:number,pos:Vector3):boolean
  if closed or not held[uid] then return false end
  local legendary=release(uid,now,pos,nil)
  local p=Players:GetPlayerByUserId(uid)
  if p then Progress.Publish(p) end
  changed()
  return legendary
 end
 local function take(p:Player?,d:Drop,now:number,m:Model,botProfile:any?):boolean
  local uid=if p then p.UserId else m:GetAttribute("TrainingBotId") :: number
  local row=board[uid]
  local profile=if p then Progress.Get(p) else botProfile
  if not row or not profile or d.expires<=now or not drops[d.node] then return false end
  local slot=held[uid]
  if slot and (slot.id==d.id or slot.profile~=profile or slot.model~=m) then return false end
  local pos=d.node.Value
  local token=d.node.Name
  remove(d)
  if slot then release(uid,now,pos,d) else L.change(profile,nil,d.id,d.ready) end
  held[uid]={id=d.id,since=now,profile=profile,model=m}
  row.item=d.id
  local seen=history[uid] or {}
  history[uid]=seen
  if not seen[d.id] then seen[d.id]=true;row.collected+=1 end
  m:SetAttribute("ArenaGearToken",token)
  m:SetAttribute("ArenaGearRegen",items[d.id].RegenBonus)
  Effects.attachArena(m,d.memory)
  m:SetAttribute("ArenaShield",nil)
  if p then
   CombatMetrics.pickup(uid,d.id,L.Tier[d.id],slot ~= nil)
   Progress.Publish(p)
   Stats.RecalculateStats(p)
   if slot and workspace:GetAttribute("TrainingSize") then
    p:SetAttribute("TrainingObjective",((p:GetAttribute("TrainingObjective") or 0)::number)+1)
   end
  end
  changed()
  return true
 end
 function session.auto(p:Player?,m:Model,pos:Vector3,now:number,botProfile:any?):boolean
  local uid=if p then p.UserId else m:GetAttribute("TrainingBotId") :: number
  if held[uid] or not L.canTake(m) then return false end
  local best:Drop?=nil
  local distance=L.Reach
  for node,d in drops do
   local dist=(node.Value-pos).Magnitude
   if dist<=distance then best=d;distance=dist end
  end
  return best~=nil and take(p,best,now,m,botProfile)
 end
 -- Human input and bot decisions commit through the same exchange gate.
 function session.exchange(p:Player?,m:Model,node:unknown,expected:unknown,round:unknown,now:number,botProfile:any?):boolean
  local uid=if p then p.UserId else m:GetAttribute("TrainingBotId") :: number
  if closed or now>=finish or match.phase~="InProgress" or round~=match.roundId
   or now<(nextSwap[uid] or 0) or typeof(node)~="Instance" or not node:IsA("Vector3Value") then return false end
  nextSwap[uid]=now+.25
  local d,slot=drops[node],held[uid]
  if not d or not slot or expected~=slot.id or not L.canTake(m) or m:GetAttribute("RoundId")~=round then return false end
  local hp=m:FindFirstChildOfClass("Humanoid")
  local root=m:FindFirstChild("HumanoidRootPart")
  if hp and hp.Health>0 and root and root:IsA("BasePart") and (root.Position-node.Value).Magnitude<=L.Reach then
   return take(p,d,now,m,botProfile)
  end
  return false
 end
 exchange.OnServerEvent:Connect(function(p:Player,node:unknown,expected:unknown,round:unknown)
  local m=p.Character
  if m then session.exchange(p,m,node,expected,round,workspace:GetServerTimeNow(),nil) end
 end)
 function session.step(now:number,zone:number)
  local waiting=0
  for node,d in drops do
   if now>=d.expires then remove(d);continue end
   if d.wave then waiting+=1 end
   if (node.Value-origin).Magnitude>zone then node.Value=safe(node.Value,zone) end
  end
  if now>=waveAt then
   wave(zone,now,waiting)
   waveAt=started+L.First+(math.floor((now-started-L.First)/L.Interval)+1)*L.Interval
  end
  local due=L.Events[event]
  if due and now>=started+due then
   local id=table.remove(legends,rng:NextInteger(1,#legends)) :: string
   local pos=origin
   for node in drops do if (node.Value-origin).Magnitude<6 then pos=origin+Vector3.xAxis*9;break end end
   spawnDrop(id,pos,now,false,nil,nil)
   event+=1
  end
 end
 function session.close(at:number?)
  if closed then return end
  closed=true
  local untilAt=math.min(finish,at or workspace:GetServerTimeNow())
  for uid,slot in held do
   if not board[uid].bot then CombatMetrics.release(uid,slot.id,untilAt-slot.since,false) end
   credit(uid,untilAt)
  end
  folder:Destroy()
  table.clear(held)
  table.clear(drops)
 end
 return session
end
return Service
