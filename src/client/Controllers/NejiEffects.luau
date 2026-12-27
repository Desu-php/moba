--!nonstrict
local D=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local studs=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits).toStuds
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Run=game:GetService("RunService")
local cf,rot,v=CFrame.new,CFrame.Angles,Vector3.new
local ice,white,jade=Color3.fromHex("55BBFF"),Color3.fromHex("E9FBFF"),Color3.fromHex("60FFBB")
local function part(parent,frame,size,color,alpha,shape)
 local p=Instance.new("Part")
 p.Name="Hakke"
 p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Shape=shape or Enum.PartType.Block;p.Size=size;p.CFrame=frame
 p.Material=Enum.Material.Neon;p.Color=color;p.Transparency=alpha;p.Parent=parent
 return p
end
local function flash(frame,start,goal,size,color,duration,alpha)
 local p=part(workspace,frame,start,color,alpha,Enum.PartType.Ball)
 Tween:Create(p,TweenInfo.new(duration),{CFrame=goal,Size=size,Transparency=1}):Play()
 Debris:AddItem(p,duration)
end
local function ring(parent,frame,radius,width,color,field)
 local anchor=part(parent,frame,v(.1,.1,.1),color,1)
 local points={}
 for i=1,4 do
  local a=Instance.new("Attachment")
  if field then
   a.Position=v(if i<=2 then field.halfX else -field.halfX,0,if i==1 or i==4 then field.halfZ else -field.halfZ)
  else
   a.CFrame=rot(0,i*math.pi/2,0)*cf(0,0,radius)
  end
  a.Parent=anchor;points[i]=a
 end
 for i=1,4 do
  local b=Instance.new("Beam")
  b.Attachment0=points[i];b.Attachment1=points[i%4+1]
  b.CurveSize0=if field then 0 else .552285*radius;b.CurveSize1=b.CurveSize0
  b.Width0=width;b.Width1=width;b.FaceCamera=true;b.LightEmission=.95
  b.Color=ColorSequence.new(color);b.Transparency=NumberSequence.new(.25)
  b.Segments=if field then 1 else 14;b.Parent=anchor
 end
 return anchor
end
local function seal(folder,frame,r,field)
 ring(folder,frame,r,.14,jade,field)
 ring(folder,frame,r*.93,.055,white)
 ring(folder,frame,r*.48,.09,jade)
 ring(folder,frame,r*.24,.13,jade)
 for i=0,7 do
  local angle=frame*rot(0,i*math.pi/4,0)
  for j=0,2 do
   local at=angle*cf(0,0,r*(.63+j*.073))
   if bit32.btest(i,2^j) then
    for _,s in {-1,1} do part(folder,at*cf(s*r*.076,0,0),v(r*.12,.04,r*.032),jade,.32) end
   else part(folder,at,v(r*.272,.04,r*.032),jade,.32) end
  end
 end
 for _,s in {-1,1} do
  local center=frame*cf(0,0,r*.12*s)*rot(0,0,math.pi/2)
  part(folder,center,v(.032,r*.24,r*.24),if s==1 then white else jade,.49,Enum.PartType.Cylinder)
  part(folder,center*cf(.037,0,0),v(.035,r*.073,r*.073),if s==1 then jade else white,.08,Enum.PartType.Cylinder)
 end
end
-- Tapered quarter circles make the direction of rotation visible from above.
local function ribbons(folder,count,width,color,opacity)
 local anchor=part(folder,CFrame.identity,Vector3.one,color,1)
 local beams={}
 local fade=NumberSequence.new({
  NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.34,1-opacity*.44),
  NumberSequenceKeypoint.new(.84,1-opacity),NumberSequenceKeypoint.new(1,1)})
 for i=1,count do
  local beam=Instance.new("Beam")
  local angle=i*2*math.pi/count
  local function endpoint(a)
   local point=Instance.new("Attachment")
   point.CFrame=rot(0,a,0)*cf(0,0,1)
   point.Parent=anchor
   return point
  end
  beam.Attachment0=endpoint(angle)
  beam.Attachment1=endpoint(angle+math.pi/2)
  beam.Width0=.035;beam.Width1=width;beam.FaceCamera=true
  beam.LightEmission=.85;beam.Segments=14;beam.Transparency=fade
  beam.Color=ColorSequence.new(color,white);beam.Parent=anchor
  beams[i]=beam
 end
 local previous=0
 return function(frame,radius)
  anchor.CFrame=frame
  if math.abs(previous-radius)<.001 then return end
  previous=radius
  for _,beam in beams do
   for _,a in {beam.Attachment0,beam.Attachment1} do a.Position=a.Position.Unit*radius end
   beam.CurveSize0=.552285*radius;beam.CurveSize1=beam.CurveSize0
  end
 end
