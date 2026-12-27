--!nonstrict
local D=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local studs=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits).toStuds
local Core=require(script.Parent.Fx.Core)
local Motion=require(script.Parent.NejiMotion)
local visibility=require(script.Parent.KamuiVisibility)
local Debris=game:GetService("Debris")
local cf,rot,v=CFrame.new,CFrame.Angles,Vector3.new
local ice,white,jade=Color3.fromHex("55BBFF"),Color3.fromHex("E9FBFF"),Color3.fromHex("0BC798")
local function anchorPart(parent,frame)
 local p=Instance.new("Part")
 p.Name="Hakke"
 p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Size=v(.1,.1,.1);p.CFrame=frame
 p.Transparency=1;p.Parent=parent
 return p
end
local function ring(parent,frame,radius,width,color,field)
 local anchor=anchorPart(parent,frame)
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
  b.Width0=width;b.Width1=width;b.FaceCamera=true;b.LightEmission=.19
  b.Color=ColorSequence.new(color);b.Transparency=NumberSequence.new(.25)
  b.Segments=if field then 1 else 14;b.Parent=anchor
 end
 return anchor
end
-- The rectangle is the actual field. The trigrams and inner orbit stay
-- inside it and do not rotate the server's axis-aligned boundary.
local function seal(folder,frame,r,field)
 ring(folder,frame,r,.24,jade,field)
 ring(folder,frame,r*.93,.1,white)
 ring(folder,frame,r*.48,.14,jade)
 ring(folder,frame,r*.24,.14,jade)
 local prepared=false
 return function(scope)
  if prepared then return end
  prepared=true
  local function mark(name,at,size,color,alpha)
   local p=scope:part(name,true)
   if not p then return end
   p.Shape=Enum.PartType.Cylinder
   p.Size=size
   p.CFrame=at
   p.Material=Enum.Material.SmoothPlastic
   p.Color=color
   p.Transparency=alpha
  end
  for i=0,7 do
   local angle=frame*rot(0,i*math.pi/4,0)
   for j=0,2 do
    local at=angle*cf(0,0,r*(.63+j*.073))
    local key="Trigram"..i..j
    if bit32.btest(i,2^j) then
     for _,s in {-1,1} do mark(key..s,at*cf(s*r*.08,0,0),v(r*.112,r*.022,r*.034),jade,.13) end
    else
     mark(key,at,v(r*.272,r*.022,r*.034),jade,.13)
    end
   end
  end
  for _,s in {-1,1} do
   local center=frame*cf(0,0,r*.12*s)*rot(0,0,math.pi/2)
   mark("Hakke"..s,center,v(.032,r*.24,r*.24),if s==1 then white else jade,.27)
   mark("Dot"..s,center*cf(.037,0,0),v(.035,r*.073,r*.073),if s==1 then jade else white,.08)
  end
 end
end
-- Tapered quarter circles make the direction of rotation visible from above.
local function ribbons(folder,count,width,color,opacity)
 local anchor=anchorPart(folder,CFrame.identity)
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
  beam.LightEmission=.41;beam.Segments=14;beam.Transparency=fade
  beam.Color=ColorSequence.new(color,white);beam.Parent=anchor
  beams[i]=beam
 end
 local previous=0
 return function(frame,radius,strength)
  anchor.CFrame=frame
  if strength then
   for _,beam in beams do beam.Width1=width*strength end
  end
  if math.abs(previous-radius)<.001 then return end
  previous=radius
  for _,beam in beams do
   for _,a in {beam.Attachment0,beam.Attachment1} do a.Position=a.Position.Unit*radius end
   beam.CurveSize0=.552285*radius;beam.CurveSize1=beam.CurveSize0
  end
 end
end
-- Allow for attributes arriving after the cast event.
local function currentCast(m,id,at,t)
 if not m.Parent or (m:GetAttribute("NejiCastAt") or 0)>at+.05 then return false end
 if (id=="NejiPalm" or id=="NejiTwin") and t>=D.Spells[id].duration then return true end
 return t<.25 or m:GetAttribute("NejiCast")==id
end

-- Short traces share the same pool and render pass as the field and rotation.
-- A Ball part collapses unequal axes to a sphere. Keep an ellipsoid
-- template in the shared pool for the low dome, palm traces and eye glints.
local oval=Instance.new("Part")
oval.Anchored=true
oval.CanCollide=false
oval.CanTouch=false
oval.CanQuery=false
oval.CastShadow=false
oval.Size=Vector3.one
oval.Material=Enum.Material.Neon
local sphere=Instance.new("SpecialMesh")
sphere.Name="HakkeSphere"
sphere.MeshType=Enum.MeshType.Sphere
sphere.Parent=oval

local function glow(scope,name,frame,size,color,alpha,optional)
 local p=scope:part(name,optional,oval)
 if not p then return end
 p.CFrame=frame
 p.HakkeSphere.Scale=size
 p.Color=color
 p.Transparency=math.clamp(alpha,0,1)
end

local function hand(m,root,right)
 local limb=m:FindFirstChild(if right then "RightHand" else "LeftHand")
 return if limb then limb.Position else root.Position+root.CFrame.LookVector*2
