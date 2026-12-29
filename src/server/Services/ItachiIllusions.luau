--!nonstrict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
-- Each illusion owns its timer. Only the physical restraint is shared.
local Players=game:GetService("Players")
local Field=require(script.Parent.KakashiField)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Resource=require(script.Parent.NarutoAbilityService)
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local Reach=require(game.ReplicatedStorage.Shared.Combat.AbilityReach)
local I={}
local now=function() return workspace:GetServerTimeNow() end
local loops={}
local holds={}
local function drain(target,n)
 local p=Players:GetPlayerFromCharacter(target)
 local s=p and Resource.Get(p)
 if s then s.pool.mana=math.max(0,s.pool.mana-n);s.nextPublish=0 end
end
local function currentHold(target)
 local group=holds[target]
 if group and (group.f.releaseHold~=group.release or Fighters.Get(target)~=group.f) then
  holds[target]=nil
  return nil
 end
 return group
end
local function holding(target,token)
 local group=currentHold(target)
 return group and group.effects[token]
end
local function publishDeadline(group)
 local latest=0
 for effect in group.effects do latest=math.max(latest,effect.deadline) end
 if latest~=group.f.logic.holdUntil then
  group.f.logic.holdUntil=latest
  Fighters.Publish(group.f)
 end
end
local function endHold(target,token,completed)
 local group=holds[target]
 if not group or not group.effects[token] then return end
 group.effects[token]=nil
 if not next(group.effects) then
  holds[target]=nil
  group.release()
 elseif currentHold(target) then
  publishDeadline(group)
 end
 if token.seal then
  local player=Players:GetPlayerFromCharacter(target)
  local spawn=player and player.RespawnLocation
  if completed and spawn and spawn.Parent and target.Parent and token.owner.current()
    and target:GetAttribute("LifeId")==token.life and target:GetAttribute("RoundId")==token.round
    and target:FindFirstChild("HumanoidRootPart") and target:FindFirstChildOfClass("Humanoid")
    and target.Humanoid.Health>0 and not target:GetAttribute("ObitoRealm") then
   target:PivotTo(spawn.CFrame+Vector3.new(0,4,0))
   target.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero
   target.HumanoidRootPart.AssemblyAngularVelocity=Vector3.zero
  end
  target:SetAttribute("ItachiSealed",nil)
  Field.hide(target,"ItachiSeal",false)
 end
end
-- Clones have a permanently anchored navigation root. HoldForChannel
-- preserves its previous anchoring and the navigation loop respects stuns.
local function blockedRoot(target,root)
 return not root or (root.Anchored and not Identity.cloneOwnerId(target))
end
local function hold(s,target,duration,seal)
 local f=Fighters.GetOrCreate(target)
 if not f then return nil end
 local group=currentHold(target)
 local deadline=now()+duration+.1
 if group then
  if seal or group.seal then return nil end
 else
  if f.logic.holdUntil or blockedRoot(target,f.root) then return nil end
  group={f=f,release=Fighters.HoldForChannel(f,deadline),effects={},seal=seal}
  holds[target]=group
 end
 local token={owner=s,life=target:GetAttribute("LifeId"),round=target:GetAttribute("RoundId"),
  deadline=deadline,seal=seal}
 group.effects[token]=true
 publishDeadline(group)
 if seal then target:SetAttribute("ItachiSealed",true);Field.hide(target,"ItachiSeal",true) end
 if seal then task.delay(duration,endHold,target,token,true) end
 return token
end
function I.available(t,id)
 -- Totsuka and other heroes' captures still require exclusive control.
 local group=currentHold(t)
 if id=="ItachiSeal" and (group or loops[t]) then return false end
 if group then return not group.seal end
 if t:GetAttribute("SoulHeld") then return false end
 if id=="ItachiPaper" or id=="ItachiTsuki" or id=="ItachiSeal" then
  local root=t:FindFirstChild("HumanoidRootPart")
  if blockedRoot(t,root) then return false end
 end
 return true
end
local function removeLoop(t,token)
 local active=loops[t]
 if not active or not active[token] then return end
 active[token]=nil
 if not next(active) then loops[t]=nil end
 if token.hold then endHold(t,token.hold) end
end
function I.reset(s)
 for t,active in loops do
  for token in active do if token.owner==s then removeLoop(t,token) end end
 end
 for t,group in holds do
  for token in group.effects do if token.owner==s then endHold(t,token) end end
 end
