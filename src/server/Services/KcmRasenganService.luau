--!strict
local Shared=game.ReplicatedStorage.Shared
local Rules=require(Shared.Abilities.KcmRasenganRules)
local Units=require(Shared.Abilities.WorldUnits)
local Reach=require(Shared.Combat.AbilityReach)
local Structures=require(Shared.Game.StructureRules)
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
type Cast={id:number,kind:string,source:Model,target:Model?,position:Vector3,direction:Vector3,at:number,tick:number,hit:boolean,pushTicks:number,caught:{[Model]:boolean},strength:()->number,valid:()->boolean}
local casts:{Cast}={};local serial=0
local S={Visual=Instance.new("BindableEvent")}
local function move(model:Model,delta:Vector3)
 local root=model:FindFirstChild("HumanoidRootPart");if not root or not root:IsA("BasePart") or delta.Magnitude<.001 then return end
 local p=RaycastParams.new();p.RespectCanCollide=true
 local excluded:{Instance}={};for m in Fighters.GetAll() do table.insert(excluded,m) end;p.FilterDescendantsInstances=excluded
 local hit=workspace:Blockcast(root.CFrame,root.Size,delta,p)
 model:PivotTo(model:GetPivot()+(if hit then delta.Unit*math.max(0,hit.Distance-.02) else delta))
end
local function event(c:Cast,kind:string)
 S.Visual:Fire({kind=kind,id=c.id,source=c.source,position=c.position,direction=c.direction,ability=c.kind,at=c.at})
end
local function burst(c:Cast,position:Vector3,radius:number)
 c.hit=true
 for model,f in Fighters.GetAll() do
  if not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(c.source,model)
   and ((f.root.Position-position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(radius) then Damage.Apply(c.source,f.humanoid,Rules.damage(c.kind,c.strength())) end
 end
 event(c,"KcmRasenganHit")
end
function S.Begin(source:Model,kind:string,target:Model?,now:number,strength:()->number,valid:()->boolean):boolean
 local root=source:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") or #casts>=32 then return false end
 if kind=="RasenRangan" then
  local victim=if target then Fighters.Get(target) else nil
  if not victim or not target or not Damage.CanDamage(source,target) or Structures.isStructure(target:GetAttribute("EntityKind"))
   or Reach.distance(target,victim.root.Position-root.Position)>Units.toStuds(600) then return false end
 end
 serial+=1
 local c:Cast={id=serial,kind=kind,source=source,target=target,position=root.Position-root.CFrame.RightVector*Units.toStuds(100),direction=root.CFrame.LookVector,
  at=now,tick=0,hit=false,pushTicks=0,caught={},strength=strength,valid=valid}
 if kind~="RasenRangan" then c.position=root.Position end
 table.insert(casts,c);event(c,"KcmRasenganStart");return true
end
function S.Update(now:number)
 for i=#casts,1,-1 do
  local c=casts[i];local elapsed=now-c.at
  if not c.valid() or elapsed>15 then event(c,"KcmRasenganEnd");table.remove(casts,i);continue end
  local root=c.source:FindFirstChild("HumanoidRootPart")
  if not root or not root:IsA("BasePart") then event(c,"KcmRasenganEnd");table.remove(casts,i);continue end
  local done=false
  if c.kind=="RasenRangan" then
   local target=c.target;local victim=if target then Fighters.Get(target) else nil
   if not target or not victim or not Damage.CanDamage(c.source,target) then done=true
   else
    while c.at+1+(c.tick+1)*.03<=now and not done do
     c.tick+=1
     if c.hit then
      move(target,c.direction*Units.toStuds(30));c.pushTicks+=1;done=c.pushTicks>=23
     else
      local delta=(victim.root.Position-c.position)*Vector3.new(1,0,1)
      if delta.Magnitude>.001 then c.direction=delta.Unit end
      c.position+=c.direction*Units.toStuds(25)
      if Reach.distance(target,delta)<=Units.toStuds(100) then
       c.hit=true;Damage.Apply(c.source,victim.humanoid,Rules.damage(c.kind,c.strength()),nil,true);event(c,"KcmRasenganHit")
      end
     end
    end
    if not c.hit then event(c,"KcmRasenganMove") end
   end
  else
   local pull=c.kind=="RasenKyugan";local duration=if pull then 1.6 else .8
   while (c.tick+1)*.03<=math.min(elapsed,duration) do
    c.tick+=1;local t=c.tick*.03
    if pull and t>1 and not c.hit then burst(c,root.Position,200) end
    local radius=Units.toStuds(if pull then 500 else 200+(c.tick-1)*10)
    for model,f in Fighters.GetAll() do
     if not Damage.CanDamage(c.source,model) or Structures.isStructure(model:GetAttribute("EntityKind")) then continue end
     local delta=(f.root.Position-root.Position)*Vector3.new(1,0,1)
     if (pull and t>1 and c.caught[model]) or (t<=(if pull then 1 else duration) and delta.Magnitude<=radius) then
      c.caught[model]=true
      if delta.Magnitude>.001 then move(model,delta.Unit*Units.toStuds(if pull and t<=1 then -math.min(20,delta.Magnitude*16) elseif pull then 20 else 10)) end
     end
    end
   end
   if not c.hit and elapsed>=(if pull then 1 else .8) then
    burst(c,root.Position,if pull then 200 else 200+26*10+20)
   end
   done=elapsed>=duration
  end
  if done then event(c,"KcmRasenganEnd");table.remove(casts,i) end
 end
end
function S.Reset() for _,c in casts do event(c,"KcmRasenganEnd") end;table.clear(casts) end
return S
