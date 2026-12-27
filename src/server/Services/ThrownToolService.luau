--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Targets=require(script.Parent.AbilityTargetService)
local Storage=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local Tween=game:GetService("TweenService")
local Shared=Storage.Shared
local Items=require(Shared.Config.ItemConfig)
local blast=Items.KunaiBlast
local Fighters=require(script.Parent.FighterStateService)
local Stats=require(script.Parent.CharacterStatsService)
local Rules=require(Shared.Game.ProgressionRules).configure(require(Shared.Config.ProgressionConfig),Items.Items)
local contact=require(Shared.Game.ThrowContact)
local Art=require(Shared.Game.ThrownToolModel)
local Progress=require(script.Parent.HeroProgressionService)
local Damage=require(script.Parent.DamageService)
local Combat=require(script.Parent.CombatService)
local Teams=require(script.Parent.TeamService)
local Limiter=require(script.Parent.RequestLimiter)

type Flight={id: string, owner: Model, team: string, round: number, realm: any, start: Vector3, velocity: Vector3,
 born: number, last: number, finish: number, radius: number, damage: number, model: Model, removed: boolean}
type Event={time: number, shot: Flight, other: Flight?, target: Humanoid?, point: Vector3}
local Equipment=require(script.Parent.EquipmentEffects)
local Bell=require(script.Parent.WatchBell)
local Service={}
local flights: {Flight}={}
local traffic: {[Player]: Limiter.Bucket}={}
local folder: Folder
local Gear=require(Shared.Game.EquipmentRules)
local function buff(model:Model,id:string,seconds:number,now:number,movement:boolean)
 local key=id.."Until"
 local deadline=now+seconds
 model:SetAttribute(key,deadline)
 if movement then Fighters.RefreshWalkSpeed(model) end
 task.delay(seconds,function()
  if not model.Parent or model:GetAttribute(key)~=deadline then return end
  model:SetAttribute(key,nil)
  if movement then Fighters.RefreshWalkSpeed(model) end
 end)
end

local ValleyGround=require(script.Parent.ValleyGround)
local Sight=require(Shared.Combat.TeamSight)
local Visibility=require(Shared.Combat.EnemyVisibility)
local function blinkDestination(m:Model,root:BasePart,aim:Vector3,range:number):CFrame?
 local f=Fighters.Get(m)
 if not f or not Fighters.CanStartAbility(f) or root.Anchored or (f.castLockUntil or 0)>workspace:GetServerTimeNow() or m:GetAttribute("SoulHeld") then return nil end
 local offset=(aim-root.Position)*Vector3.new(1,0,1)
 if not (offset.Magnitude>.25 and offset.Magnitude<1e6) then return nil end
 local ray=RaycastParams.new()
 ray.FilterDescendantsInstances={m}
 ray.RespectCanCollide=true
 local delta=offset.Unit*math.min(range,offset.Magnitude)
 local obstacle=workspace:Blockcast(root.CFrame,Vector3.new(2.6,3,2.6),delta,ray)
 if obstacle then
  if obstacle.Distance<1 then return nil end
  delta=offset.Unit*(obstacle.Distance-.4)
 end
 local point=root.Position+delta
 if not ValleyGround.allows(m,point,2) then return nil end
 local hit=workspace:Raycast(point+Vector3.yAxis*4,-Vector3.yAxis*12,ray)
 if not hit or hit.Normal.Y<.7 then return nil end
 local pos=hit.Position+Vector3.yAxis*(f.humanoid.HipHeight+root.Size.Y/2+.1)
 if math.abs(pos.Y-root.Position.Y)>3 then return nil end
 local cf=CFrame.lookAlong(pos,offset.Unit)
 local overlap=OverlapParams.new()
 overlap.FilterDescendantsInstances={m};overlap.RespectCanCollide=true
 if #workspace:GetPartBoundsInBox(cf,Vector3.new(2.8,3.8,2.8),overlap)>0 then return nil end
 return cf
end
local function silenceTarget(m:Model,pos:Vector3,aim:Vector3):Model?
 local selected=nil
 local distance=5
 for _,p in Players:GetPlayers() do
  local t=p.Character
  if not t or t==m or not Damage.CanDamage(m,t) or t:GetAttribute("ObitoPhase") or t:GetAttribute("ObitoRealm")~=m:GetAttribute("ObitoRealm") then continue end
  local point=t:GetPivot().Position
  local gap=((aim-point)*Vector3.new(1,0,1)).Magnitude
  if gap<distance and (point-pos).Magnitude<=28 and not Visibility.hidden(m,t)
   and (m:GetAttribute("ObitoRealm") or Sight.canSpot(m,t,true)) and Targets.Visible(m,t,pos,point) then
   selected=t;distance=gap
  end
 end
 return selected
