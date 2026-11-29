--!strict
local Art=require(script.Parent.RasenganVisual)
local Poses=require(game.ReplicatedStorage.Shared.Combat.HeroPoses)
type Effect={group:Model,source:Model,kind:string,at:number,position:Vector3,direction:Vector3,clone:Model?,orb:Art.Orb?,parts:{Part}}
local active:{[number]:Effect}={}
local V={}
local function remove(id:number)
 local e=active[id];if not e then return end
 if e.orb then Art.Destroy(e.orb) end;e.group:Destroy();active[id]=nil
end
function V.Event(m:any,parent:Folder)
 if m.kind=="KcmRasenganEnd" or m.kind=="KcmRasenganHit" and m.ability=="RasenRangan" then remove(m.id);return end
 if m.kind=="KcmRasenganMove" then local e=active[m.id];if e then e.position=m.position;e.direction=m.direction end;return end
 if m.kind~="KcmRasenganStart" then return end
 local group=Instance.new("Model");group.Name=m.ability.."Effect";group.Parent=parent
 local e:Effect={group=group,source=m.source,kind=m.ability,at=m.at,position=m.position,direction=m.direction,clone=nil,orb=nil,parts={}}
 if e.kind=="RasenRangan" then
  local old=e.source.Archivable;e.source.Archivable=true;local copy=e.source:Clone();e.source.Archivable=old
  for _,item in copy:GetDescendants() do
   if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("ForceField") then item:Destroy()
   elseif item:IsA("BasePart") then item.CanCollide=false;item.CanTouch=false;item.CanQuery=false;item.Massless=true end
  end
  copy.Name="KcmRasenganClone";copy:SetAttribute("EntityKind","Cosmetic");copy:SetAttribute("RasenganHeld",false);copy:SetAttribute("RasenganVisible",false)
  copy:SetAttribute("RasenganVariant","Odama");copy:SetAttribute("RasenganPhase","Holding");copy:SetAttribute("RasenganStartedAt",m.at)
  local h=copy:FindFirstChildOfClass("Humanoid");if h then h.EvaluateStateMachine=false;h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None end
  local root=copy:FindFirstChild("HumanoidRootPart");if root and root:IsA("BasePart") then root.Anchored=true end
  copy.Parent=group;e.clone=copy;e.orb=Art.Create(group,copy,true)
 else
  for i=1,36 do
   local p=Instance.new("Part");p.Name="ChakraArm"..i;p.Material=Enum.Material.Neon;p.Color=Color3.fromRGB(255,173,30);p.Transparency=.28
   p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false;p.Parent=group;table.insert(e.parts,p)
  end
 end
 active[m.id]=e
end
function V.Update(now:number,dt:number)
 for id,e in active do
  local t=math.max(0,now-e.at)
  if not e.source.Parent or t>15 then remove(id);continue end
  local copy=e.clone
  if copy then
   copy:PivotTo(CFrame.lookAt(e.position,e.position+e.direction))
   local pose=Poses.sample(if t<1 then "OdamaPrepare" else "RasenganStrike",t,if t<1 then t else 1)
   for _,motor in copy:GetDescendants() do if motor:IsA("Motor6D") then local a=pose[motor.Name];if a then motor.Transform=CFrame.Angles(a[1],a[2],a[3]) end end end
   local hand=copy:FindFirstChild("RightHand");if e.orb and hand and hand:IsA("BasePart") then Art.Update(e.orb,copy,hand,now,dt) end
  else
   local root=e.source:FindFirstChild("HumanoidRootPart");if not root or not root:IsA("BasePart") then remove(id);continue end
   local pulling=e.kind=="RasenKyugan"
   local length=if pulling then (if t<1 then 31.25*(1-.82*t) else 5.6+(t-1)*25) else (12.5+t*20.8)
   for arm=1,6 do
    local angle=arm*math.pi/3+t*.22;local direction=Vector3.new(math.cos(angle),0,math.sin(angle))
    local start=root.Position+Vector3.new(0,.8,0)+direction*.7
    local elbow=start+direction*length*.5+Vector3.new(0,2*math.sin(math.min(t,1)*math.pi),0)
    local tip=start+direction*length
    for j=1,2 do
     local a=if j==1 then start else elbow;local b=if j==1 then elbow else tip;local p=e.parts[(arm-1)*6+j]
     p.Size=Vector3.new(.38,.45,(b-a).Magnitude);p.CFrame=CFrame.lookAt((a+b)/2,b)
    end
    local hand=CFrame.lookAt(tip,tip+direction)
    for j=3,6 do local p=e.parts[(arm-1)*6+j];p.Size=if j==3 then Vector3.new(1,.45,1) else Vector3.new(.22,.3,if pulling then .65 else 1.05)
     p.CFrame=hand*CFrame.new(if j==3 then 0 else (j-5)*.31,0,if j==3 then 0 else -.7)*CFrame.Angles(if pulling then -.7 else 0,0,0)
    end
   end
  end
 end
end
function V.Clear() for id in active do remove(id) end end
return V
