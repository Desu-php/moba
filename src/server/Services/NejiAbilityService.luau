--!nonstrict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Shared=game.ReplicatedStorage.Shared
local D=require(Shared.Abilities.NejiDefinitions)
local studs=require(Shared.Abilities.WorldUnits).toStuds
local cooldown=require(Shared.Config.JungleConfig).cooldown
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Progress=require(script.Parent.HeroProgressionService)
local Stats=require(script.Parent.CharacterStatsService)
local Resource=require(script.Parent.NarutoAbilityService)
local Combat=require(script.Parent.CombatService)
local Field=require(script.Parent.KakashiField)
local Targets=require(script.Parent.AbilityTargetService)
local Strike=require(script.Parent.MeleeStrike)
local Grid=require(script.Parent.UnitGrid)
local Knockback=require(script.Parent.KnockbackService)
local Neji={Visual=Instance.new("BindableEvent")}
local active={}
local function clock() return workspace:GetServerTimeNow() end
local function voice(m,id)
 Neji.Visual:Fire({kind="HeroCastAudio",character=m,clip=id})
end
local function fx(m,id,point,enemy)
 Neji.Visual:Fire({kind="Neji",character=m,id=id,point=point,target=enemy,at=clock()})
end
local function burn(target,amount)
 local player=Players:GetPlayerFromCharacter(target)
 local session=player and Resource.Get(player)
 if target:GetAttribute("TrainingBotId") then
  target:SetAttribute("Mana",math.max(0,(target:GetAttribute("Mana") or 0)-amount))
 elseif session and player.Character==target then
  session.pool.mana=math.clamp(session.pool.mana-amount,0,session.pool.maximum)
  session.nextPublish=0
 end
end
local function blind(m)
 m:SetAttribute("NejiEye",nil)
 m:SetAttribute("NejiEyeRank",nil)
 m:SetAttribute("NejiEyeUntil",nil)
end
local function dropHold(s)
 if s.drop then s.drop();s.drop=nil end
end
local function release(m)
 local state=active[m]
 if not state then return end
 active[m]=nil
 state.died:Disconnect()
 dropHold(state)
 blind(m)
 m:SetAttribute("NejiForward",nil)
 m:SetAttribute("NejiCast",nil)
 m:SetAttribute("NejiGuardUntil",nil)
 m:SetAttribute("NejiBusyUntil",nil)
 if state.lock and state.f.castLockUntil==state.lock then Fighters.LockCast(state.f,0) end
end
function Neji.Reset()
 for m in active do release(m) end
end
function Neji.Ready(player:Player)
 local ready={}
 if player.Character then
  for id in D.Spells do ready[id]=player.Character:GetAttribute("Ready_"..D.key(id)) or 0 end
 end
 return ready
end
local function valid(m,enemy)
 local k=enemy:GetAttribute("EntityKind")
 return (k=="Hero" or k=="Minion" or k=="Summon") and enemy:FindFirstChild("HumanoidRootPart")
  and not enemy:FindFirstChildOfClass("ForceField") and Damage.CanDamage(m,enemy)
end
local function resetClock(m,key,rank,free)
 local now=clock()
 m:SetAttribute("CooldownStart_"..key,now)
 m:SetAttribute("Ready_"..key,if free then now else now+cooldown(m,now,D.cooldown(key,rank)))
end
local function finish(m,s)
 if active[m]~=s or not s.cast then return end
 if s.cast=="NejiSpin" then resetClock(m,"NejiSpin",s.rank,s.free) end
 if s.lock and s.f.castLockUntil==s.lock then Fighters.LockCast(s.f,0) end
 dropHold(s)
 s.cast=nil;s.lock=nil
 m:SetAttribute("NejiGuardUntil",nil)
 m:SetAttribute("NejiCast",nil)
 m:SetAttribute("NejiBusyUntil",nil)
end
local function updateEye(m)
 if not m:GetAttribute("NejiEye") then return end
 local forward=m:GetAttribute("NejiForward")
 m:SetAttribute("NejiEyeUntil",if forward then clock()+4+m:GetAttribute("NejiEyeRank") else nil)
