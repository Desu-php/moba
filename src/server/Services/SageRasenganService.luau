--!strict
local Shared=game.ReplicatedStorage.Shared
local Units=require(Shared.Abilities.WorldUnits)
local Reach=require(Shared.Combat.AbilityReach)
local Structures=require(Shared.Game.StructureRules)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
type Cast={id:number,kind:string,source:Model,target:Model?,point:Vector3,direction:Vector3,at:number,tick:number,impactAt:number?,pulses:number,strength:()->number,level:()->number,valid:()->boolean}
local casts:{Cast}={};local serial=0
local S={Visual=Instance.new("BindableEvent")}
local function move(source:Model,step:Vector3,checkTo:Vector3?):boolean
 local f=Fighters.Get(source);if not f then return false end
 local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.RespectCanCollide=true
 local exclude:{Instance}={source};for model in Fighters.GetAll() do table.insert(exclude,model) end;params.FilterDescendantsInstances=exclude
 -- For large targets, also check the gap beyond the end of the dash.
 if checkTo and workspace:Raycast(f.root.Position,checkTo-f.root.Position,params) then return false end
 if step.Magnitude<=.001 then return true end
 if workspace:Blockcast(f.root.CFrame,f.root.Size,step,params) then return false end
 f.root.CFrame+=step;f.root.AssemblyLinearVelocity=Vector3.zero;return true
end
local function area(c:Cast,initial:boolean)
 local f=Fighters.Get(c.source);if not f then return end
 local center=f.root.Position+c.direction*Units.toStuds(100)
 for model,v in Fighters.GetAll() do
  if not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(c.source,model)
   and ((v.root.Position-center)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(450) then
   Damage.Apply(c.source,v.humanoid,if initial then 90+.8*c.strength() else 45+.4*c.strength(),nil,initial)
   if initial then Fighters.StunSpell(v,4) end
  end
 end
 S.Visual:Fire({kind="SageChoPulse",id=c.id,source=c.source,position=center,initial=initial})
end
function S.Begin(source:Model,id:string,target:any,now:number,strength:()->number,level:()->number,valid:()->boolean):boolean
 local f=Fighters.Get(source);if not f or not valid() or #casts>=32 then return false end
 local point:Vector3;local victim:Model?=nil
 if id=="SageRasenganStrike" then
  if typeof(target)~="Instance" then return false end
  local instance=target :: Instance;if not instance:IsA("Model") then return false end
  local v=Fighters.Get(instance);if not v or not Damage.CanDamage(source,instance) or Structures.isStructure(instance:GetAttribute("EntityKind")) then return false end
  point=v.root.Position;victim=instance
 elseif id=="ChoOdama" then
  if typeof(target)~="Vector3" or target.X~=target.X or target.Y~=target.Y or target.Z~=target.Z then return false end
  point=target
 else return false end
 local delta=(point-f.root.Position)*Vector3.new(1,0,1)
 local distance=Reach.distance(victim,delta)
 if distance>Units.toStuds(if victim then 400 else 600) or math.abs(point.Y-f.root.Position.Y)>12 then return false end
 local direction=if delta.Magnitude>.001 then delta.Unit else f.root.CFrame.LookVector
 if victim then
  local step=direction*math.max(0,distance-3)
  if not move(source,step,if Reach.radius(victim)>0 then point else nil) then return false end
  local v=Fighters.Get(victim);if v then Fighters.StunSpell(v,3.5) end
 end
 f.root.CFrame=CFrame.lookAt(f.root.Position,f.root.Position+direction)
 serial+=1
 table.insert(casts,{id=serial,kind=id,source=source,target=victim,point=point,direction=direction,at=now,tick=0,impactAt=nil,pulses=0,strength=strength,level=level,valid=valid})
 S.Visual:Fire({kind="SageAction",id=serial,action=id,source=source,position=f.root.Position,direction=direction,startAt=now})
 return true
end
function S.Update(now:number)
 for i=#casts,1,-1 do
  local c=casts[i];local f=Fighters.Get(c.source)
  if not f or not c.valid() then S.Visual:Fire({kind="SageActionEnd",id=c.id});table.remove(casts,i);continue end
  if c.kind=="SageRasenganStrike" then
   if now>=c.at+1.5 then
    local v=if c.target then Fighters.Get(c.target) else nil
    if v and c.target and Damage.CanDamage(c.source,c.target) then Damage.Apply(c.source,v.humanoid,150+c.strength()+10*c.level(),nil,true) end
    S.Visual:Fire({kind="SageActionEnd",id=c.id});table.remove(casts,i)
   end
  else
   while not c.impactAt and c.tick<23 and c.at+(c.tick+1)*.03<=now do
    c.tick+=1
    local delta=(c.point-f.root.Position)*Vector3.new(1,0,1)
    if delta.Magnitude<=Units.toStuds(100) then c.impactAt=c.at+c.tick*.03;area(c,true)
    elseif not move(c.source,c.direction*Units.toStuds(25)) then break end
   end
   if c.impactAt then
    while c.pulses<8 and c.impactAt+(c.pulses+1)*.5<=now do c.pulses+=1;area(c,false) end
   end
   if now>=c.at+5.2 then S.Visual:Fire({kind="SageActionEnd",id=c.id});table.remove(casts,i) end
  end
 end
end
function S.Reset()
 for _,c in casts do S.Visual:Fire({kind="SageActionEnd",id=c.id}) end;table.clear(casts)
end
return S