end

local function contact(folder,m,root,target,point,right,at,finisher)
 local from=hand(m,root,right)
 local to=point+v(0,.45,0)
 local length=(to-from).Magnitude
 local line=if length>.05 then CFrame.lookAt(from,to) else cf(from)
 Core.play(folder,at,if finisher then .21 else .13,function(age,scope)
  local t=age/(if finisher then .21 else .13)
  local fade=if (target and (not target.Parent or visibility.hidden(target))) or visibility.hidden(m)
   or not Core.visible(to,6) then 1 else t
  local r=if finisher then 3.6 else 2.15
  local w=.09+.21*(1-t)
  if length>.05 and length<10 then
   glow(scope,"PalmTrace",line*cf(0,0,-length*(.5+.5*t)),v(w,w,math.max(.05,length*(1-t))),ice,fade)
  end
  glow(scope,"Tenketsu",cf(to),Vector3.one*(.12+.91*(1-t)),white,fade)
  glow(scope,"PalmShock",cf(to)*rot(0,0,if right then .52 else -.52),
   v(.25+r*t,.11,.25+r*t),if finisher then jade else ice,fade,true)
 end)
end

local function wave(folder,m,root,id,at,frame,ground)
 local burst=id=="NejiBurst"
 local twin=id=="NejiTwin"
 local hit=if burst then 0 else .4
 local life=if burst then D.Spells[id].duration else hit+.24
 local center=if burst then frame else frame*cf(0,0,-studs(85))
 local radius=studs(D.Spells[id].radius)
 local boundary
 local fronts={}
 Core.play(folder,at,life+.04,function(age,scope)
  if age>=life then folder:Destroy() return end
  if not root.Parent or not currentCast(m,id,at,age) then folder:Destroy() return end
  local t=math.clamp((age-hit)/(life-hit),0,1)
  local fade=if burst then math.max(0,(age-.6)*10) else t*t
  local r=if burst then studs(150+15*math.min(6,math.floor(age*10))) else radius
  if not boundary then
   boundary=ring(folder,center*cf(0,-ground,0),r,.115,ice)
  end
  for _,b in boundary:GetChildren() do
   if b:IsA("Beam") then
    b.Width0=.05+.16*(1-fade)
    b.Width1=b.Width0
    b.Transparency=NumberSequence.new(if age<hit then .61 else .2+.8*fade)
    if burst then
     b.Attachment0.Position=b.Attachment0.Position.Unit*r
     b.CurveSize0=.552285*r
     b.CurveSize1=b.CurveSize0
    end
   end
  end
  if not burst then
   local reveal=not visibility.hidden(m)
   for i=1,if twin then 2 else 1 do
    local pos=hand(m,root,i==2)
    local size=.15+.76*math.min(1,age/hit)^2
    local alpha=if reveal then math.min(1,t*3) else 1
    glow(scope,"HakkeCore"..i,cf(pos),Vector3.one*size,white,alpha)
    glow(scope,"HakkeEdge"..i,cf(pos),Vector3.one*size*1.47,ice,.56+alpha,true)
   end
   if age<hit then return end
  end
  local out=1-(1-t)^3
  local reach=if burst then r else r*(.13+.87*out)
  local p=if burst then center else center*cf(0,0,-reach*.41)
  glow(scope,"Pressure",p,v(2*reach,(if burst then .65 else .52)*reach,reach*(if burst then 2 else 1.14)),ice,.84+.16*fade)
  for i=1,if twin then 2 else 1 do
   if not fronts[i] then fronts[i]=ribbons(folder,if burst then 4 else 3,if twin then .77 else .54,if i==1 then white else ice,.85) end
   local side=if twin then (i*2-3) else 0
   local arc=if burst then center*rot(0,age*6,0)*rot(.095,0,0)
    else center*cf(side*reach*.28,0,-reach*.56)*rot(math.pi/2,0,side*.43)*rot(0,side+t*3,0)
   fronts[i](arc,math.max(.1,reach*(if burst then .93 else .4)),1-fade)
  end
 end)
end

local function spin(folder,root,ground)
 local outer=ribbons(folder,4,1.3,ice,.86)
 local middle=ribbons(folder,3,1.8,ice,.67)
 local crown=ribbons(folder,3,1.05,white,.72)
 local core=ribbons(folder,2,.7,white,.92)
 local dust=ribbons(folder,4,.62,Color3.fromHex("D6BD93"),.58)
 return function(t,scope)
  local frame=cf(root.Position)
  local r=studs(D.spinRadius(t))
  local angle=D.spinTurns(t)*2*math.pi
  local pulse=(t%D.Spin.drain)/D.Spin.drain
  glow(scope,"Kaiten",frame,v(2*r,1.32*r,2*r),ice,.9+.018*math.cos(angle))
  outer(frame*rot(0,angle*.72,0)*rot(.115,0,0),r)
  middle(frame*cf(0,r*.30,0)*rot(0,angle*.9+1,0)*rot(-.16,0,0),r*.89)
  crown(frame*cf(0,r*.54,0)*rot(0,angle*1.08,0)*rot(.14,0,0),r*.59)
  core(frame*cf(0,.7,0)*rot(0,angle,0)*rot(.18,0,0),3.35)
  dust(frame*cf(0,-ground+.18*math.sin(pulse*math.pi),0)*rot(0,angle*.34,0),r*(.91+.09*pulse))
 end