end
local function eye(m,s,rank,resume)
 if m:GetAttribute("NejiEye") then blind(m);return end
 s.nextDrain=clock()+(if resume then resume.drainLeft or 1 else 1)
 m:SetAttribute("NejiEyeAt",if resume then resume.eyeAt or clock() else clock())
 m:SetAttribute("NejiEyeRank",rank)
 m:SetAttribute("NejiEye",true)
 if resume then
  m:SetAttribute("NejiEyeUntil",resume.eyeUntil)
 else
  updateEye(m)
  voice(m,"NejiEye")
  fx(m,"NejiEye",s.f.root.Position)
 end
 task.spawn(function()
  local token=clock()
  s.eyeToken=token
  while active[m]==s and s.eyeToken==token and m:GetAttribute("NejiEye") do
   local now=clock()
   if now>=(m:GetAttribute("NejiEyeUntil") or math.huge) or (not m:GetAttribute("Arena") and s.session.pool.mana<=20) then blind(m);break end
   if now>=s.nextDrain then
    s.nextDrain+=1
    if not m:GetAttribute("Arena") then s.session.pool.mana-=10;s.session.nextPublish=0 end
   end
   task.wait(.12)
  end
 end)
end
function Neji.Capture(_,m)
 local s=active[m]
 if not s then return nil end
 local now=clock()
 local spin=if s.cast=="NejiSpin" and not s.free then now+cooldown(m,now,D.cooldown("NejiSpin",s.rank)) else nil
 return {rank=m:GetAttribute("NejiEyeRank"),forward=m:GetAttribute("NejiForward"),eyeUntil=m:GetAttribute("NejiEyeUntil"),
  eyeAt=m:GetAttribute("NejiEyeAt"),drainLeft=if s.nextDrain then math.clamp(s.nextDrain-now,0,1) else nil,spin=spin}
end
local function bind(player,m,f,session)
 local s={player=player,f=f,session=session,died=f.humanoid.Died:Once(function() release(m) end)}
 active[m]=s
 return s
end
function Neji.Resume(p,f,saved)
 local m=f.character
 if saved.spin and saved.spin>clock() then m:SetAttribute("Ready_NejiSpin",saved.spin) end
 m:SetAttribute("NejiForward",saved.forward)
 if saved.rank and (not saved.eyeUntil or saved.eyeUntil>clock()) then
  eye(m,bind(p,m,f,Resource.Get(p)),saved.rank,saved)
 end
end
local function visible(m,enemy,origin)
 return Targets.Visible(m,enemy,origin,enemy.HumanoidRootPart.Position)
end
local function push(f,enemy,power,stun,speed,drain)
 local m=f.character
 local hp=enemy:FindFirstChildOfClass("Humanoid")
 if not hp or Damage.Apply(m,hp,power,"Pure")<=0 then return end
 if drain and m:GetAttribute("NejiEye") then burn(enemy,drain) end
 local victim=Fighters.GetOrCreate(enemy)
 if victim then Fighters.StunSpell(victim,stun) end
 Knockback.Apply(f.root,enemy.HumanoidRootPart,f.profile,speed,12)
end
-- A0CM uses a fixed field. Only take a step if the full route and landing are clear.
local function step(f,point,enemy)
 local root=f.root
 local params=RaycastParams.new()
 params.ExcludeInstances=if enemy then {f.character,enemy} else {f.character}
 params.CollisionGroup=root.CollisionGroup
 params.RespectCanCollide=true
 local floor=workspace:Raycast(point+Vector3.yAxis*3,-Vector3.yAxis*10,params)
 if not floor or floor.Normal.Y<.55 then return false end
 local goal=floor.Position+Vector3.yAxis*(f.humanoid.HipHeight+root.Size.Y*.5)
 local delta=goal-root.Position
 if math.abs(delta.Y)>4 then return false end
 if delta.Magnitude>.05 and workspace:Blockcast(root.CFrame,Vector3.new(1.8,3,1.8),delta,params) then return false end
 local look=if enemy then (enemy.HumanoidRootPart.Position-goal)*Vector3.new(1,0,1) else root.CFrame.LookVector
 root.AssemblyLinearVelocity=Vector3.zero
 root.CFrame=CFrame.lookAt(goal,goal+(if look.Magnitude>.01 then look else root.CFrame.LookVector))
 return true
