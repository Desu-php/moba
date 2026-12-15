--!nonstrict
-- Only temporal markers cross the network. The observer draws the whole flock.
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local E={}
local Content=game:GetService("ContentProvider")
local Visibility=require(Shared.Combat.EnemyVisibility)
local viewer=game:GetService("Players").LocalPlayer
local function unseen(m)
 return m and m.Parent and viewer and m:GetAttribute("TeamId")~=viewer:GetAttribute("TeamId") and Visibility.hidden(viewer.Character,m)
end
local function smooth(t)
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
local red=Color3.fromHex("F43231")
local gold=Color3.fromHex("FFAC52")
local ink=Color3.fromHex("191529")
local cf,v,rot=CFrame.new,Vector3.new,CFrame.Angles
local function part(parent,name,size,tint,alpha,shape)
 local p=Instance.new("Part")
 p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Name=name;p.Size=size;p.Color=tint;p.Transparency=alpha
 p.Material=if tint==ink then Enum.Material.SmoothPlastic else Enum.Material.Neon
 p.Shape=shape or Enum.PartType.Block
 if shape==Enum.PartType.Ball then p.Shape=Enum.PartType.Block;Instance.new("SpecialMesh",p).MeshType=Enum.MeshType.Sphere end
 p.Parent=parent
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
  local core={}
  require(Shared.Combat.SusanooParts).Build(2,root,function(p,_,offset)
   local mesh=p:FindFirstChildOfClass("SpecialMesh")
   if mesh then
    mesh.TextureId="";mesh.VertexColor=v(1,.44,.24)
    if p.Name=="Head" or p.Name=="Torso" or p.Name=="Rarm1" or p.Name=="Larm1" then
     table.insert(core,mesh.MeshId)
    end
   end
   p.Color=if p.Name:lower():find("eye") then gold else Color3.fromHex("FD5726")
   p.Transparency=math.max(.42,p.Transparency)
   attach(p,p:GetAttribute("SusanooJoint"),offset)
  end)
  local rig=require(Shared.Combat.SusanooRig)
  -- Mesh downloads can take seconds on a cold client. Keep an articulated
  -- silhouette until the main pieces are available, including on fetch failure.
  local function ready()
   for _,asset in core do
    if Content:GetAssetFetchStatus(asset)~=Enum.AssetFetchStatus.Success then return false end
   end
   return #core>0
  end
  if not ready() then
   local shell={}
   local function armor(joint,offset,size)
    local p=part(folder,"Spirit",size,red,.6,Enum.PartType.Ball)
    attach(p,joint,cf(rig.point(rig.Joints[joint].at,2)+offset))
    table.insert(shell,p)
   end
   armor("Neck",v(0,.8,0),v(2.7,3,2.6))
   armor("Waist",v(0,2,0),v(5.4,6,3.3))
   for _,side in {"Left","Right"} do
    local sign=if side=="Left" then -1 else 1
    armor(side.."Shoulder",v(sign*.43,-1,0),v(2.5,4,2.2))
    armor(side.."Elbow",v(sign*1.1,-.9,0),v(2.7,2.8,2))
   end
   task.defer(function()
    if not folder.Parent then return end
    pcall(function() Content:PreloadAsync(core) end)
    if folder.Parent and ready() then
     for _,p in shell do p:Destroy() end
    end
   end)
  end
  local hand=rig.point(rig.Joints.LeftWrist.at,2)
  local blade=rig.point(rig.Joints.RightWrist.at,2)
  for i=1,3 do
   local d=6.5-i*1.28
   attach(part(folder,"Yata",v(d,d,.53),if i==2 then red else gold,.67,Enum.PartType.Ball),"LeftWrist",cf(hand+v(0,0,-.23*i)))
  end
  local edge=part(folder,"Totsuka",v(.82,7.2,.43),gold,.22)
  Instance.new("SpecialMesh",edge).MeshType=Enum.MeshType.Wedge
  attach(edge,"RightWrist",cf(blade)*rot(-.58,0,-.12)*cf(0,2.7,0))
  attach(part(folder,"BladeAura",v(1.06,7.4,.53),red,.67,Enum.PartType.Ball),"RightWrist",cf(blade)*rot(-.58,0,-.12)*cf(0,2.7,0))
  attach(part(folder,"Guard",v(2,.25,.6),red,.27),"RightWrist",cf(blade))
 end
 folder.Parent=m
