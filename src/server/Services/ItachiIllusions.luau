--!nonstrict
-- Status ownership is per victim. A later effect never releases an older
-- channel's replacement or restores resources from a previous life.
local Players=game:GetService("Players")
local Field=require(script.Parent.KakashiField)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Resource=require(script.Parent.NarutoAbilityService)
local I={}
local now=function() return workspace:GetServerTimeNow() end
local loops={}
local holds={}
local function drain(target,n)
 local p=Players:GetPlayerFromCharacter(target)
 local s=p and Resource.Get(p)
 if s then s.pool.mana=math.max(0,s.pool.mana-n);s.nextPublish=0 end
end
local function endHold(target,token)
 if holds[target]~=token then return end
 holds[target]=nil
 token.release()
 if token.seal then
  target:SetAttribute("ItachiSealed",nil)
  Field.hide(target,"ItachiSeal",false)
 end
end
local function hold(s,target,duration,seal)
 local f=Fighters.GetOrCreate(target)
 if not f or f.logic.holdUntil or f.root.Anchored then return nil end
 local token={owner=s,release=Fighters.HoldForChannel(f,now()+duration),seal=seal}
 holds[target]=token
 if seal then target:SetAttribute("ItachiSealed",true);Field.hide(target,"ItachiSeal",true) end
 task.delay(duration,endHold,target,token)
 return token
end
function I.available(t)
 return not holds[t] and not loops[t] and (t:GetAttribute("ItachiResistUntil") or 0)<=now() and not t:GetAttribute("SoulHeld")
end
function I.reset(s)
 for t,token in holds do if token.owner==s then endHold(t,token) end end
 for t,token in loops do if token.owner==s then loops[t]=nil end end
end
function I.cast(s,id,t,int,source)
 local f=Fighters.GetOrCreate(t)
 if not f then return end
 local origin=f.root.Position
 local life=t:GetAttribute("LifeId")
 local function valid()
  return s.current() and t.Parent and t:GetAttribute("LifeId")==life and Damage.CanDamage(s.model,t)
 end
 local function resist(sec)
  t:SetAttribute("ItachiResistUntil",now()+sec+2)
 end
 local function pulse(name,duration)
  s.fx(name,origin,t,duration,source)
 end
 if id=="ItachiSeal" then
  pulse("Windup",.7)
  task.delay(.7,function()
   if valid() and s.form==2 and s.f.logic.mode~="Stunned" and not s.f.sleep and (s.f.root.Position-f.root.Position).Magnitude<22
    and hold(s,t,3,true) then pulse(id,3) end
  end)
 elseif id=="ItachiLoop" then
  local token={owner=s,attacks=0}
  loops[t]=token
  pulse(id,5)
  task.spawn(function()
   local last=origin
   local moved=0
   for _=1,50 do
    task.wait(.1)
    if loops[t]~=token or not valid() then
     if loops[t]==token then loops[t]=nil end
     return
    end
    local point=f.root.Position
    moved+=(point-last).Magnitude;last=point
   end
   local duration=math.min(2.5,.5+moved/20+token.attacks*.4)
   token.hold=hold(s,t,duration)
   if not token.hold then loops[t]=nil;return end
   resist(duration);pulse("LoopHold",duration)
   task.wait(duration)
   if loops[t]==token then
    loops[t]=nil
    if valid() then t:SetAttribute("ItachiDisarmUntil",now()+2) end
   end
  end)
 elseif id=="ItachiTsuki" then
  local token=hold(s,t,3.05)
  if not token then return end
  pulse(id,3);resist(3)
  local lock=now()+3
  Fighters.LockCast(s.f,lock)
  task.spawn(function()
   local begin=now()
   for i=1,6 do
    task.wait(math.max(.001,begin+i*.5-now()))
    if holds[t]~=token or not valid() or not s.model:GetAttribute("ItachiEye") or s.f.logic.mode=="Stunned" or s.f.sleep then break end
    Field.hit(s.model,t,int*.5,0)
    s.f.humanoid.Health=math.max(1,s.f.humanoid.Health-int*.25)
   end
   endHold(t,token)
   if s.f.castLockUntil==lock then Fighters.LockCast(s.f,0) end
  end)
 elseif id=="ItachiPaper" then
  local token=hold(s,t,2)
  if not token then return end
  resist(2);pulse(id,2)
  task.spawn(function()
   for i=1,10 do
    if not valid() or holds[t]~=token then break end
    drain(t,10);task.wait(.2)
   end
  end)
 else
  local duration=if id=="ItachiUtakata" then 3.7 else 3
  Field.illusion(t,now())
  local sleep=f.sleep
  if not sleep then return end
  sleep.untilAt=now()+duration
  t:SetAttribute("SleepUntil",sleep.untilAt);t:SetAttribute("SasukeGenjutsuUntil",sleep.untilAt)
  resist(duration);pulse(id,duration)
  if id=="ItachiBind" then drain(t,80)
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
 local track=loops[attacker]
 if track and not track.hold then track.attacks+=1 end
 local token=loops[target]
 if not token or not token.hold or holds[target]~=token.hold then return end
 loops[target]=nil
 endHold(target,token.hold)
 if token.owner.current() then
  local hp=target:FindFirstChildOfClass("Humanoid")
  if hp then Damage.Apply(token.owner.model,hp,math.min(700,.15*hp.MaxHealth),"Pure") end
 end
end)
return I