end

local function at(shot: Flight,t: number): Vector3
 return shot.start+shot.velocity*(t-shot.born)
end
local function mark(point: Vector3,blast: boolean)
 local flash=Instance.new("Part")
 flash.Name=if blast then "TagBurst" else "ToolClash"
 flash.Shape=Enum.PartType.Ball
 flash.Anchored=true
 flash.CanCollide=false
 flash.CanQuery=false
 flash.CanTouch=false
 flash.CastShadow=false
 flash.Material=Enum.Material.Neon
 flash.Color=if blast then Color3.fromRGB(255,137,57) else Color3.fromRGB(255,235,165)
 flash.Size=Vector3.one*.35
 flash.Position=point
 flash.Parent=folder
 local sparks=Instance.new("Sparkles")
 sparks.SparkleColor=flash.Color
 sparks.Parent=flash
 local duration=if blast then .28 else .16
 Tween:Create(flash,TweenInfo.new(duration),{Size=Vector3.one*(if blast then Items.KunaiBlast.Radius*2 else 2.4),Transparency=1}):Play()
 Debris:AddItem(flash,duration)
end
local function victim(part: Instance): (Model?,Humanoid?)
 local node: Instance?=part
 while node and node~=workspace do
  if node:IsA("Model") then
   local hp=node:FindFirstChildOfClass("Humanoid")
   if hp then return node,hp end
  end
  node=node.Parent
 end
 return nil,nil
end
local function isUnit(m: Model): boolean
 local kind=m:GetAttribute("EntityKind")
 return kind~="Base" and kind~="Tower" and kind~="Structure"
end
local function dispelTargets(owner: Model, point: Vector3): {Model}
 local seen: {[Model]: boolean}={}
 local targets: {Model}={}
 for _,part in workspace:GetPartBoundsInRadius(point,Balance.DispelRadius) do
  local model=victim(part)
  if not model or seen[model] or model:GetAttribute("EntityKind")~="Summon" or not model:GetAttribute("SummonOwner") then continue end
  seen[model]=true
  local root=model:FindFirstChild("HumanoidRootPart")
  if root and root:IsA("BasePart") and (root.Position-point).Magnitude<=Balance.DispelRadius
   and model:GetAttribute("ObitoRealm")==owner:GetAttribute("ObitoRealm") and Damage.CanDamage(owner,model)
   and Targets.Visible(owner,model,point,root.Position) then
   table.insert(targets,model)
  end
 end
 return targets
end

local function explode(shot: Flight,point: Vector3)
 mark(point,true)
 local affected: {[Model]: boolean}={}
 local stats=Stats.GetForModel(shot.owner)
 local amount=shot.damage+(if stats then stats.Strength+stats.Agility+stats.Intelligence else 0)
 local function pulse(initial: boolean)
  local match=Teams.GetState()
  if not match or match.roundId~=shot.round or match.phase~="InProgress" then return end
  for _,part in workspace:GetPartBoundsInRadius(point,blast.Radius) do
   local model,hp=victim(part)
   if not model or not hp or affected[model] or not isUnit(model) or model:GetAttribute("ObitoRealm")~=shot.realm then continue end
   local root=model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
   if not root or not root:IsA("BasePart") or (root.Position-point).Magnitude>blast.Radius then continue end
   if not Damage.CanDamage(shot.owner,model) then continue end
   affected[model]=true
   if initial then Damage.Apply(shot.owner,hp,amount,"Tool") end
   if hp.Health>0 then Fighters.ApplyKunaiSlow(model,blast.Duration) end
  end
 end
 pulse(true)
 -- The map leaves its aura carrier at the explosion for 0.60 s. Late entrants only get the slow.
 local expires=workspace:GetServerTimeNow()+blast.AuraLife
 task.spawn(function()
  while true do
   task.wait(.1)
   if workspace:GetServerTimeNow()>=expires then break end
   pulse(false)
  end
 end)
