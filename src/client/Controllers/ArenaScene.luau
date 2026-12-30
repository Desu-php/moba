--!strict
-- Render the Blender kit locally, only the floor, walls and cover replicate.
local Shared=game.ReplicatedStorage.Shared
local A=require(Shared.Game.ArenaRules)
local origin=require(Shared.Config.MapConfig).Origin+Vector3.yAxis
local Scene={}
local colors={"ff6842","75e9f4","88ef88","ffda56","c897ff","ff79bd"}
local function part(parent:Instance,name:string,size:Vector3,cf:CFrame,color:string,shape:string):Part
 local p=Instance.new("Part")
 p.Name=name
 p.Anchored=true
 p.CanCollide=false
 p.CanQuery=false
 p.CanTouch=false
 p.CastShadow=false
 p.Material=Enum.Material.SmoothPlastic
 p.Color=Color3.fromHex(color)
 if shape=="Orb" then
  local mesh=Instance.new("SpecialMesh")
  mesh.MeshType=Enum.MeshType.Sphere
  mesh.Parent=p
 elseif shape=="Disk" then
  p.Shape=Enum.PartType.Cylinder
  size=Vector3.new(size.Y,size.X,size.Z)
  cf*=CFrame.Angles(0,0,math.pi/2)
 end
 p.Size=size
 p.CFrame=cf
 p.Parent=parent
 return p
end
function Scene.build(radius:number)
 local geometry:any=require(Shared.Game.ArenaGeometry)
 local folder=Instance.new("Folder")
 folder.Name="ArenaArt"
 folder.Parent=workspace
 local crowd:{{part:Part,base:CFrame}}={}
 local ring:{Part}={}
 local stands:{Part}={}
 local scale=radius/100
 local count=0
 local lastView:Vector3?=nil
 task.spawn(function()
  for _,key in {"Floor","Cover","Compass","Stand","Gate","Pennant","Grove","Scuffs"} do
   local kit=geometry[key]
   for i=1,kit.count do
    local frame=CFrame.new(origin)*CFrame.Angles(0,kit.offset+2*math.pi*i/kit.count,0)*CFrame.new(0,0,-kit.radius*radius)
    for _,v in kit.parts do
     if not folder.Parent then return end
     local x=if key=="Cover" then 1 else scale
     local y=if key=="Compass" or key=="Scuffs" or key=="Floor" then scale else 1
     local cf=frame*CFrame.new(v[4]*x,.035+v[6],-v[5]*y)*CFrame.Angles(0,v[10],0)
     local p=part(folder,v[1],Vector3.new(v[7]*x,v[9],v[8]*y),cf,v[3],v[2])
     if key=="Stand" or key=="Gate" or key=="Grove" or key=="Pennant" then table.insert(stands,p) end
     if v[1]=="Fan" or v[1]=="Hair" or v[1]=="Face" then table.insert(crowd,{part=p,base=p.CFrame}) end
     if v[1]=="Lantern" then p.Material=Enum.Material.Neon end
     count+=1;lastView=nil
     if count%160==0 then task.wait() end
    end
   end
  end
 end)
 local tint=Instance.new("ColorCorrectionEffect")
 tint.Name="ArenaSunset"
 tint.Parent=game:GetService("Lighting")
 local scroll=Instance.new("Model")
 scroll.Name="ArenaScroll"
 scroll.Parent=folder
 local core=part(scroll,"Silk",Vector3.new(1.65,3.2,1.65),CFrame.identity,"ffffff","Disk")
 scroll.PrimaryPart=core
 for _,s in {-1,1} do
  part(scroll,"Handle",Vector3.new(2,.55,2),CFrame.new(0,1.77*s,0),"3d2b2b","Disk")
  part(scroll,"Brass",Vector3.new(1.8,.18,1.8),CFrame.new(0,1.32*s,0),"ffdb78","Disk")
 end
 local seal=part(scroll,"Seal",Vector3.new(1.8,.66,1.8),CFrame.identity,"ffdb78","Disk")
 seal.Material=Enum.Material.Neon
 local aura=part(folder,"Beacon",Vector3.new(9,.075,9),CFrame.identity,"ffdb78","Disk")
 aura.Material=Enum.Material.Neon
 local lastScroll:Vector3?=nil
 local lastRadius=0
 local lastCrowd=0
 local function update(state:Instance,now:number,left:number)
  local pos=state:GetAttribute("ScrollPosition")
  local kind=state:GetAttribute("ScrollType")
  if typeof(pos)=="Vector3" and typeof(kind)=="number" then
   local visible=now>=((state:GetAttribute("ScrollAt") :: number?) or 0)
   local c=Color3.fromHex(colors[kind])
   core.Color=c;aura.Color=c
   aura.CFrame=CFrame.new(pos+Vector3.yAxis*.32)*CFrame.Angles(0,0,math.pi/2)
   aura.Transparency=if visible then .55 else .65+.18*math.sin(now*6)
   scroll:PivotTo(CFrame.new(pos+Vector3.yAxis*(if visible then 3.4+.35*math.sin(now*3) else -30))*CFrame.Angles(.22,now*2,.5))
   lastScroll=pos
  elseif lastScroll then
   scroll:PivotTo(CFrame.new());aura.CFrame=CFrame.new();lastScroll=nil
  end
  if now>=lastCrowd then
   lastCrowd=now+.33
   for i,v in crowd do
    local height=if math.floor((i-1)/3)%4==math.floor(now*3)%4 then .42 else 0
    v.part.CFrame=v.base+Vector3.yAxis*height
   end
  end
  -- Let the overhead camera see players along the near rim.
  local camera=workspace.CurrentCamera
  if camera and (not lastView or (camera.CFrame.Position-lastView).Magnitude>1) then
   local eye=camera.CFrame.Position
   local focus=camera.Focus.Position
   lastView=eye
   local towards=(eye-focus).Unit
   for _,p in stands do
    local v=p.Position-focus
    local depth=v:Dot(towards)
    local offset=(v-towards*depth).Magnitude
    local fade=if depth>0 and offset<14+p.Size.Magnitude*.45 then .94 else 0
    if p.LocalTransparencyModifier~=fade then p.LocalTransparencyModifier=fade end
   end
  end
  if left>A.Final then return end
  tint.TintColor=Color3.new(1,.86,.8)
  local r=A.zone(radius,left)
  if math.abs(lastRadius-r)<.09 then return end
  lastRadius=r
  for i=1,64 do
   local cf=CFrame.new(origin)*CFrame.Angles(0,math.pi*i/32,0)*CFrame.new(0,.42,-r)
   local size=Vector3.new(r*.101,.23,.67)
   if not ring[i] then
    ring[i]=part(folder,"FinalCircle",size,cf,"ff532e","Box")
    ring[i].Material=Enum.Material.Neon
   else ring[i].Size=size;ring[i].CFrame=cf end
  end
 end
 return {update=update,clear=function() tint:Destroy();folder:Destroy() end}
end
return Scene
