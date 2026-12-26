--!strict
local Views=require(script.Parent.NpcViews)
local Art=require(script.Parent.RasenganVisual)
local CastMotion=require(script.Parent.CastMotion)
local Wind=require(script.Parent.Fx.Wind)
type Effect={group:Model,source:Model,kind:string,at:number,position:Vector3,direction:Vector3,clone:Model?,orb:Art.Orb?,parts:{Part}}
local active:{[number]:Effect}={}
local V={}
local function remove(id:number)
 local e=active[id];if not e then return end
 if e.orb then Art.Destroy(e.orb) end
 if e.clone then Views.giveBack(e.clone) end
 e.group:Destroy();active[id]=nil
end
function V.Event(m:any,parent:Folder)
 if m.kind=="KcmRasenganEnd" or m.kind=="KcmRasenganHit" and m.ability=="RasenRangan" then remove(m.id);return end
 if m.kind=="KcmRasenganMove" then local e=active[m.id];if e then e.position=m.position;e.direction=m.direction end;return end
 if m.kind~="KcmRasenganStart" then return end
 remove(m.id)
 local group=Instance.new("Model");group.Name=m.ability.."Effect";group.Parent=parent
 local e:Effect={group=group,source=m.source,kind=m.ability,at=m.at,position=m.position,direction=m.direction,clone=nil,orb=nil,parts={}}
 if e.kind~="RasenRangan" then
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
  if e.kind=="RasenRangan" and not copy then
   copy=Views.helper(e.source,"KcmRasenganClone",e.group)
   if not copy then continue end
   copy:SetAttribute("RasenganVariant","Odama")
   copy:SetAttribute("RasenganPhase","Holding")
   copy:SetAttribute("RasenganStartedAt",e.at)
   e.clone=copy;e.orb=Art.Create(e.group,copy,true)
  end
  if copy then
   copy:PivotTo(CFrame.lookAt(e.position,e.position+e.direction))
   -- The clone stays in the extended strike until the technique ends.
   local pose=CastMotion.sample("OrangeNinja",if t<1 then "OdamaPrepare" else "RasenganStrike",if t<1 then t else math.min(.6,(t-1)*2))
   if pose then for _,entry in Views.joints(copy) do
    local a=pose[entry.key]
    if a then entry.joint.Transform=a end
   end end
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
     Wind.rod(p,a,b,if j==1 then .62 else .46)
    end
    local hand=CFrame.lookAt(tip,tip+direction)
    -- Round palm and three tapered fingers that curl when the arms pull back.
    for j=3,6 do
     local p=e.parts[(arm-1)*6+j]
     if j==3 then
      p.Shape=Enum.PartType.Ball;p.Size=Vector3.one*1.15;p.CFrame=hand
     else
      local from=hand:PointToWorldSpace(Vector3.new((j-5)*.34,0,-.3))
      local to=hand:PointToWorldSpace(Vector3.new((j-5)*.42,if pulling then -.5 else 0,if pulling then -.8 else -1.25))
      Wind.rod(p,from,to,.3)
     end
    end
   end
  end
 end
end
function V.Clear() for id in active do remove(id) end end
return V