end
local function impact(shot: Flight,point: Vector3,hp: Humanoid?)
 if shot.id=="ThrowTag" then
  explode(shot,point)
  return
 end
 if not hp or not hp.Parent or not hp.Parent:IsA("Model") or not isUnit(hp.Parent) then return end
 local target=hp.Parent
 if Damage.Apply(shot.owner,hp,shot.damage,"Physical")<=0 then return end
 if shot.id=="ThrowSenbon" then
  target:SetAttribute("SenbonUntil",workspace:GetServerTimeNow()+1.2)
 elseif shot.id=="ThrowKunai" then
  local life=target:GetAttribute("LifeId")
  task.delay(1,function()
   local match=Teams.GetState()
   if match and match.roundId==shot.round and target:GetAttribute("LifeId")==life and hp.Parent==target and hp.Health>0 then Damage.Apply(shot.owner,hp,14,"Physical") end
  end)
 end
end
local function surface(shot: Flight,t: number): Event?
 local start=at(shot,shot.last)
 local delta=at(shot,t)-start
 if delta.Magnitude<=.0001 then return nil end
 local ignore: {Instance}={shot.owner,folder}
 local params=RaycastParams.new()
 while true do
  params.FilterDescendantsInstances=ignore
  local hit=workspace:Spherecast(start,.45,delta,params)
  if not hit then break end
  local model,hp=victim(hit.Instance)
  if model and (not Teams.IsEnemy(shot.owner,model) or model:GetAttribute("ObitoRealm")~=shot.realm or model:GetAttribute("ObitoPhase")) then
   table.insert(ignore,model)
  elseif not model and not hit.Instance.CanCollide then
   table.insert(ignore,hit.Instance)
  else
   local time=shot.last+hit.Distance/shot.velocity.Magnitude
   return {shot=shot,time=time,point=at(shot,time),target=hp}
  end
 end
 return nil
end
local function remove(shot: Flight)
 shot.removed=true
 shot.model:Destroy()
end
local function step()
 if #flights==0 then return end
 local now=workspace:GetServerTimeNow()
 local match=Teams.GetState()
 local events: {Event}={}
 for index,shot in flights do
  if not match or match.phase~="InProgress" or match.roundId~=shot.round or not shot.owner:IsDescendantOf(workspace) or shot.owner:GetAttribute("ObitoRealm")~=shot.realm then
   remove(shot)
   continue
  end
  local t=math.min(now,shot.finish)
  local hit=surface(shot,t)
  if hit then table.insert(events,hit) elseif now>=shot.finish then table.insert(events,{shot=shot,time=t,point=at(shot,t)}) end
  for j=1,index-1 do
   local other=flights[j]
   if other.removed or shot.team==other.team or shot.realm~=other.realm then continue end
   local begin=math.max(shot.last,other.last)
   local offset=at(shot,begin)-at(other,begin)
   local speed=shot.velocity-other.velocity
   local radius=shot.radius+other.radius
   local dt=contact(speed:Dot(speed),offset:Dot(speed),offset:Dot(offset)-radius*radius,math.min(t,other.finish)-begin)
   if dt then
    local when=begin+dt
    table.insert(events,{shot=shot,other=other,time=when,point=(at(shot,when)+at(other,when))*.5})
   end
  end
 end
 table.sort(events,function(a: Event,b: Event)
  if a.time==b.time then return a.other~=nil and b.other==nil end
  return a.time<b.time
 end)
 for _,event in events do
  if event.shot.removed or (event.other and event.other.removed) then continue end
  remove(event.shot)
  if event.other then remove(event.other);mark(event.point,false)
  else impact(event.shot,event.point,event.target) end
 end
 for i=#flights,1,-1 do
  local shot=flights[i]
  if shot.removed then table.remove(flights,i);continue end
  shot.last=now
  local pos=at(shot,now)
  local pose=CFrame.lookAt(pos,pos+shot.velocity)
  if shot.id=="ThrowShuriken" then pose*=CFrame.Angles(0,(now-shot.born)*23,0) end
  shot.model:PivotTo(pose)
 end