end
local function flock(parent,center,target,duration,id)
 local birds={}
 for i=1,7 do
  birds[i]={part(parent,"Crow",v(.46,.46,1.12),ink,0,Enum.PartType.Ball),part(parent,"Wing",v(1.14,.11,.61),ink,0),part(parent,"Wing",v(1.14,.11,.61),ink,0)}
  birds[i][4]=part(parent,"Head",v(.395,.395,.42),ink,0,Enum.PartType.Ball)
  birds[i][5]=part(parent,"Tail",v(.43,.1,.53),ink,0)
  birds[i][6]=part(parent,"Beak",v(.14,.14,.34),ink,0)
  Instance.new("SpecialMesh",birds[i][6]).MeshType=Enum.MeshType.Wedge
  for j=7,8 do
   birds[i][j]=part(parent,"FlightFeathers",v(.78,.075,.48),ink,0)
   Instance.new("SpecialMesh",birds[i][j]).MeshType=Enum.MeshType.Wedge
  end
  for j=2,3 do Instance.new("SpecialMesh",birds[i][j]).MeshType=Enum.MeshType.Wedge end
 end
 return function(t,fade)
  local point=if target and target.Parent then target:GetPivot().Position else center
  for i,b in birds do
   local age=t*duration
   local release=smooth((age-i*.018)/.31)
   local dive=smooth((t-.76)/.24)
   local scatter=id=="CrowHit" or id=="ItachiCrow"
   local angle=i*2.4+age*(3+i*.12)+.32*math.sin(age*2+i)
   local radius=(2.1+i*.26)*(.15+.85*release)*(if scatter then 1+1.25*t else 1-.91*dive)
   local height=.4+math.sin(angle*1.4+i)*1.7+2.4*(if scatter then t else 1-release)
   local body=cf(point)*rot(0,angle,0)*cf(radius,height,0)*rot(.26*math.cos(angle*1.4+i),if scatter then -.42 else .56*dive,-.31+.1*math.sin(angle))
   b[1].CFrame=body
   b[4].CFrame=body*cf(0,.16,-.48)
   b[5].CFrame=body*cf(0,0,.62)*rot(.18,0,0)
   b[6].CFrame=body*cf(0,.125,-.73)*rot(math.pi,0,0)
   for _,p in b do p.Transparency=fade end
   local wing=.83*math.sin(age*(19+i*.74)+i)*(1-.58*dive)
   for j=2,3 do local sign=if j==2 then -1 else 1
    local joint=body*rot(0,0,sign*wing)*rot(0,.17*sign,0)
    b[j].CFrame=joint*cf(.62*sign,0,0)
    local tip=.4*math.sin(age*(19+i*.74)+i-.85)-.27
    b[j+5].CFrame=joint*cf(1.11*sign,0,0)*rot(0,-.66*sign,sign*tip)*cf(.33*sign,0,0)
   end
  end
 end
end
local sigil=require(script.Parent.ItachiSigils)
local function yasaka(f,msg)
 local avatar=msg.character:FindFirstChild("ItachiAvatar")
 local palm=avatar and avatar:FindFirstChild("Guard")
 local origin=if palm then palm.Position else msg.character:GetPivot().Position+v(0,4,0)
 local beads={}
 for i=1,3 do
  local p=part(f,"Magatama",v(1.32,1.32,.51),gold,.05,Enum.PartType.Ball)
  local hollow=part(f,"Inset",v(.59,.59,.55),ink,0,Enum.PartType.Ball)
  local tail=part(f,"Tail",v(1.46,.51,.41),red,0,Enum.PartType.Ball)
  local a,b=Instance.new("Attachment"),Instance.new("Attachment")
  a.Position=v(0,.44,0);b.Position=v(0,-.44,0);a.Parent=p;b.Parent=p
  local trail=Instance.new("Trail");trail.Attachment0=a;trail.Attachment1=b
  trail.Color=ColorSequence.new(gold,red);trail.Lifetime=.12
  trail.Transparency=NumberSequence.new(.25,1);trail.FaceCamera=true;trail.Parent=p
  beads[i]={p,hollow,tail}
 end
 return function(t,fade)
  if t<.32 and palm and palm.Parent then origin=palm.Position end
  local flight=math.clamp((t-.32)/.68,0,1)
  local pos=origin:Lerp(msg.point,flight)+v(0,4*math.sin(flight*math.pi),0)
  local base=cf(pos)*workspace.CurrentCamera.CFrame.Rotation*rot(0,0,t*9)
  for i,b in beads do
   local frame=base*rot(0,0,i*math.pi*2/3)*cf(0,1.22,0)
   b[1].CFrame=frame;b[2].CFrame=frame;b[3].CFrame=frame*cf(.7,.23,0)*rot(0,0,-.36)
   for _,p in b do p.Transparency=fade end
  end
 end
