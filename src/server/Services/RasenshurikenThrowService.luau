--!strict
local Barrier=require(script.Parent.KyuinBarrier)
local Shared=game.ReplicatedStorage.Shared
local Rules=require(Shared.Abilities.RasenshurikenThrowRules)
local Units=require(Shared.Abilities.WorldUnits)
local Reach=require(Shared.Combat.AbilityReach)
local Structures=require(Shared.Game.StructureRules)
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
type Flight={previous:Vector3?,id:number,source:Model,target:Model,origin:Vector3,direction:Vector3,at:number,tick:number,released:boolean,returns:boolean,paired:boolean,radius:number,growth:number,upgradeBase:number?,strength:()->number,valid:()->boolean}
type Area={id:number,tick:number,source:Model,position:Vector3,at:number,nextAt:number,radius:number,growth:number,strength:()->number,valid:()->boolean}
local flights:{Flight}={};local areas:{Area}={};local serial=0
local S={Visual=Instance.new("BindableEvent")}
local function params(source:Model):RaycastParams
 local p=RaycastParams.new();p.FilterType=Enum.RaycastFilterType.Exclude;p.RespectCanCollide=true
 local excluded:{Instance}={source}
 for model in Fighters.GetAll() do table.insert(excluded,model) end
 p.FilterDescendantsInstances=excluded;return p
end
function S.Begin(source:Model,target:Model,now:number,strength:()->number,valid:()->boolean,returns:boolean?,paired:boolean?,upgradeBase:number?):boolean
 local root=source:FindFirstChild("HumanoidRootPart")
 local victim=Fighters.Get(target)
 if not root or not root:IsA("BasePart") or not victim or not Damage.CanDamage(source,target)
  or Structures.isStructure(target:GetAttribute("EntityKind")) then return false end
 local delta=victim.root.Position-root.Position
 if not Rules.finite(delta.Magnitude) or Reach.distance(target,delta)>Rules.Range or #flights>=32 then return false end
 serial+=1
 local flight:Flight={id=serial,source=source,target=target,origin=root.Position,direction=root.CFrame.LookVector,at=now+Rules.Windup,tick=0,released=false,returns=returns==true and paired~=true,paired=paired==true,radius=if returns or paired then 300 else 250,growth=if paired then 30 else 40,upgradeBase=upgradeBase,strength=strength,valid=valid}
 table.insert(flights,flight)
 return true
end
local function detonate(f:Flight,position:Vector3,at:number)
 table.insert(areas,{id=f.id,tick=0,source=f.source,position=position,at=at+Rules.ImpactDelay,nextAt=at+Rules.ImpactDelay,radius=f.radius,growth=f.growth,strength=f.strength,valid=f.valid})
 S.Visual:Fire({kind="RasenshurikenDetonate",id=f.id,position=position,radius=Units.toStuds(f.radius),startAt=at+Rules.ImpactDelay,duration=Rules.Duration,growthTicks=f.growth})
end
function S.Update(now:number)
 for i=#flights,1,-1 do
  local f=flights[i]
  if not f.valid() then S.Visual:Fire({kind="RasenshurikenFlightEnd",id=f.id,position=f.origin});table.remove(flights,i);continue end
  if now<f.at then continue end
  local victim=Fighters.Get(f.target)
  if not f.released then
   local root=f.source:FindFirstChild("HumanoidRootPart")
   if not root or not root:IsA("BasePart") or not victim or not Damage.CanDamage(f.source,f.target) then
    S.Visual:Fire({kind="RasenshurikenFlightEnd",id=f.id});table.remove(flights,i);continue
   end
   f.origin=root.Position
   local delta=victim.root.Position-root.Position;local angle=Rules.angle(delta.X,delta.Z)
   f.direction=Vector3.new(math.cos(angle),0,math.sin(angle));f.released=true
   S.Visual:Fire({kind="RasenshurikenFlight",id=f.id,source=f.source,position=f.origin,direction=f.direction,releaseAt=f.at,returns=f.returns,paired=f.paired,upgradeBase=f.upgradeBase})
  end
  local hit=false
  local lastTick=if f.returns then 66 else 33
  while f.tick<lastTick do
   local nextTick=f.tick+1
   local tickAt=f.at+(if nextTick<=33 then nextTick*.03 else 1+(nextTick-33)*.03)
   if tickAt>now then break end
   local side=Vector3.new(-f.direction.Z,0,f.direction.X)
   local offset=if f.paired then (if f.tick==0 then 60 else 101+45*f.tick) else Rules.offset(f.tick,f.returns)
   local old=f.origin+f.direction*Units.toStuds(offset)+(if f.paired then side*Units.toStuds(if f.tick==0 then 120*math.sin(math.rad(60)) else 50) else Vector3.zero)
   local previous=f.previous or f.origin
   f.previous=old
   f.tick=nextTick
   if Barrier.absorb(f.source,previous,old) then
    S.Visual:Fire({kind="RasenshurikenFlightEnd",id=f.id,position=old});hit=true;break
   end
   if victim and Damage.CanDamage(f.source,f.target)
    and Reach.distance(f.target,(victim.root.Position-old)*Vector3.new(1,0,1))<=Units.toStuds(Rules.ContactRadius) then
    Fighters.StunSpell(victim,4.5);detonate(f,victim.root.Position,tickAt);hit=true;break
   end
  end
  if hit then table.remove(flights,i)
  elseif now>=f.at+(if f.returns then 2 else 1) then
   if f.returns then S.Visual:Fire({kind="RasenshurikenFlightEnd",id=f.id})
   else detonate(f,f.origin+f.direction*Units.toStuds(if f.paired then 101+45*33 else Rules.offset(33,false))+(if f.paired then Vector3.new(-f.direction.Z,0,f.direction.X)*Units.toStuds(50) else Vector3.zero),f.at+1) end
   table.remove(flights,i)
  end
 end
 for i=#areas,1,-1 do
  local a=areas[i]
  if not a.valid() then S.Visual:Fire({kind="RasenshurikenAreaEnd",id=a.id,position=a.position});table.remove(areas,i);continue end
  while a.nextAt<=now and a.nextAt<a.at+Rules.Duration do
   local radius=Units.toStuds(a.radius+5*math.clamp(a.tick+1,0,a.growth))
   local rayParams=params(a.source)
   for model,fighter in Fighters.GetAll() do
    local delta=fighter.root.Position-a.position
    if (delta*Vector3.new(1,0,1)).Magnitude<=radius and not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(a.source,model) then
     Damage.Apply(a.source,fighter.humanoid,Rules.pulse(a.strength()))
     local pull=-delta*Vector3.new(1,0,1)
     if pull.Magnitude>.001 and not fighter.root.Anchored then
      local step=pull.Unit*math.min(Units.toStuds(4),pull.Magnitude)
      if not workspace:Blockcast(fighter.root.CFrame,fighter.root.Size,step,rayParams) then fighter.root.CFrame+=step end
     end
    end
   end
   a.tick+=1;a.nextAt=a.at+a.tick*Rules.Interval
  end
  if now>=a.at+Rules.Duration then S.Visual:Fire({kind="RasenshurikenAreaEnd",id=a.id,position=a.position});table.remove(areas,i) end
 end
end
function S.Reset()
 for _,f in flights do S.Visual:Fire({kind="RasenshurikenFlightEnd",id=f.id}) end
 for _,a in areas do S.Visual:Fire({kind="RasenshurikenAreaEnd",id=a.id,position=a.position}) end
 table.clear(flights);table.clear(areas)
end
return S