end
function Service.Start()
 folder=Instance.new("Folder")
 folder.Name="ThrownTools"
 folder.Parent=workspace
 local remote=Instance.new("RemoteEvent")
 remote.Name="ThrowTool"
 remote.OnServerEvent:Connect(function(player,id,aim,round)
  local now=workspace:GetServerTimeNow()
  local bucket=traffic[player] or Limiter.new(6,4,now)
  traffic[player]=bucket
  if not Limiter.Consume(bucket,now) or typeof(id)~="string" or typeof(aim)~="Vector3" then return end
  local item=Items.Items[id]
  local spec=item and item.Throw
  local match=Teams.GetState()
  local owner=player.Character
  local profile=Progress.Get(player)
  if not item or not owner or not profile or not match or match.phase~="InProgress" or match.roundId~=round or not Teams.IsParticipant(player) then return end
  local root=owner:FindFirstChild("HumanoidRootPart")
  if not root or not root:IsA("BasePart") or owner:GetAttribute("ObitoPhase") or owner:GetAttribute("RoundId")~=round then return end
  if item.ActiveCooldown then
   if not profile.Owned[id] or not Damage.CanAct(owner) or owner:GetAttribute("KakashiBuried") then return end
   if id=="ReleaseBand" then
    local fighter=Fighters.Get(owner)
    if fighter and Fighters.CanCleanse(fighter,now) and Equipment.startCooldown(owner,id,now) then
     Fighters.Cleanse(fighter,now)
     mark(root.Position,false)
    end
    return
   end
   if not Combat.CanThrow(owner) then return end
   if (profile.ReadyAt[id] or 0)>now then return end
   if id=="AsuraBlade" then
    if Equipment.startCooldown(owner,id,now) then buff(owner,"Asura",6,now,false);mark(root.Position,false) end
    return
   elseif id=="Byakugo" then
    local hp=owner:FindFirstChildOfClass("Humanoid")
    if not hp or hp.Health>=hp.MaxHealth or not Equipment.startCooldown(owner,id,now) then return end
    local life=owner:GetAttribute("LifeId")
    local token=owner:GetAttribute("ArenaGearToken")
    buff(owner,id,5,now,false)
    task.spawn(function()
     for _=1,10 do
      task.wait(.5)
      if owner:GetAttribute("ArenaGearToken")~=token
       or player.Character~=owner or not hp.Parent or hp.Health<=0 or owner:GetAttribute("LifeId")~=life
       or owner:GetAttribute("RoundId")~=round or Progress.Get(player)~=profile then return end
      hp.Health=math.min(hp.MaxHealth,hp.Health+60*Gear.healing(owner,workspace:GetServerTimeNow()))
     end
    end)
    mark(root.Position,false)
    return
   elseif id=="FiveSeal" then
    local t=silenceTarget(owner,root.Position,aim)
    if t and Equipment.startCooldown(owner,id,now) then
     if not Equipment.block(owner,t,id,now) then Equipment.silence(t,now,2)
     else Equipment.silence(owner,now,2) end
     mark(t:GetPivot().Position,false)
    end
    return
   elseif id=="BlinkBlade" or id=="KageStaff" then
    local destination=blinkDestination(owner,root,aim,if id=="BlinkBlade" then 14 else 12)
    if not destination or not Equipment.startCooldown(owner,id,now) then return end
    if id=="KageStaff" then
     local field=require(script.Parent.KakashiField)
     local log=Instance.new("Part")
     log.Name="Kawarimi";log.Shape=Enum.PartType.Cylinder
     log.Anchored=true;log.CanCollide=false;log.CanTouch=false;log.CanQuery=false
     log.Material=Enum.Material.Wood;log.Color=Color3.fromRGB(125,75,39)
     log.Size=Vector3.new(3.8,1.65,1.65);log.CFrame=root.CFrame*CFrame.Angles(0,0,1.35)
     log.Parent=folder;Debris:AddItem(log,2)
     local reason="KageStaff/"..tostring(now)
     field.hide(owner,reason,true)
     task.delay(2,function() field.hide(owner,reason,false) end)
    else buff(owner,"BlinkStrike",5,now,false) end
    root.CFrame=destination
    mark(destination.Position,false)
    return
   end
   if item.Supply then
    local hp=owner:FindFirstChildOfClass("Humanoid")
    if not hp or (id=="Herbs" and hp.Health>=hp.MaxHealth) or not Rules.consumeSupply(profile,id,now) then return end
    if id=="Herbs" then hp.Health=math.min(hp.MaxHealth,hp.Health+120*Gear.healing(owner,now))
    else buff(owner,id,if id=="Oil" then 6 else 3,now,id=="Smoke") end
    mark(root.Position,false)
    Progress.Publish(player)
    return
   end
   if id=="ChakraTabi" or id=="Pulse" or id=="March" or id=="Banner" or id=="Sanctuary" then
    local enemies=id=="Pulse"
    local recipients:{Model}={}
    for _,other in Players:GetPlayers() do
     local model=other.Character
     if not model or not Damage.CanAct(model) or model:GetAttribute("ObitoRealm")~=owner:GetAttribute("ObitoRealm")
      or model:GetAttribute("ObitoPhase") or model:GetAttribute("ItachiSealed") then continue end
     local pos=model:GetPivot().Position
     if (pos-root.Position).Magnitude>(if enemies then 17 else 26) then continue end
     if enemies then
      if not Damage.CanDamage(owner,model) or not Targets.Visible(owner,model,root.Position,pos) then continue end
     elseif Teams.GetId(model)~=Teams.GetId(owner) then continue end
     local hp=model:FindFirstChildOfClass("Humanoid")
     if hp and (id~="Sanctuary" or (hp.Health<hp.MaxHealth and ((model:GetAttribute("MedicLockUntil") or 0) :: number)<=now)) then
      table.insert(recipients,model)
     end
    end
    if #recipients==0 or not Equipment.startCooldown(owner,id,now) then return end
    for _,model in recipients do
     if id=="ChakraTabi" then
      Equipment.restore(model,200)
     elseif id=="Sanctuary" then
      local hp=model:FindFirstChildOfClass("Humanoid") :: Humanoid
      hp.Health=math.min(hp.MaxHealth,hp.Health+hp.MaxHealth*.12*Gear.healing(model,now))
      buff(model,"MedicLock",8,now,false)
     else
      buff(model,id,if enemies then 2 else 5,now,enemies or id=="March")
     end
    end
    mark(root.Position,false)
    return
   end
   if id=="Mirror" or id=="Barrier" or id=="Tempest" or id=="Eclipse" then
    if not Equipment.startCooldown(owner,id,now) then return end
    buff(owner,id,if id=="Mirror" then 4 elseif id=="Eclipse" then 5 else 3,now,id=="Tempest")
    mark(root.Position,false)
    return
   end
   if id=="DispelScroll" then
    if (profile.ReadyAt[id] or 0)>now then return end
    local targets=dispelTargets(owner,root.Position)
    if #targets==0 or not Equipment.startCooldown(owner,id,now) then return end
    for _,model in targets do
     model:SetAttribute("DispelSlowUntil",now+Balance.DispelDuration)
     mark(model:GetPivot().Position,false)
    end
    return
   end
   local ground = if id=="WatchBell" then Bell.ground(owner,root) else nil
   if id=="WatchBell" and not ground then return end
   if not Equipment.startCooldown(owner,id,now) then return end
   if ground then
    Bell.place(player,owner,ground,folder)
   elseif id=="RiverShell" then
    owner:SetAttribute("RiverShellUntil",now+4)
    local shell=Instance.new("Highlight")
    shell.Name="RiverShell"
    shell.DepthMode=Enum.HighlightDepthMode.Occluded
    shell.FillColor=Color3.fromRGB(70,135,109)
    shell.FillTransparency=.72
    shell.OutlineColor=Color3.fromRGB(166,198,140)
    shell.OutlineTransparency=.25
    shell.Adornee=owner
    shell.Parent=owner
    Debris:AddItem(shell,4)
   end
   return
  end
  if not spec then return end
  local start=root.Position+Vector3.new(0,.8,0)
  local delta=aim-start
  if not (delta.Magnitude>.01 and delta.Magnitude<1e6) or not Combat.CanThrow(owner) then return end
  if not Rules.consumeThrow(profile,id,now) then return end
  Progress.Publish(player)
  local model=Art.make(id)
  model:PivotTo(CFrame.lookAt(start,start+delta.Unit))
  model.Parent=folder
  table.insert(flights,{id=id,owner=owner,team=tostring(owner:GetAttribute("TeamId")),realm=owner:GetAttribute("ObitoRealm"),round=round,start=start,velocity=delta.Unit*spec.Speed,born=now,last=now,finish=now+spec.Range/spec.Speed,radius=spec.ClashRadius,damage=spec.Damage,model=model,removed=false})
 end)
 remote.Parent=Storage
 Players.PlayerRemoving:Connect(function(p) traffic[p]=nil end)
 Run.Heartbeat:Connect(step)
end
return Service