end
local function burst(f,msg)
 local water=msg.id~="YasakaHit"
 local size=if msg.id=="WaterBurst" then 18.75 elseif msg.id=="YasakaHit" then 25 else 3
 local tint=if water then Color3.fromHex("51CBFF") else gold
 local shine=if water then Color3.fromHex("CEF8FF") else red
 local splash={}
 for i=1,18 do
  splash[i]=part(f,if water then "Spray" else "Flare",v(.32,1.4,.32),if i%3==0 then shine else tint,.16,Enum.PartType.Ball)
 end
 local disc=part(f,"Ripple",v(.08,1,1),tint,.56,Enum.PartType.Cylinder)
 local pos=msg.point
 local ray=RaycastParams.new();ray.RespectCanCollide=true;ray.FilterDescendantsInstances={msg.character}
 local ground=workspace:Raycast(pos+v(0,1,0),v(0,-9,0),ray)
 if ground then pos=ground.Position+v(0,.1,0) end
 disc.CFrame=cf(pos)*rot(0,0,math.pi/2)
 return function(t,fade)
  local r=size*(1-(1-t)^3)
  disc.Size=v(.08,.02+r*2,.02+r*2);disc.Transparency=.62+.38*t
  for i,p in splash do
   local fraction=.55+.4*math.sin(i*3.8)^2
   local h=(2+i%5)*4*t*(1-t)
   p.Size=v(.21+.35*(1-t),.4+math.min(6,size*.3)*(1-t),.26)
   p.CFrame=cf(pos)*rot(0,i*2.4,0)*cf(0,h,r*fraction)*rot(.35+t*1.5,0,0)
   p.Transparency=.14+.86*t
  end
 end
end
local live=0
function E.play(msg)
 local camera=workspace.CurrentCamera
 if not camera or not msg.point or live>=32 or (camera.CFrame.Position-msg.point).Magnitude>200 then return end
 local id=msg.id
 local duration=math.max(.1,msg.duration or .5)
 if id=="ItachiYasaka" then duration=.6 end
 if id=="ItachiJump" then return end -- Fourteen fire trails already mark the fan.
 local start=msg.at or workspace:GetServerTimeNow()
 if workspace:GetServerTimeNow()-start>=duration then return end
 local f=Instance.new("Folder");f.Name="ItachiFX_"..id
 local step
 if id=="Feathers" or id=="ItachiUtakata" or id=="ItachiCrow" or id=="CrowHit" then step=flock(f,msg.point,if id=="ItachiUtakata" then nil else msg.target,duration,id)
 elseif id=="ItachiWater" or id=="WaterBurst" or id=="YasakaHit" then step=burst(f,msg)
 elseif id=="ItachiYasaka" and msg.character then step=yasaka(f,msg)
 else step=sigil(msg,f,part) end
 if not step then f:Destroy();return end
 live+=1
 f.Parent=workspace
 local connection
 local function tickFX()
  local t=math.clamp((workspace:GetServerTimeNow()-start)/duration,0,1)
  local fade=1-smooth(math.min(t*duration/.11,(1-t)*duration/.19))
  -- Never attach an observer effect to a concealed unit. Substitution and
  -- delayed area impacts use their immutable cast points.
  local hide=(id~="ItachiSeal" and id~="ItachiUtakata" and unseen(msg.target))
    or ((id=="ItachiMirror" or id=="ItachiYata" or id=="ItachiEye" or id=="ItachiRibs" or id=="ItachiSusanoo" or id=="Windup" or id=="MirrorReturn") and unseen(msg.character))
  if hide or t>=1 or not f.Parent or step(t,fade)==false then
   connection:Disconnect();live-=1;f:Destroy()
  end
 end
 connection=Run.RenderStepped:Connect(tickFX)
 tickFX()
end
return E
