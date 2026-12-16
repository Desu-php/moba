--!nonstrict
-- One local rig per cast. No replicated particles or per-frame part allocation.
local Run=game:GetService("RunService")
local V,CF,rot=Vector3.new,CFrame.new,CFrame.Angles
local white,ice,blue,sea=Color3.fromHex("EAFFFF"),Color3.fromHex("86E5FA"),Color3.fromHex("208EC7"),Color3.fromHex("0B597D")
local function play(msg)
 local m,id,point=msg.character,msg.id,msg.point
 if not m or not m.Parent or not point or not workspace.CurrentCamera then return end
 local dist=(workspace.CurrentCamera.CFrame.Position-msg.origin).Magnitude
 if dist>260 then return end
 local folder=Instance.new("Folder")
 folder.Name="Mist_"..id;folder.Parent=workspace.CurrentCamera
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
   folder.Parent=if m:GetAttribute("KakashiConcealed") then nil else workspace.CurrentCamera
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
   local pos=victim:GetPivot().Position
   local r=3.65*math.min(1,.15+t*4)+.08*math.sin(t*6)
   bubble.Position=pos;bubble.Size=Vector3.one*r*2
   local hand=m:FindFirstChild("LeftHand")
   local a=if hand then hand.Position else msg.origin
   stream.CFrame=CFrame.lookAt((pos+a)/2,pos);stream.Size=V(.7,.82,(pos-a).Magnitude)
   for i,p in beads do
    p.CFrame=CF(pos)*rot(0,0,i%3-1)*rot(0,i*2.4+t*3,0)*CF(r,0,0)
   end
  end
 elseif id=="ZabuzaDragon" then
  duration+=.79
  local body={}
  for i=1,18 do
   local d=5.5-.215*i
   body[i]=part(V(d,d,d*1.33),if i%3==1 then blue else ice,.32)
  end
  local head={}
  local function attach(off,size,color,alpha)
   local p=part(size,color,alpha)
   table.insert(head,{p,off})
   return p
  end
  local snout=attach(CF(0,.4,-2),V(4.7,2.3,6.2),blue,.14)
  attach(CF(0,-1.45,-1.77)*rot(-.28,0,0),V(4.1,1,5.3),ice,.18)
  attach(CF(0,-.64,-1.9),V(3.75,1.23,4.7),sea,.15)
  for _,s in {-1,1} do
   attach(CF(s*1.83,1.02,-2.2)*rot(0,0,s*.35),V(.86,.62,1.74),white,0).Material=Enum.Material.Neon
   attach(CF(s*1.41,2.17,1.5)*rot(-.52,s*.31,0),V(.7,.85,5.85),ice,.16)
   for i=1,3 do attach(CF(s*1.32,-.52,-2.1-i*.63),V(.34,1,.35),white,.14) end
  end
  spray(snout,false)
  local function path(t)
   local u=math.clamp(t/2,0,1)
   local a=math.min(t,2)*4.25
   local start=facing:PointToWorldSpace(V(math.cos(a)*6,13*u-2,math.sin(a)*6))
   local k=math.clamp((t-2)/.71,0,1)
   return start:Lerp(point,k)+V(0,math.sin(k*math.pi)*5,0)
  end
  update=function(t)
   if t>.24 and t<1.88 and m:GetAttribute("ZabuzaCast")~=id then return false end
   local frame=CFrame.lookAt(path(t),path(t+.02)+dir*.05)
   for _,item in head do item[1].CFrame=frame*item[2] end
   for i,p in body do
    local u=t-i*(.105-.066*math.clamp((t-1.93)*4,0,1))
    p.CFrame=CFrame.lookAt(path(u),path(u+.03)+dir*.03)
    p.Transparency=if u<0 then 1 else .28+i*.017
   end
  end
 elseif id=="ZabuzaWave" then
  duration+=1.5
  local jets={}
  for i=1,30 do
   jets[i]=part(Vector3.one,if i%4==0 then white elseif i%2==0 then ice else blue,.42)
   if i%10==0 then spray(jets[i],false) end
  end
  update=function(t)
   if t>.2 and t<.8 and m:GetAttribute("ZabuzaCast")~=id then return false end
   local scale=math.min(1,t/.9)
   local base=facing*CF(0,-2,-6.25-math.max(0,t-.9)*625/16)
   for i,p in jets do
    local a=i*math.pi/5+t*6
    local layer=math.floor((i-1)/10)
    local r=(5+layer*6.5)*scale
    p.CFrame=base*rot(0,a,0)*CF(r,layer*3*scale,0)*rot(.34,0,-.4)
    p.Size=V(9,6,13)*math.max(.05,scale)
   end
  end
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