end
local function spin(folder,m,root)
 local hp=m:FindFirstChildOfClass("Humanoid")
 local ground=root.Size.Y*.5+(if hp then hp.HipHeight else 2)-.12
 local shell=part(folder,root.CFrame,Vector3.one,ice,.87)
 local mesh=Instance.new("SpecialMesh")
 mesh.MeshType=Enum.MeshType.Sphere;mesh.Parent=shell
 local outer=ribbons(folder,4,1.3,ice,.86)
 local middle=ribbons(folder,3,1.8,ice,.67)
 local crown=ribbons(folder,3,1.05,white,.72)
 local core=ribbons(folder,2,.7,white,.92)
 local dust=ribbons(folder,4,.62,Color3.fromHex("D6BD93"),.58)
 return function(t)
  local frame=cf(root.Position)
  local r=studs(D.spinRadius(t))
  local angle=D.spinTurns(t)*2*math.pi
  local pulse=(t%D.Spin.drain)/D.Spin.drain
  shell.CFrame=frame
  mesh.Scale=v(2*r,1.32*r,2*r)
  shell.Transparency=.87+.018*math.cos(angle)
  outer(frame*rot(0,angle*.72,0)*rot(.115,0,0),r)
  middle(frame*cf(0,r*.30,0)*rot(0,angle*.9+1,0)*rot(-.16,0,0),r*.89)
  crown(frame*cf(0,r*.54,0)*rot(0,angle*1.08,0)*rot(.14,0,0),r*.59)
  core(frame*cf(0,.7,0)*rot(0,angle,0)*rot(.18,0,0),3.35)
  dust(frame*cf(0,-ground+.18*math.sin(pulse*math.pi),0)*rot(0,angle*.34,0),r*(.91+.09*pulse))
 end
end
local function play(msg)
 local m=msg.character
 local root=m and m:FindFirstChild("HumanoidRootPart")
 if not root or not workspace.CurrentCamera or (workspace.CurrentCamera.Focus.Position-msg.point).Magnitude>340 then return end
 local id=msg.id
 local frame=root.CFrame
 if id=="Strike" then
  flash(cf(msg.point),v(.5,.5,.5),cf(msg.point),v(3,3,3),ice,.21,.21)
  return
 end
 if id=="NejiEye" then
  flash(frame*cf(0,1.6,-.6),v(.1,.12,.1),frame*cf(0,1.6,-.8),v(4,.14,.3),white,.36,.11)
  return
 end
 if id=="NejiPalm" or id=="NejiTwin" then
  task.delay(math.max(0,msg.at+.39-workspace:GetServerTimeNow()),function()
   if not m.Parent or (m:GetAttribute("NejiCastAt") or 0)>msg.at+.05 then return end
   local from=root.CFrame
   local twin=id=="NejiTwin"
   for i=-1,1 do
    local ray=from*rot(0,i*(if twin then .6 else .32),0)
    local r=if twin then 17 else 11
    flash(ray*cf(0,0,-1),v(.6,.6,1),ray*cf(0,0,-r),v(6,6,r),ice,.32,.42)
    local arc=ring(workspace,ray*rot(math.pi/2,0,0),3.2,.24,white)
    Tween:Create(arc,TweenInfo.new(.27),{CFrame=ray*cf(0,0,-r)*rot(math.pi/2,0,0)}):Play()
    Debris:AddItem(arc,.28)
   end
  end)
  return
 end
 if id=="NejiBurst" then
  flash(frame,Vector3.one*2,frame,v(30,11,30),ice,.7,.32)
  for i=1,3 do Debris:AddItem(ring(workspace,frame,i*5,.12,white),i*.19) end
  return
 end
 local folder=Instance.new("Folder");folder.Name="EightTrigrams";folder.Parent=workspace
 local duration=D.Spells[id].duration
 Debris:AddItem(folder,duration+.2)
 local updateSpin
 local counter
 local visibility=require(script.Parent.KamuiVisibility)
 if id=="NejiSpin" then
  updateSpin=spin(folder,m,root)
 else
  local hp=m:FindFirstChildOfClass("Humanoid")
  local field=if id=="Neji128" then D.Field else nil
  local base=cf(msg.point-v(0,root.Size.Y*.5+(if hp then hp.HipHeight else 2)-.13,0))
  seal(folder,base,if field then math.min(field.halfX,field.halfZ) else 10,field)
  if id=="Neji64" and msg.target and msg.target:FindFirstChild("HumanoidRootPart") then
   local board=Instance.new("BillboardGui")
   board.Adornee=msg.target.HumanoidRootPart;board.Size=UDim2.fromOffset(72,38)
   board.StudsOffset=Vector3.new(1.9,2.2,0);board.Parent=folder
   counter=Instance.new("TextLabel");counter.BackgroundTransparency=1;counter.Size=UDim2.fromScale(1,1)
   counter.Font=Enum.Font.GothamBold;counter.TextSize=23;counter.TextColor3=jade;counter.TextStrokeTransparency=.22
   counter.Text="";counter.Parent=board
  end
 end
 local last=0
 local conn
 conn=Run.RenderStepped:Connect(function()
  local t=workspace:GetServerTimeNow()-msg.at
  if not root.Parent or not folder.Parent or t>=duration or ((t>.25 or m:GetAttribute("NejiCastAt")==msg.at) and m:GetAttribute("NejiCast")~=id)
   or (m:GetAttribute("NejiCastAt") or 0)>msg.at+.05 then conn:Disconnect();folder:Destroy();return end
  if updateSpin then
   updateSpin(math.max(0,t))
  elseif counter then
   if not msg.target.Parent or visibility.hidden(msg.target) then
    counter.Visible=false
    return
   end
   local camera=workspace.CurrentCamera
   counter.Visible=camera~=nil and (camera.Focus.Position-msg.target:GetPivot().Position).Magnitude<=80
   local n=math.clamp(1+math.floor(t/D.Palms.interval),0,D.Palms.pulses)
   if n>last and msg.target.Parent then
    counter.Text=tostring(n*4)
    last=n
    local point=msg.target:GetPivot()*cf((n%2-.5)*.9,math.sin(n*2)*.7,0)
    flash(point,v(.38,.38,.38),point,v(2.7,.3,2.7),white,.13,.06)
    flash(frame*cf(0,.5,-1),v(.25,.25,1),CFrame.lookAt(point.Position,frame.Position),v(.22,.25,5),ice,.15,.15)
   end
  end
 end)
end
return {play=play}