end
local function fieldPulse(f,origin,agi,int)
 local m,cfg=f.character,D.Field
 local choices={}
 Grid.refresh(clock())
 Grid.near(origin,math.max(cfg.halfX,cfg.halfZ),function(model,root)
  local delta=root.Position-origin
  if model~=m and D.inField(delta.X,delta.Z) and valid(m,model) then
   table.insert(choices,model)
  end
 end)
 -- Random order without replacement. An inaccessible enemy cannot eat a tick.
 while #choices>0 do
  local i=math.random(#choices)
  local enemy=choices[i]
  choices[i]=choices[#choices]
  choices[#choices]=nil
  if not visible(m,enemy,origin) then continue end
  local root=enemy.HumanoidRootPart
  local pos=root.Position
  local radial=(pos-origin)*Vector3.new(1,0,1)
  local out=if radial.Magnitude>.01 then radial.Unit else Vector3.xAxis
  if not step(f,pos-out*cfg.step,enemy) then continue end
  Grid.touch(m)
  local hp=enemy:FindFirstChildOfClass("Humanoid")
  if not hp or Damage.Apply(m,hp,D.fieldDamage(agi),"Pure")<=0 then return end
  fx(m,"Strike",pos,enemy)
  if hp.Health<=0 or not root.Parent then return end
  if m:GetAttribute("NejiEye") then burn(enemy,D.fieldBurn(int)) end
  if not root.Anchored then
   local victim=Fighters.Get(enemy)
   if victim and victim.player then Fighters.LeaseNetworkOwnership(victim,clock()+.12) end
   local params=RaycastParams.new()
   params.ExcludeInstances={m,enemy}
   params.RespectCanCollide=true
   params.CollisionGroup=root.CollisionGroup
   Knockback.Slide(enemy,root,out,cfg.push,params)
   root.CFrame=CFrame.lookAt(root.Position,root.Position-out)
   Grid.touch(enemy)
  end
  return
 end
 if (f.root.Position-origin).Magnitude>.5 and step(f,origin,nil) then Grid.touch(m) end
end
local function spin(m,s,now,origin,rank,agi,waitFor)
 local cfg=D.Spin
 local ticks,drains=0,0
 local duration=D.Spells.NejiSpin.duration
 local pool=s.session.pool
 local probes={}
 while ticks*cfg.tick<duration do
  if not waitFor(math.min((ticks+1)*cfg.tick,(drains+1)*cfg.drain)) then return end
  local time=clock()
  local elapsed=math.min(duration,time-now+1e-6)
  local center=s.f.root.Position
  while elapsed>=(drains+1)*cfg.drain do
   if ((center-origin)*Vector3.new(1,0,1)).Magnitude>=studs(cfg.breakDistance) then return end
   pool.mana=math.max(0,pool.mana-7-.01*pool.maximum)
   s.session.nextPublish=0
   drains+=1
   if pool.mana<=0 or (drains%4==0 and pool.mana<20) then return end
  end
  -- Batch delayed ticks into one query instead of replaying spatial scans after a stall.
  local due=math.floor(elapsed/cfg.tick)
  if due<=ticks then continue end
  local count=due-ticks
  ticks=due
  for _,target in Field.near(m,center,studs(D.spinRadius(ticks*cfg.tick))) do
   if not visible(m,target,center) then continue end
   local hp=target:FindFirstChildOfClass("Humanoid")
   local root=target.HumanoidRootPart
   if not hp or Damage.Apply(m,hp,D.spinDamage(rank,agi)*count,"Pure")<=0
    or hp.Health<=0 or not root.Parent then continue end
   local params=probes[root]
   if not params then
    params=RaycastParams.new()
    params.FilterDescendantsInstances={m,target}
    params.RespectCanCollide=true
    params.CollisionGroup=root.CollisionGroup
    probes[root]=params
   end
   if Players:GetPlayerFromCharacter(target) then
    local victim=Fighters.Get(target)
    if victim and (not victim.networkLease or victim.networkLease.untilAt<time+.08) then
     Fighters.LeaseNetworkOwnership(victim,time+.18)
    end
   end
   local delta=(root.Position-center)*Vector3.new(1,0,1)
   local direction=if delta.Magnitude>.001 then delta.Unit else s.f.root.CFrame.LookVector
   Knockback.Slide(target,root,direction,studs(cfg.push*count),params)
  end
 end
end
local function perform(m,s,now,spell,rank,enemy,victim)
 local f=s.f
 local id=spell.id
 local origin=f.root.Position
 local stats=Stats.GetForModel(m)
 local agi,int=stats.Agility,stats.Intelligence
 local function waitFor(offset)
  while true do
   if active[m]~=s or s.at~=now or s.cast~=id or not Damage.CanAct(m) or (s.player and s.player.Character~=m)
    or f.logic.mode=="Stunned" or m:GetAttribute("SoulHeld") or (f.sleep and f.sleep.active) then return false end
   if clock()>=now+offset then return true end
   Run.Heartbeat:Wait()
  end
 end
 if id=="NejiSpin" then
  spin(m,s,now,origin,rank,agi,waitFor)
 elseif id=="NejiPalm" or id=="NejiTwin" then
  local center=origin+f.root.CFrame.LookVector*studs(85)
  if not waitFor(.4) then return end
  local twin=id=="NejiTwin"
  for _,target in Field.near(m,center,studs(spell.radius)) do
   if visible(m,target,origin) then
    push(f,target,(if twin then 350 else 60+40*rank)+2*agi,if twin then .9 else 1.5,if twin then 60 else 46,if twin then 400 else 160+40*rank)
   end
  end
  waitFor(spell.duration)
 elseif id=="NejiBurst" then
  local hit={}
  for i=0,6 do
   if not waitFor(i*.1) then return end
   for _,target in Field.near(m,origin,studs(150+15*i)) do
    if not hit[target] and visible(m,target,origin) then
     hit[target]=true
     push(f,target,150+50*rank+2*agi,.35,43)
    end
   end
  end
  waitFor(.7)
 elseif id=="Neji64" then
  local life=enemy:GetAttribute("LifeId")
  local power,drain=D.pulse64(rank,agi,int)
  local cfg=D.Palms
  local leash=math.max(8,(victim.root.Position-origin).Magnitude+1)
  s.drop=Fighters.HoldForChannel(victim,s.lock)
  for i=1,cfg.pulses do
   if not waitFor((i-1)*cfg.interval) or victim.releaseHold~=s.drop
    or life~=enemy:GetAttribute("LifeId") or not valid(m,enemy)
    or (victim.root.Position-f.root.Position).Magnitude>leash
    or not visible(m,enemy,f.root.Position) then return end
   if Damage.Apply(m,victim.humanoid,power,"Pure",i==1)<=0 then return end
   if m:GetAttribute("NejiEye") then burn(enemy,drain) end
   if victim.humanoid.Health<=0 then return end
   if i==cfg.pulses then
    Fighters.StunSpell(victim,3)
    dropHold(s)
    local untilAt=clock()+6
    enemy:SetAttribute("NejiSilenceUntil",untilAt)
    task.delay(6,function()
     if enemy.Parent and enemy:GetAttribute("NejiSilenceUntil")==untilAt then enemy:SetAttribute("NejiSilenceUntil",nil) end
    end)
   end
  end
  waitFor(spell.duration)
 elseif id=="Neji128" then
  local interval=D.Field.interval
  for i=1,math.floor(spell.duration/interval) do
   if i==math.ceil(2/interval) and waitFor(2) then voice(m,"Neji128End") end
   if not waitFor(interval*i) then return end
   fieldPulse(f,origin,agi,int)
  end
  waitFor(spell.duration)
 end
end
function Neji.TryCast(player:Player?,id:string,now:number,target:any,bot:any?)
 if bot and (player or id~=bot.spec.spell or bot.spec.spell~="NejiPalm" or not bot.model:GetAttribute("TrainingBotId")) then return false,"Unavailable" end
 local m=if bot then bot.model else player.Character
 local spell=D.Spells[id]
 local profile=if bot then bot.profile else Progress.Get(player)
 local session=if bot then bot else Resource.Get(player)
 if not spell or not m or m:GetAttribute("HeroId")~="Neji" or not profile or not session then return false,"Unavailable" end
 local f=Fighters.GetOrCreate(m)
 local rank=profile.Learned[spell.line] or 0
 if rank<1 or (id=="NejiTwin" and rank<5) then return false,"Unlearned" end
 local s=active[m]
 if s and s.cast=="NejiSpin" and id==s.cast then finish(m,s);return true,"Accepted" end
 if not f or not Fighters.CanStartAbility(f) or (f.castLockUntil or 0)>now or (s and s.cast) then return false,"Busy" end
 local free=not bot and Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
 local key=D.key(id)
 if not free and (m:GetAttribute("Ready_"..key) or 0)>now then return false,"Cooldown" end
 local cost=D.cost(id,rank,id=="NejiEye" and m:GetAttribute("NejiEye")==true)
 cost=GearPrice.price(m,id,cost)
 if session.pool.mana<cost then return false,"Mana" end
 local origin=f.root.Position
 local point=origin
 local victim
 if spell.target=="Enemy" then
  if typeof(target)~="Instance" or not target:IsA("Model") or not valid(m,target) then return false,"Target" end
  point=target.HumanoidRootPart.Position
  if not visible(m,target,origin) then return false,"Blocked" end
  if not Strike.inCastRange(f,target,now,studs(spell.range)) then return false,"Range" end
  victim=Fighters.GetOrCreate(target)
  if not victim or victim.logic.holdUntil then return false,"Target" end
 elseif spell.target=="Point" then
  if typeof(target)~="Vector3" then return false,"Target" end
  point=target
  if not ((point-origin).Magnitude<=studs(spell.range)) then return false,"Range" end
 end
 if not s then s=bind(player,m,f,session) end
 session.pool.mana-=cost;session.nextPublish=0
 if id~="NejiSpin" then resetClock(m,key,rank,free) end
 if Artifact.cast(m,id,cost,now,if victim then target else nil) then return true,"Accepted" end
 if id=="NejiSight" then
  m:SetAttribute("NejiForward",not m:GetAttribute("NejiForward"))
  updateEye(m)
  return true,"Accepted"
 end
 if id=="NejiEye" then eye(m,s,rank);return true,"Accepted" end
 local facing=(point-origin)*Vector3.new(1,0,1)
 if facing.Magnitude>.05 then f.root.CFrame=CFrame.lookAt(origin,origin+facing) end
 s.cast=id;s.at=now;s.free=free;s.rank=rank;s.lock=now+spell.duration
 Fighters.LockCast(f,s.lock)
 m:SetAttribute("NejiCastAt",now);m:SetAttribute("NejiCast",id);m:SetAttribute("NejiBusyUntil",s.lock)
 if id=="NejiSpin" or id=="NejiBurst" then m:SetAttribute("NejiGuardUntil",s.lock) end
 voice(m,id)
 fx(m,id,origin,if id=="Neji64" then target else nil)
 task.spawn(function()
  local ok,err=pcall(perform,m,s,now,spell,rank,target,victim)
  if s.at==now then finish(m,s) end
  if not ok then warn("Neji",id,err) end
 end)
 return true,"Accepted"
end
function Neji.Contact(f,target)
 local m=f.character
 local rank=m:GetAttribute("NejiEyeRank")
 if not rank or math.random(100)>15+3*rank or not valid(m,target) then return end
 local p=Players:GetPlayerFromCharacter(m)
 if not p then return end
 burn(target,20+10*rank)
 Field.hit(m,target,1.5*Stats.Get(p).Agility,0,true)
 fx(m,"Strike",target:GetPivot().Position,target)
end
function Neji.Start()
 Combat.SetHeroHandlers("Neji",function() return false end,function(f) return not f.character:GetAttribute("NejiCast") end,Neji.Contact)
 Damage.RegisterIncoming("Neji",function(m,amount,kind)
  if (m:GetAttribute("NejiGuardUntil") or 0)>clock() then return 0 end
  if m:GetAttribute("NejiCast")=="Neji128" then
   if kind=="Attack" or kind=="Physical" then return 0 end
   if kind~="Pure" then return amount*.2 end
  end
  return amount
 end)
 local function bind(player) player.CharacterRemoving:Connect(release) end
 for _,p in Players:GetPlayers() do bind(p) end
 Players.PlayerAdded:Connect(bind)
end
return Neji
