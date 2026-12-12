--!nonstrict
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
local function ring(parent,frame,radius,width,color)
 local anchor=part(parent,frame,v(.1,.1,.1),color,1)
 local points={}
 for i=1,4 do
  local a=Instance.new("Attachment")
  a.CFrame=rot(0,i*math.pi/2,0)*cf(0,0,radius)
  a.Parent=anchor;points[i]=a
 end
 for i=1,4 do
  local b=Instance.new("Beam")
  b.Attachment0=points[i];b.Attachment1=points[i%4+1]
  b.CurveSize0=.552285*radius;b.CurveSize1=b.CurveSize0
  b.Width0=width;b.Width1=width;b.FaceCamera=true;b.LightEmission=.95
  b.Color=ColorSequence.new(color);b.Transparency=NumberSequence.new(.25)
  b.Segments=14;b.Parent=anchor
 end
 return anchor
end
local function seal(folder,frame,r)
 ring(folder,frame,r,.14,jade)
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
local function play(msg)
 local m=msg.character
 local root=m and m:FindFirstChild("HumanoidRootPart")
 if not root or not workspace.CurrentCamera or (workspace.CurrentCamera.CFrame.Position-msg.point).Magnitude>340 then return end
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
 local duration=if id=="NejiSpin" then 50 elseif id=="Neji64" then 2.2 else 8
 Debris:AddItem(folder,duration+.2)
 local arcs={}
 local sphere
 local counter
 if id=="NejiSpin" then
  sphere=part(folder,frame,v(1,1,1),ice,.81,Enum.PartType.Ball)
  for i=1,5 do arcs[i]=ring(folder,frame,18.75,.09+i*.036,if i%2==1 then ice else white) end
 else
  local hp=m:FindFirstChildOfClass("Humanoid")
  seal(folder,cf(msg.point-v(0,root.Size.Y*.5+(if hp then hp.HipHeight else 2)-.13,0)),if id=="Neji64" then 10 else 21.5)
  if id=="Neji64" and msg.target and msg.target:FindFirstChild("HumanoidRootPart") then
   local board=Instance.new("BillboardGui")
   board.Adornee=msg.target.HumanoidRootPart;board.Size=UDim2.fromOffset(72,38)
   board.StudsOffset=Vector3.new(1.9,2.2,0);board.MaxDistance=80;board.Parent=folder
   counter=Instance.new("TextLabel");counter.BackgroundTransparency=1;counter.Size=UDim2.fromScale(1,1)
   counter.Font=Enum.Font.GothamBold;counter.TextSize=23;counter.TextColor3=jade;counter.TextStrokeTransparency=.22
   counter.Text="";counter.Parent=board
  end
 end
 local last=0
 local conn
 conn=Run.RenderStepped:Connect(function()
  local t=workspace:GetServerTimeNow()-msg.at
  if not root.Parent or not folder.Parent or t>=duration or (t>.25 and m:GetAttribute("NejiCast")~=id)
   or (m:GetAttribute("NejiCastAt") or 0)>msg.at+.05 then conn:Disconnect();folder:Destroy();return end
  if sphere then
   local r=math.clamp(12.5+t*15.625,12.5,18.75)
   sphere.Size=v(r*2,11,r*2)
   for i,a in arcs do
    a.CFrame=frame*rot(0,i+t*(4+i),0)*rot(.12*math.sin(4*t+i),0,.16*math.cos(5*t+i))*cf(0,i-3,0)
    if t<.55 then
     for _,p in a:GetChildren() do if p:IsA("Attachment") then p.Position=p.Position.Unit*r end end
    end
   end
  elseif counter then
   local n=math.clamp(math.floor((t-.1)/.125),0,16)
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