end
function I.cast(s,id,t,int,source)
 local f=Fighters.GetOrCreate(t)
 if not f then return end
 local origin=f.root.Position
 local life=t:GetAttribute("LifeId")
 local seconds=D.Spells[id].duration
 local function valid()
  return s.current() and t.Parent and t:GetAttribute("LifeId")==life and Damage.CanDamage(s.model,t)
 end
 local function pulse(name,duration)
  s.fx(name,origin,t,duration,source)
 end
 if id=="ItachiSeal" then
  pulse("Windup",.7)
  task.delay(.7,function()
   if valid() and s.form==2 and s.f.logic.mode~="Stunned" and not s.f.sleep and Reach.distance(t,s.f.root.Position-f.root.Position)<22
    and hold(s,t,seconds,true) then pulse(id,seconds) end
  end)
 elseif id=="ItachiLoop" then
  local token={owner=s,attacks=0}
  local active=loops[t] or {}
  loops[t]=active
  active[token]=true
  pulse(id,seconds)
  task.spawn(function()
   local start=now()
   local last=origin
   local moving=0
   for i=1,math.round(seconds/.05) do
    task.wait(math.max(0,start+i*.05-now()))
    if not active[token] or not valid() then removeLoop(t,token);return end
    local point=f.root.Position
    if ((point-last)*Vector3.new(1,0,1)).Magnitude>.025 then moving+=1 end
    last=point
    if D.loopSeconds(moving,token.attacks)>=D.LoopCap then break end
   end
   local duration=D.loopSeconds(moving,token.attacks)
   local hp=f.humanoid.Health
   local player=Players:GetPlayerFromCharacter(t)
   local pool=player and Resource.Get(player)
   local mana=pool and pool.pool.mana
   if duration>0 then
    token.hold=hold(s,t,duration)
    if not token.hold then removeLoop(t,token);return end
    pulse("LoopHold",duration)
    local begin=now()
    for i=1,math.ceil(duration) do
     task.wait(math.max(0,begin+math.min(i,duration)-now()))
     if not active[token] or not valid() or not holding(t,token.hold) then
      removeLoop(t,token);return
     end
     if i<=duration then
      f.humanoid.Health=math.min(hp,f.humanoid.MaxHealth)
      if pool and Resource.Get(player)==pool then pool.pool.mana=math.min(mana,pool.pool.maximum);pool.nextPublish=0 end
     end
    end
   end
   removeLoop(t,token)
   if valid() then t:SetAttribute("ItachiDisarmUntil",now()+D.LoopPenalty) end
  end)
 elseif id=="ItachiTsuki" then
  local token=hold(s,t,seconds)
  if not token then return end
  pulse(id,seconds)
  local begin=now()
  local lock=begin+seconds
  Fighters.LockCast(s.f,lock)
  task.spawn(function()
   for i=1,math.ceil(seconds/D.TsukiTick) do
    task.wait(math.max(0,begin+math.min(seconds,i*D.TsukiTick)-now()))
    if not holding(t,token) or not valid() or not s.model:GetAttribute("ItachiEye") or s.f.logic.mode=="Stunned" or s.f.sleep then break end
    if i*D.TsukiTick<=seconds then
     Field.hit(s.model,t,int*.5,0,true)
     s.f.humanoid.Health=math.max(1,s.f.humanoid.Health-int*.25)
    end
   end
   endHold(t,token)
   if s.f.castLockUntil==lock then Fighters.LockCast(s.f,0) end
   if s.current() and s.model:GetAttribute("ItachiCast")==id then s.model:SetAttribute("ItachiDuration",0) end
  end)
 elseif id=="ItachiPaper" then
  local token=hold(s,t,seconds)
  if not token then return end
  pulse(id,seconds)
  local begin=now()
  task.spawn(function()
   for i=1,math.round(seconds/D.PaperTick) do
    task.wait(math.max(0,begin+i*D.PaperTick-now()))
    if not valid() or not holding(t,token) then break end
    drain(t,5)
   end
   endHold(t,token)
  end)
 else
  local duration=seconds
  Fighters.Sleep(f,now(),duration,id=="ItachiBind")
  local sleep=f.sleep
  if not sleep then return end
  pulse(id,duration)
  if id=="ItachiBind" then
   drain(t,80)
  elseif id=="ItachiDark" then
   task.spawn(function()
    for i=1,3 do
     if not valid() or f.sleep~=sleep then return end
     drain(t,20);task.wait(.95)
    end
    if valid() and f.sleep==sleep then sleep.wakeSlowDuration=6 end
   end)
  elseif id=="ItachiUtakata" then
   task.delay(duration,function()
    if not s.current() then return end
    s.fx("CrowHit",origin,nil,.5,source)
    for _,enemy in Field.near(s.model,origin,140/16) do Field.hit(s.model,enemy,250+4*int,0,false,true,true) end
   end)
  end
 end
end
Damage.AttackAttempt.Event:Connect(function(attacker,target)
 local tracks=loops[attacker]
 if tracks then
  -- NotifyAttackAttempt fires at windup and again on contact.
  local serial=attacker:GetAttribute("CombatAttackSerial")
  for track in tracks do
   if not track.hold and (not serial or serial~=track.serial) then track.attacks+=1;track.serial=serial end
  end
 end
 local active=loops[target]
 if not active then return end
 for token in active do
  if not token.hold or not holding(target,token.hold) then continue end
  removeLoop(target,token)
  if token.owner.current() then
   local hp=target:FindFirstChildOfClass("Humanoid")
   if hp then Damage.Apply(token.owner.model,hp,D.LoopBreak,"Pure") end
  end
 end
end)
return I
