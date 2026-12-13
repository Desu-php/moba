--!nonstrict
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
 if session and player.Character==target then
  session.pool.mana=math.max(0,session.pool.mana-amount)
  session.nextPublish=0
 end
end
local function blind(m)
 m:SetAttribute("NejiEye",nil)
 m:SetAttribute("NejiEyeRank",nil)
 m:SetAttribute("NejiEyeUntil",nil)
end
local function release(m)
 local state=active[m]
 if not state then return end
 active[m]=nil
 state.died:Disconnect()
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
function Neji.Ready(player)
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
local function eye(m,s,rank)
 if m:GetAttribute("NejiEye") then blind(m);return end
 s.nextDrain=clock()+1
 m:SetAttribute("NejiEyeAt",clock())
 m:SetAttribute("NejiEyeRank",rank)
 m:SetAttribute("NejiEye",true)
 updateEye(m)
 voice(m,"NejiEye")
 fx(m,"NejiEye",s.f.root.Position)
 task.spawn(function()
  local token=clock()
  s.eyeToken=token
  while active[m]==s and s.eyeToken==token and m:GetAttribute("NejiEye") do
   local now=clock()
   if now>=(m:GetAttribute("NejiEyeUntil") or math.huge) or s.session.pool.mana<=20 then blind(m);break end
   if now>=s.nextDrain then
    s.nextDrain+=1
    s.session.pool.mana-=10;s.session.nextPublish=0
   end
   task.wait(.12)
  end
 end)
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
 params.FilterDescendantsInstances={f.character,enemy}
 params.CollisionGroup=root.CollisionGroup
 params.RespectCanCollide=true
 local floor=workspace:Raycast(point+Vector3.yAxis*3,-Vector3.yAxis*10,params)
 if not floor or floor.Normal.Y<.55 then return false end
 local goal=floor.Position+Vector3.yAxis*(f.humanoid.HipHeight+root.Size.Y*.5)
 local delta=goal-root.Position
 if delta.Magnitude>46 or math.abs(delta.Y)>4 then return false end
 if delta.Magnitude>.05 and workspace:Blockcast(root.CFrame,Vector3.new(1.8,3,1.8),delta,params) then return false end
 local look=if enemy then (enemy.HumanoidRootPart.Position-goal)*Vector3.new(1,0,1) else root.CFrame.LookVector
 root.AssemblyLinearVelocity=Vector3.zero
 root.CFrame=CFrame.lookAt(goal,goal+(if look.Magnitude>.01 then look else root.CFrame.LookVector))
 return true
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
local function perform(m,s,now,spell,rank,enemy)
 local f=s.f
 local id=spell.id
 local origin=f.root.Position
 local stats=Stats.Get(s.player)
 local agi,int=stats.Agility,stats.Intelligence
 local function waitFor(offset)
  while true do
   if active[m]~=s or s.at~=now or s.cast~=id or not Damage.CanAct(m) or s.player.Character~=m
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
  local victim=Fighters.GetOrCreate(enemy)
  if not victim then return end
  Fighters.StunSpell(victim,.32)
  local life=enemy:GetAttribute("LifeId")
  local power,drain=D.pulse64(rank,agi,int)
  for i=1,16 do
   if not waitFor(.1+i*.125) or life~=enemy:GetAttribute("LifeId") or not valid(m,enemy)
    or (victim.root.Position-f.root.Position).Magnitude>8 or not visible(m,enemy,f.root.Position) then return end
   if Damage.Apply(m,victim.humanoid,power,"Pure",i==1)<=0 then return end
   if m:GetAttribute("NejiEye") then burn(enemy,drain) end
   if victim.humanoid.Health<=0 then return end
   Fighters.StunSpell(victim,if i==16 then 3 else .28)
   if i==16 then
    local untilAt=clock()+6
    enemy:SetAttribute("NejiSilenceUntil",untilAt)
    task.delay(6,function()
     if enemy.Parent and enemy:GetAttribute("NejiSilenceUntil")==untilAt then enemy:SetAttribute("NejiSilenceUntil",nil) end
    end)
   end
  end
  waitFor(spell.duration)
 elseif id=="Neji128" then
  for i=1,26 do
   if i==7 and waitFor(2) then voice(m,"Neji128End") end
   if not waitFor(.3*i) then return end
   local choices=Field.near(m,origin,studs(spell.radius))
   local target=if #choices>0 then choices[math.random(#choices)] else nil
   if not target then
    if (f.root.Position-origin).Magnitude>.5 then step(f,origin,nil) end
   elseif visible(m,target,origin) then
    local pos=target.HumanoidRootPart.Position
    local delta=(origin-pos)*Vector3.new(1,0,1)
    local offset=if delta.Magnitude>.2 then delta.Unit else -f.root.CFrame.LookVector
    if step(f,pos+offset*3.65,target) then
     Field.hit(m,target,10+.5*agi,0,true)
     fx(m,"Strike",pos,target)
    end
   end
  end
  waitFor(8)
 end
end
function Neji.TryCast(player,id,now,target)
 local m=player.Character
 local spell=D.Spells[id]
 local profile=Progress.Get(player)
 local session=Resource.Get(player)
 if not spell or not m or m:GetAttribute("HeroId")~="Neji" or not profile or not session then return false,"Unavailable" end
 local f=Fighters.GetOrCreate(m)
 local rank=profile.Learned[spell.line] or 0
 if rank<1 or (id=="NejiTwin" and rank<5) then return false,"Unlearned" end
 local s=active[m]
 if s and s.cast=="NejiSpin" and id==s.cast then finish(m,s);return true,"Accepted" end
 if not f or f.logic.mode~="Idle" or f.logic.nextAttackAt>now or (f.castLockUntil or 0)>now or (f.sleep and f.sleep.active) or (s and s.cast) then return false,"Busy" end
 local free=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
 local key=D.key(id)
 if not free and (m:GetAttribute("Ready_"..key) or 0)>now then return false,"Cooldown" end
 local cost=D.cost(id,rank,id=="NejiEye" and m:GetAttribute("NejiEye")==true)
 if session.pool.mana<cost then return false,"Mana" end
 local origin=f.root.Position
 local point=origin
 if spell.target=="Enemy" then
  if typeof(target)~="Instance" or not target:IsA("Model") or not valid(m,target) then return false,"Target" end
  point=target.HumanoidRootPart.Position
  if not visible(m,target,origin) then return false,"Target" end
 elseif spell.target=="Point" then
  if typeof(target)~="Vector3" then return false,"Target" end
  point=target
 end
 if not ((point-origin).Magnitude<=studs(spell.range)) then return false,"Range" end
 if not s then
  s={player=player,f=f,session=session,died=f.humanoid.Died:Once(function() release(m) end)}
  active[m]=s
 end
 session.pool.mana-=cost;session.nextPublish=0
 if id~="NejiSpin" then resetClock(m,key,rank,free) end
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
  local ok,err=pcall(perform,m,s,now,spell,rank,target)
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