end
local function play(msg)
 local m,id=msg.character,msg.id
 local root=m and m:FindFirstChild("HumanoidRootPart")
 if not root or not root.Parent then return end
 if id=="Strike" then
  Motion.fieldHit(m,msg.at)
  local castAt=m:GetAttribute("NejiCastAt") or msg.at
  local right=math.round((msg.at-castAt)/D.Field.interval)%2==0
  contact(root,m,root,msg.target,msg.point,right,msg.at,false)
  return
 end
 if not D.Spells[id] or id=="NejiSight" then return end
 if id=="NejiEye" then
  local head=m:FindFirstChild("Head")
  if not head then return end
  Core.play(head,msg.at,.48,function(age,scope)
   local t=math.clamp((age-.08)/.4,0,1)
   local open=math.sin(t*math.pi)^2
   local alpha=if visibility.hidden(m) or not Core.visible(head.Position,4) then 1 else 1-open
   local eye=head.CFrame*cf(0,.02,-head.Size.Z*.53)
   for _,s in {-1,1} do
    glow(scope,"Byakugan"..s,eye*cf(s*.29,0,0),v(.11+open*.31,.15,.15),white,alpha)
    glow(scope,"Gaze"..s,eye*cf(s*(.57+.82*t),0,0)*rot(0,0,s*.12),v(.12+1.93*open,.06,.1),ice,alpha,true)
   end
  end)
  return
 end

 local hp=m:FindFirstChildOfClass("Humanoid")
 -- Decorative paving sits above the physical floor.
 local ground=root.Size.Y*.5+(if hp then hp.HipHeight else 2)-.48
 local started=m:GetAttribute("NejiCastAt")
 local at=if typeof(started)=="number" and math.abs(started-msg.at)<.12 then started else msg.at
 local duration=D.Spells[id].duration
 local folder=Instance.new("Folder")
 folder.Name="EightTrigrams"
 folder.Parent=workspace
 Debris:AddItem(folder,math.max(.05,at+duration+.2-workspace:GetServerTimeNow()))
 if id=="NejiPalm" or id=="NejiTwin" or id=="NejiBurst" then
  wave(folder,m,root,id,at,cf(msg.point)*root.CFrame.Rotation,ground)
  return
 end
 local updateSpin,counter,orbit,drawSeal,board
 local base=cf(msg.point-v(0,ground,0))
 local field=if id=="Neji128" then D.Field else nil
 local radius=if field then math.min(field.halfX,field.halfZ) else 10
 if id=="NejiSpin" then
  updateSpin=spin(folder,root,ground)
 else
  drawSeal=seal(folder,base,radius,field)
  orbit=ribbons(folder,2,.32,jade,.9)
  if id=="Neji64" and msg.target and msg.target:FindFirstChild("HumanoidRootPart") then
   board=Instance.new("BillboardGui")
   board.Adornee=msg.target.HumanoidRootPart;board.Size=UDim2.fromOffset(72,38)
   board.Parent=folder
   counter=Instance.new("TextLabel");counter.BackgroundTransparency=1;counter.Size=UDim2.fromScale(1,1)
   counter.Font=Enum.Font.GothamBold;counter.TextSize=19;counter.TextColor3=jade;counter.TextStrokeTransparency=.22
   counter.Text="";counter.Parent=board
  end
 end
 local last=0
 Core.play(folder,at,duration+.05,function(t,scope)
  if t>=duration or not root.Parent or not currentCast(m,id,at,t) then folder:Destroy() return end
  if updateSpin then
   updateSpin(t,scope)
   return
  end
  drawSeal(scope)
  local cadence=if field then D.Field.interval else D.Palms.interval
  orbit(base*rot(0,t*1.84,0),radius*(.48+.09*(t%cadence)/cadence))
  if not counter then return end
  local target=msg.target
  if not target.Parent or visibility.hidden(target) then counter.Visible=false return end
  local camera=workspace.CurrentCamera
  local pos=target:GetPivot().Position
  counter.Visible=camera~=nil and (camera.Focus.Position-pos).Magnitude<=80
  if counter.Visible then
   -- Keep the count on the outside of the pair, even for a reversed camera.
   local side=if camera.CFrame.RightVector:Dot(pos-root.Position)<0 then -1 else 1
   board.StudsOffset=v(side*3.4,2.5,0)
  end
  local n=math.clamp(1+math.floor(t/cadence),1,D.Palms.pulses)
  if n<=last then return end
  last=n
  counter.Text=tostring(n*4)
  local right=n%2==1
  local level=if n%4==1 or n%4==0 then .59 else -.19
  local point=pos+root.CFrame.RightVector*(if right then .45 else -.45)+v(0,level,0)
  contact(folder,m,root,target,point,right,at+(n-1)*cadence,n==D.Palms.pulses)
 end)
end
return {play=play}
