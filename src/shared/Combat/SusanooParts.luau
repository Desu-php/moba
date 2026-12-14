--!strict
local Shared=game.ReplicatedStorage:WaitForChild("Shared")
local Data=require(Shared.Config.SasukeVisualData)
local Factory=require(Shared.CreatorVisualFactory)
local Rig=require(Shared.Combat.SusanooRig)
local Visual=require(Shared.Config.SusanooVisualConfig)
local A={}
function A.Build(form:number,root:BasePart,attach:(Part,BasePart,CFrame)->())
 local scale=if form==2 then Visual.OrdinaryScale else Visual.CompleteScale
 local function add(p:Part,joint:string,cf:CFrame)
  p:SetAttribute("SusanooChakra",true);p:SetAttribute("SusanooJoint",joint)
  p:SetAttribute("SusanooVisualForm",form);attach(p,root,cf)
 end
 for _,spec in Data.susanoo do
  local name=string.lower(spec.name);local wing=string.find(name,"wing")~=nil
  if (form==2 and (wing or string.find(name,"leg"))) then continue end
  -- Retain the textured carved armour and a subtle outer chakra shell.
  local shell=string.find(name,"meshes/")~=nil or string.find(name,"outline")~=nil
  local joint="Waist"
  if wing then joint=if string.find(name,"right") then "RightWing" else "LeftWing"
  elseif string.find(name,"head") or string.find(name,"hair") or name=="eye" then joint="Neck"
  elseif string.find(name,"rarm") then joint=if string.find(name,"2") then "RightElbow" else "RightShoulder"
  elseif string.find(name,"larm") then joint=if string.find(name,"2") then "LeftElbow" else "LeftShoulder"
  elseif string.find(name,"rleg") or string.find(name,"r leg") then joint=if string.find(name,"2") then "RightKnee" else "RightHip"
  elseif string.find(name,"lleg") or string.find(name,"l leg") then joint=if string.find(name,"2") then "LeftKnee" else "LeftHip" end
  local p,m=Factory.Part(spec :: any);p.Size*=scale;m.Scale*=scale;m.Offset*=scale
  p.Color=if shell then Color3.fromRGB(177,99,255) else Color3.fromRGB(166,141,206)
  p.Material=if shell or name=="eye" then Enum.Material.Neon else Enum.Material.SmoothPlastic
  p.Transparency=if name=="eye" then .05 elseif shell then .78 else .18
  if name=="eye" then p.Color=Color3.fromRGB(255,224,125) end
  local cf=Factory.Frame(spec.cf)
  local offset=CFrame.new(0,if form==2 then Visual.OrdinaryHeight else Visual.CompleteHeight,0)*CFrame.Angles(0,math.pi/2,0)*(CFrame.new(cf.Position*scale)*cf.Rotation)
  if wing then
   local pivot=Rig.Joints[joint].at
   offset=CFrame.new(pivot+(offset.Position-pivot)*.52)*offset.Rotation
   p.Size*=.52;m.Scale*=.52;m.Offset*=.52
  end
  add(p,joint,offset)
 end
 local factor=if form==2 then Visual.OrdinaryScale/Visual.CompleteScale else 1
 local function detail(name:string,size:Vector3,color:Color3,alpha:number,joint:string,cf:CFrame,kind:Enum.MeshType?)
  local p=Instance.new("Part");p.Name=name;p.Size=size*factor;p.Color=color;p.Transparency=alpha;p.Material=Enum.Material.Neon
  if kind then local m=Instance.new("SpecialMesh");m.MeshType=kind;m.Parent=p end
  add(p,joint,CFrame.new(Rig.point(cf.Position,form))*cf.Rotation);return p
 end
 for _,side in {"Right","Left"} do
  local grip=Rig.Joints[side.."Wrist"].at
  detail("Susanoo"..side.."Grip",Vector3.one*.12,Color3.new(1,1,1),1,side.."Elbow",CFrame.new(grip),nil)
 end
 -- Tengu brow, hooked mask and swept horns keep the face readable through chakra.
 for sign=-1,1,2 do
  detail("SusanooEyeGlow",Vector3.new(.55,.12,.12),Color3.fromRGB(255,233,151),.04,"Neck",CFrame.new(sign*.53,14.05,-.53)*CFrame.Angles(0,0,sign*.18),nil)
  local brow=detail("SusanooMaskBrow",Vector3.new(.86,.2,.25),Color3.fromRGB(83,41,128),.1,"Neck",CFrame.new(sign*.55,14.26,-.47)*CFrame.Angles(0,0,sign*.2),Enum.MeshType.Wedge)
  brow.Material=Enum.Material.SmoothPlastic
  local horn=detail("SusanooCrownHorn",Vector3.new(.46,1.6,.65),Color3.fromRGB(133,74,196),.15,"Neck",CFrame.new(sign*.87,15.38,.25)*CFrame.Angles(-.15,0,-sign*.28),Enum.MeshType.Wedge)
  horn.Material=Enum.Material.SmoothPlastic
 end
 local mask=detail("SusanooTenguMask",Vector3.new(.52,.65,1.25),Color3.fromRGB(113,63,175),.1,"Neck",CFrame.new(0,13.66,-.75)*CFrame.Angles(0,math.pi,0),Enum.MeshType.Wedge)
 mask.Material=Enum.Material.SmoothPlastic
 if form>=3 then
  local grip=Rig.Joints.RightWrist.at
  detail("SusanooSword",Vector3.new(1.1,9,.3),Color3.fromRGB(153,88,224),.3,"RightWrist",CFrame.new(grip+Vector3.new(0,-5.2,0)),Enum.MeshType.Wedge)
  detail("SusanooSwordCore",Vector3.new(.1,8.4,.12),Color3.fromRGB(210,167,255),.32,"RightWrist",CFrame.new(grip+Vector3.new(0,-4.9,-.05)),nil)
  detail("SusanooSwordGuard",Vector3.new(1.6,.25,.55),Color3.fromRGB(110,53,174),.12,"RightWrist",CFrame.new(grip+Vector3.new(0,-.65,0)),nil)
 end
end
return A
