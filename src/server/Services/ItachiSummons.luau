--!nonstrict
local AttackRules = require(game.ReplicatedStorage.Shared.Combat.BasicAttackRules)
local Field=require(script.Parent.KakashiField)
local Damage=require(script.Parent.DamageService)
local Targets=require(script.Parent.AbilityTargetService)
local Targeting=require(script.Parent.SummonTargeting)
local Illusions=require(script.Parent.ItachiIllusions)
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local Reach=require(game.ReplicatedStorage.Shared.Combat.AbilityReach)
local Displacement=require(script.Parent.AbilityDisplacementService)
local Units=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits)
local Summons={}
local function clock() return workspace:GetServerTimeNow() end
local function reveal(s)
 if s.hidden then
  s.hidden=nil
  Field.hide(s.model,"ItachiWater",false)
  s.model:SetAttribute("ItachiHidden",nil)
 end
end
function Summons.reset(s)
 reveal(s)
 for _,key in {"decoy","crow"} do
  local model=s[key];s[key]=nil
  if model then model:Destroy() end
 end
 if s.contact then s.contact:Disconnect();s.contact=nil end
 s.detonate=nil
 s.model:SetAttribute("ItachiDecoy",nil)
end
local function explode(s,pos,facing,amount)
 local wave=D.WaterWave
 local m=s.model
 local now=clock()
 s.fx("WaterBurst",pos,nil,wave.duration)
 -- Keep the detonation point independent of the invisible caster and the destroyed clone.
 for _,target in Field.near(m,pos,Units.toStuds(D.Spells.ItachiWater.radius)) do
  local hp=target:FindFirstChildOfClass("Humanoid")
  local root=target:FindFirstChild("HumanoidRootPart")
  if not hp or not root then continue end
  local delta=(root.Position-pos)*Vector3.new(1,0,1)
  local direction=if delta.Magnitude>.001 then delta.Unit else facing
  if Damage.Apply(m,hp,amount,"Area",true)<=0 or hp.Health<=0 then continue end
  -- Damage can register a fresh creep and assign its first LifeId.
  local life=target:GetAttribute("LifeId")
  Displacement.Begin(m,target,now,wave.duration,0,0,wave.step,wave.interval,function()
   return s.current() and hp.Parent==target and hp.Health>0 and target:GetAttribute("LifeId")==life
    and Damage.CanDamage(m,target)
  end,nil,nil,direction)
 end
end
function Summons.water(s,rank,stats)
 local m=s.model
 local copy=Field.summon(m,"WaterDecoy",1,nil,20,0,stats.Agility,s.current)
 if not copy then return end
 local root=copy.PrimaryPart
 s.decoy=copy
 m:SetAttribute("ItachiDecoy",true)
 local hidden=clock()
 s.hidden=hidden
 Field.hide(m,"ItachiWater",true)
 m:SetAttribute("ItachiHidden",true)
 task.delay(3,function() if s.hidden==hidden then reveal(s) end end)
 local function detonate(destroying)
  if s.decoy~=copy then return end
  s.decoy=nil;s.detonate=nil
  m:SetAttribute("ItachiDecoy",nil)
  if s.contact then s.contact:Disconnect();s.contact=nil end
  local pos=root.Position
  if s.current() then
   local look=root.CFrame.LookVector*Vector3.new(1,0,1)
   explode(s,pos,if look.Magnitude>.001 then look.Unit else Vector3.zAxis,60*rank+stats.Agility)
  end
  if not destroying and copy.Parent then copy:Destroy() end
 end
 s.detonate=detonate
 s.contact=Damage.AttackAttempt.Event:Connect(function(_,target) if target==copy then detonate() end end)
 copy.Humanoid.Died:Once(detonate)
 copy.Destroying:Once(function() detonate(true) end)
 task.delay(20,detonate)
end
function Summons.crow(s,point,rank,book,stats)
 local m=s.model
 local token={}
 s.crowToken=token
 if s.crow then s.crow:Destroy();s.crow=nil end
 local foe=Field.near(m,point,100/16)[1]
 if foe and not Targets.Visible(m,foe,s.f.root.Position,foe:GetPivot().Position) then foe=nil end
 if foe then
  foe:SetAttribute("ItachiBlindAttack",clock()+4)
  s.fx("Feathers",point,foe,4)
 end
 local function active() return s.crowToken==token and s.current() end
 task.delay(if foe then 4 else 0,function()
  if not active() then return end
  if foe and (not Targeting.canTrack(m,foe) or (foe:GetPivot().Position-s.f.root.Position).Magnitude>45) then foe=nil end
  local duration=(if foe then 6 else 10)+4*rank
  local clone=Field.summon(m,"Crow",1,foe,duration,.5 * AttackRules.cloneAttack(10 * stats.AttackDamageMultiplier, stats),stats.Agility,active)
  if not clone then return end
  s.crow=clone;s.fx("Feathers",clone:GetPivot().Position,clone,.6)
  while active() and clone.Parent and clone.Humanoid.Health>0 do
   task.wait(.35)
   if not active() or not clone.Parent then return end
   local pos=clone:GetPivot().Position
   for _,t in Field.near(m,pos,31.25) do
    if t:GetAttribute("EntityKind")~="Hero" or not Targeting.canTrack(clone,t) or not Targets.Visible(clone,t,pos,t:GetPivot().Position) then continue end
    for i=math.min(4,book),1,-1 do
     local id=D.Groups[D.GenjutsuSlot].ids[i]
     if (m:GetAttribute("Ready_"..id) or 0)>clock() or Reach.distance(t,pos-t:GetPivot().Position)>D.Spells[id].range/16 or not Illusions.available(t,id) then continue end
     s.cooldown(id)
     clone:SetAttribute("ItachiCast",id);clone:SetAttribute("ItachiCastAt",clock());clone:SetAttribute("ItachiDuration",.7)
     Illusions.cast(s,id,t,stats.Intelligence,clone)
     return
    end
   end
  end
 end)
end
return Summons
