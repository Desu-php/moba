--!nonstrict
-- One local rig per cast. No replicated particles or per-frame part allocation.
local Run=game:GetService("RunService")
local viewer=game:GetService("Players").LocalPlayer
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local function concealed(model)
 return Visibility.presentation(viewer.Character,viewer:GetAttribute("TeamId"),model)>0
end
local V,CF,rot=Vector3.new,CFrame.new,CFrame.Angles
local white,ice,blue=Color3.fromHex("EAFFFF"),Color3.fromHex("86E5FA"),Color3.fromHex("208EC7")
local function play(msg)
 local m,id,point=msg.character,msg.id,msg.point
 if not m or not m.Parent or not point or not workspace.CurrentCamera then return end
 local dist=(workspace.CurrentCamera.Focus.Position-msg.origin).Magnitude
 if dist>260 then return end
 local folder=Instance.new("Folder")
 folder.Name="Mist_"..id
 if id~="Demon" and id~="ZabuzaPrison" then folder.Parent=workspace.CurrentCamera end
 local function part(size,color,alpha,shape)
  local p=Instance.new("Part")
  p.Name="Water";p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false
  p.Shape=shape or Enum.PartType.Ball;p.Material=Enum.Material.SmoothPlastic
  p.Size=size;p.Color=color;p.Transparency=alpha;p.Position=point;p.Parent=folder
  return p
 end
 local function spray(p,fog)
  local e=Instance.new("ParticleEmitter")
  e.Texture=if fog then "rbxasset://textures/particles/smoke_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
  e.Size=NumberSequence.new(if fog then 24 else .65,if fog then 38 else .15)
  e.Lifetime=if fog then NumberRange.new(2,3) else NumberRange.new(.25,.52)
  e.Color=ColorSequence.new(white,ice)
  e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.25,if fog then .79 else .28),NumberSequenceKeypoint.new(1,1)})
  e.Rate=if fog then 4 else 32;e.Speed=if fog then NumberRange.new(1,3) else NumberRange.new(6,16)
  e.SpreadAngle=Vector2.new(75,75);e.Acceleration=if fog then Vector3.zero else V(0,-32,0)
  e.Rotation=NumberRange.new(0,360);e.RotSpeed=NumberRange.new(-35,35);e.Parent=p
 end
 local at=msg.at
 local duration=msg.duration
 local delta=(point-msg.origin)*V(1,0,1)
 local dir=if delta.Magnitude>.01 then delta.Unit else m:GetPivot().LookVector
 local facing=CFrame.lookAt(msg.origin,msg.origin+dir)
 local update
 if id=="Fog" then
  local fog={}
  for i=1,10 do
   fog[i]=part(Vector3.one,ice,1)
   spray(fog[i],true)
  end
  update=function(t)
   if t>.4 and not m:GetAttribute("ZabuzaMist") then return false end
   for i,p in fog do
    local a=i*2.4+t*.13
    local radius=math.min(1,t*1.6)*math.sqrt(i/10)*53
    p.Position=m:GetPivot().Position+V(math.sin(a)*radius,-2.2,math.cos(a)*radius)
   end
  end
 elseif id=="Demon" then
  local aura=part(V(4,6,3),Color3.fromHex("792453"),.72)
  local eyes={}
  for i=1,2 do
   local p=part(V(1.2,.26,.4),Color3.fromHex("FF544C"),.06)
   p.Material=Enum.Material.Neon;eyes[i]=p
  end
  local flames=Instance.new("ParticleEmitter")
  flames.Texture="rbxasset://textures/particles/smoke_main.dds"
  flames.Color=ColorSequence.new(Color3.fromHex("BD1750"),Color3.fromHex("291A36"))
  flames.Size=NumberSequence.new(3,1);flames.Rate=26;flames.Lifetime=NumberRange.new(.6,1)
  flames.Transparency=NumberSequence.new(.42,1);flames.Speed=NumberRange.new(2,6);flames.Parent=aura
  update=function(t)
   if t>.4 and not m:GetAttribute("ZabuzaDemon") then return false end
   local frame=m:GetPivot()*CF(0,2.1+.24*math.sin(t*4),1.8)
   aura.CFrame=frame
   for i,p in eyes do local s=i*2-3;p.CFrame=frame*CF(s*.86,1.28,-1.23)*rot(0,0,s*.31) end
   folder.Parent=if concealed(m) then nil else workspace.CurrentCamera
  end
 elseif id=="ZabuzaPrison" and msg.target then
  local victim=msg.target
  local bubble=part(Vector3.one,blue,.52)
  local beads={}
  for i=1,14 do beads[i]=part(V(.14,.16,.75),if i%2==0 then ice else white,.2) end
  local stream=part(Vector3.one,ice,.36)
  spray(bubble,false)
  update=function(t)
   if not victim.Parent or (t>.2 and m:GetAttribute("ZabuzaCast")~=id) then return false end
   folder.Parent=if concealed(victim) then nil else workspace.CurrentCamera
   if not folder.Parent then return end
   local pos=victim:GetPivot().Position
   local r=3.65*math.min(1,.15+t*4)+.08*math.sin(t*6)
   bubble.Position=pos;bubble.Size=Vector3.one*r*2
   local hand=m:FindFirstChild("LeftHand")
   stream.Transparency=if concealed(m) then 1 else .36
   local a=if hand then hand.Position else msg.origin
   stream.CFrame=CFrame.lookAt((pos+a)/2,pos);stream.Size=V(.7,.82,(pos-a).Magnitude)
   for i,p in beads do
    p.CFrame=CF(pos)*rot(0,0,i%3-1)*rot(0,i*2.4+t*3,0)*CF(r,0,0)
   end
  end
 elseif id=="ZabuzaDragon" or id=="ZabuzaWave" then
  local water=require(script.Parent.ZabuzaWater)
  local build=if id=="ZabuzaDragon" then water.dragon else water.vortex
  -- Ball parts force equal axes. Sphere meshes preserve the jaws, fins and droplets.
  local function fluid(size,color,alpha)
   local p=part(size,color,alpha,Enum.PartType.Block)
   if alpha<1 then
    local mesh=Instance.new("SpecialMesh")
    mesh.MeshType=Enum.MeshType.Sphere
    mesh.Parent=p
   end
   return p
  end
  update,duration=build(msg,facing,fluid)
  update(0)
 else
  local pos=if id=="Splash" or id=="Ambush" then point else msg.origin
  local pool=part(V(1,.22,1),blue,.36)
  local drops={}
  for i=1,12 do drops[i]=part(V(.27,.37,1.56),if i%2==1 then ice else white,.26) end
  spray(pool,false)
  update=function(t,u)
   local r=if id=="Splash" then 9 else 4
   pool.Position=pos-V(0,if id=="Splash" and (msg.origin-pos).Y>1.8 then -.12 else 2.5,0);pool.Size=V(1+2*r*u,.18,1+2*r*u);pool.Transparency=.35+.65*u
   for i,p in drops do
    p.CFrame=CF(pos)*rot(0,t*4+i*.524,0)*CF(r*u,math.sin(u*math.pi)*(2+i%3)-2,0)*rot(.8,0,0)
    p.Transparency=.15+.85*u
   end
  end
 end
 local connection
 connection=Run.RenderStepped:Connect(function()
  local t=math.max(0,workspace:GetServerTimeNow()-at)
  if not m.Parent or t>=duration or not workspace.CurrentCamera or update(t,t/duration)==false then
   connection:Disconnect();folder:Destroy()
  end
 end)
end
return {play=play}
