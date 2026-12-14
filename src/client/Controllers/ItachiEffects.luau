--!nonstrict
-- Only temporal markers cross the network. The observer draws the whole flock.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local E={}
local red=Color3.fromHex("F43231")
local gold=Color3.fromHex("FFAC52")
local ink=Color3.fromHex("191529")
local cf,v,rot=CFrame.new,Vector3.new,CFrame.Angles
local function part(parent,name,size,tint,alpha,shape)
 local p=Instance.new("Part")
 p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Name=name;p.Size=size;p.Color=tint;p.Transparency=alpha
 p.Material=if tint==ink then Enum.Material.SmoothPlastic else Enum.Material.Neon
 p.Shape=shape or Enum.PartType.Block;p.Parent=parent
 return p
end
function E.avatar(m,form)
 local old=m:FindFirstChild("ItachiAvatar")
 if old and old:GetAttribute("Stage")==form then return end
 if old then old:Destroy() end
 local root=m:FindFirstChild("HumanoidRootPart")
 if not root or form==0 then return end
 local folder=Instance.new("Folder");folder.Name="ItachiAvatar";folder:SetAttribute("Stage",form)
 local function attach(p,joint,offset)
  p:SetAttribute("SusanooVisualForm",2);p:SetAttribute("SusanooJoint",joint);p:SetAttribute("CosmeticOffset",offset)
  p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
  p.CFrame=root.CFrame*offset;p.Parent=folder
 end
 if form==1 then
  for j=0,3 do
   for _,side in {-1,1} do
    local rib=part(folder,"Rib",v(.32,.35,3.8),red,.36)
    attach(rib,"Waist",cf(side*(1.52+j*.13),j*.78-.9,.22)*rot(.08,side*.18,side*.1))
    local arc=part(folder,"Arch",v(1.6,.32,.34),gold,.55)
    attach(arc,"Waist",cf(side*(.95+j*.12),j*.78-.9,-1.7)*rot(0,-side*.22,side*.13))
   end
   attach(part(folder,"Spine",v(3.5,.38,.34),red,.48),"Waist",cf(0,j*.78-.78,1.97))
  end
 else
  require(Shared.Combat.SusanooParts).Build(2,root,function(p,_,offset)
   local mesh=p:FindFirstChildOfClass("SpecialMesh")
   if mesh then mesh.TextureId="";mesh.VertexColor=v(1,.44,.24) end
   p.Color=if p.Name:find("Eye") then gold else Color3.fromHex("FD5726")
   p.Transparency=math.max(.42,p.Transparency)
   attach(p,p:GetAttribute("SusanooJoint"),offset)
  end)
  local rig=require(Shared.Combat.SusanooRig)
  local hand=rig.point(rig.Joints.LeftWrist.at,2)
  local blade=rig.point(rig.Joints.RightWrist.at,2)
  for i=1,3 do
   local d=6.5-i*1.28
   attach(part(folder,"Yata",v(d,d,.53),if i==2 then red else gold,.46,Enum.PartType.Ball),"LeftWrist",cf(hand+v(0,0,-.23*i)))
  end
  attach(part(folder,"Totsuka",v(.58,7,.4),gold,.28),"RightWrist",cf(blade)*rot(-.58,0,-.12)*cf(0,2.7,0))
  attach(part(folder,"Guard",v(2,.25,.6),red,.27),"RightWrist",cf(blade))
 end
 folder.Parent=m
end
local function animate(duration,callback)
 local begin=os.clock()
 local c
 c=Run.RenderStepped:Connect(function()
  local t=math.clamp((os.clock()-begin)/duration,0,1)
  if t>=1 then c:Disconnect() end
  callback(t)
 end)
end
local function flock(parent,center,target,duration)
 local birds={}
 for i=1,7 do
  birds[i]={part(parent,"Crow",v(.32,.34,.94),ink,0,Enum.PartType.Ball),part(parent,"Wing",v(.94,.1,.49),ink,0),part(parent,"Wing",v(.94,.1,.49),ink,0)}
 end
 animate(duration,function(t)
  if t==1 then parent:Destroy();return end
  local point=if target and target.Parent then target:GetPivot().Position else center
  for i,b in birds do
   local angle=i*2.4+t*duration*(3+i*.12)
   local radius=(2.1+i*.26)*math.clamp((1-t)*7,0,1)
   local body=cf(point)*rot(0,angle,0)*cf(radius,.4+math.sin(angle*1.4+i)*1.7,0)*rot(0,0,-.3)
   b[1].CFrame=body
   local wing=.83*math.sin(t*duration*23+i)
   for j=2,3 do local sign=if j==2 then -1 else 1
    b[j].CFrame=body*rot(0,0,sign*wing)*cf(.52*sign,0,0)
   end
  end
 end)
end
function E.play(msg)
 local camera=workspace.CurrentCamera
 local center=msg.point
 if not camera or not center or (camera.CFrame.Position-center).Magnitude>200 then return end
 local id=msg.id
 local target=msg.target
 local folder=Instance.new("Folder");folder.Name="ItachiFX";folder.Parent=workspace
 local duration=msg.duration or .5
 if id=="ItachiTsuki" and target and Players.LocalPlayer.Character==target then
  local tint=Instance.new("ColorCorrectionEffect")
  tint.Name="Tsukuyomi";tint.TintColor=Color3.fromRGB(255,110,108);tint.Parent=camera
  animate(duration,function(t)
   if t==1 or not target.Parent or not target:GetAttribute("SoulHeld") then tint:Destroy();return end
   tint.Contrast=.35*math.sin(t*math.pi);tint.Saturation=-.65*math.sin(t*math.pi)
  end)
 end
 if id=="Feathers" or id=="ItachiUtakata" or id=="ItachiWater" or id=="ItachiCrow" then flock(folder,center,target,duration);return end
 local water=id=="WaterBurst"
 local projectile=id=="ItachiYasaka" and msg.character
 local radius=if water then 18.75 elseif id=="YasakaHit" then 25 elseif id=="CrowHit" then 8.75 else 3.4
 local tint=if water then Color3.fromHex("65CAFA") elseif projectile or id=="ItachiYata" then gold else red
 local ring=part(folder,"Pulse",v(1,1,1),tint,.56,Enum.PartType.Ball)
 local sparks={}
 for i=1,6 do sparks[i]=part(folder,"Mark",v(.16,1,.16),if i%2==0 then ink else tint,.08) end
 local origin=if projectile then projectile:GetPivot().Position+v(0,4,0) else center
 animate(if projectile then .6 else math.min(5,duration),function(t)
  if t==1 then folder:Destroy();return end
  local pos=if projectile then origin:Lerp(center,t)+v(0,6*math.sin(t*math.pi),0) elseif target and target.Parent then target:GetPivot().Position else center
  local r=if projectile then 1.3 elseif radius>4 then radius*(1-(1-t)^3) else radius*(.75+.14*math.sin(t*12))
  ring.CFrame=cf(pos);ring.Size=v(r*2,if projectile then 1 else r*.45,r*2);ring.Transparency=.65+.35*t
  for i,p in sparks do
   p.CFrame=cf(pos)*rot(0,i*math.pi/3+t*6,0)*cf(r,.8,0)*rot(0,0,t*.5)
   p.Size=v(.19,if projectile then .6 else 2.8*(1-t)+.3,.19)
   p.Transparency=t
  end
 end)
end
return E
