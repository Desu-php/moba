--!nonstrict
-- World-space illusions. The victim alone gets the short colour grade.
local Players=game:GetService("Players")
local cf,rot,v=CFrame.new,CFrame.Angles,Vector3.new
local ink=Color3.fromRGB(15,10,14)
local blood=Color3.fromRGB(222,17,14)
local light=Color3.fromRGB(255,172,79)
local pearl=Color3.fromRGB(254,235,198)
local tau=math.pi*2
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local function oval(make,f,name,size,color)
 local p=make(f,name,size,color,0)
 Instance.new("SpecialMesh",p).MeshType=Enum.MeshType.Sphere
 return p
end
local function iris(make,f,d,ms)
 local parts={}
 local function layer(name,x,y,z,w,h,c,roll)
  table.insert(parts,{oval(make,f,name,v(w*d,h*d,.032),c),cf(x*d,y*d,z*d)*rot(0,0,roll or 0)})
 end
 layer("Limbus",0,0,0,1.04,1.04,ink)
 layer("Iris",0,0,.014,.97,.97,blood)
 layer("Pupil",0,0,.045,.25,.25,ink)
 for i=0,2 do
  local a=i*tau/3
  local x,y=math.cos(a),math.sin(a)
  if ms then
   layer("Pinwheel",x*.2,y*.2,.027,.52,.19,ink,a+.65)
   layer("Hook",x*.305-y*.153,y*.305+x*.153,.03,.29,.10,ink,a+1.43)
  else
   layer("Tomoe",x*.307,y*.307,.027,.135,.135,ink)
   layer("Tail",x*.325-y*.069,y*.325+x*.069,.03,.15,.052,ink,a+1.28)
  end
 end
 return function(frame,fade)
  for _,s in parts do s[1].CFrame=frame*s[2];s[1].Transparency=fade end
 end
end
local function rings(make,folder,number,color)
 local marks={}
 for j=1,number do marks[j]=make(folder,"Arc",v(1,.07,.07),color,.2) end
 return function(frame,radius,gap,fade)
  for j,p in marks do
   p.CFrame=frame*rot(0,0,j*tau/number)*cf(0,radius,0)
   p.Size=v(math.max(.01,radius*2*math.tan(math.pi/number)*gap),.075,.075)
   p.Transparency=fade
  end
 end
end
local function face(pos)
 local camera=workspace.CurrentCamera
 return cf(pos)*(if camera then camera.CFrame.Rotation else CFrame.identity)
end
local function targetPos(m,point)
 return if m and m.Parent then m:GetPivot().Position else point
end
local function build(msg,f,make)
 local id=msg.id
 local source=msg.character
 local victim=msg.target
 local point=msg.point
 local function anchor() return targetPos(victim,point) end
 local function owner() return targetPos(source,point) end
 if id=="ItachiTsuki" then
  local moon=iris(make,f,4.5,true)
  local halo=rings(make,f,22,blood)
  local poles={}
  for j=1,7 do
   local rod=make(f,"Shadow",v(.13,7,.13),ink,.13)
   local cross=make(f,"Cross",v(2.4,.12,.12),ink,.16)
   poles[j]={rod,cross}
  end
  local tint
  if victim and Players.LocalPlayer and Players.LocalPlayer.Character==victim then
   tint=Instance.new("ColorCorrectionEffect");tint.Name="Tsukuyomi";tint.Parent=workspace.CurrentCamera
   f.Destroying:Once(function() tint:Destroy() end)
  end
  return function(t,fade)
   if t*msg.duration>.22 and (not victim or not victim.Parent or not victim:GetAttribute("SoulHeld")) then return false end
   local pos=anchor()
   local frame=face(pos)
   local age=t*msg.duration
   local beat=(.5+.5*math.cos(age*math.pi*2/D.TsukiTick))^3
   moon(frame*cf(0,4.35+.13*beat,-3.8)*rot(0,0,-t*2.1-.04*beat),fade)
   halo(cf(pos-v(0,2.78,0))*rot(math.pi/2,0,0),5.1+.4*beat,.98,.2+.8*fade)
   for j,p in poles do
    local a=(j-4)*.46+.09*math.sin(age*.75)
    local base=frame*cf(math.sin(a)*5.1,.3+math.sin(j*5)*.6-6*fade,-math.cos(a)*5.1)*rot(0,0,math.sin(j)*.16)
    p[1].CFrame=base;p[2].CFrame=base*cf(0,2,0)
    p[1].Transparency=fade;p[2].Transparency=fade
   end
   if tint then
    local power=(1-fade)*(.93+.07*beat)
    tint.TintColor=Color3.new(1,1-.56*power,1-.55*power)
    tint.Contrast=.23*power;tint.Saturation=-.7*power
   end
  end
 elseif id=="ItachiPaper" or id=="ItachiDark" then
  local paper=id=="ItachiPaper"
  local pieces={}
  for j=1,13 do
   local p=make(f,if paper then "Paper" else "Shadow",if paper then v(.49,.79,.035) else v(.26,3.9,.28),if paper then pearl else ink,.05)
   if not paper then Instance.new("SpecialMesh",p).MeshType=Enum.MeshType.Wedge end
   local mark=make(f,if paper then "Script" else "Ember",if paper then v(.08,.53,.055) else v(.065,2,.07),blood,.05)
   pieces[j]={p,mark}
  end
  return function(t,fade)
   if paper and t*msg.duration>.22 and (not victim or not victim:GetAttribute("SoulHeld")) then return false end
   local pos=anchor()
   for j,s in pieces do
    local a=t*6+j*2.4
    local h=if paper then math.sin(j*1.3+t*6.28)*2.35 else -1.28+.6*math.sin(a*2)
    local frame=cf(pos)*rot(0,a,0)*cf(0,h,1.96+fade*1.7)*rot(.2,if paper then a*2 else 0,.3*math.sin(a))
    s[1].CFrame=frame;s[2].CFrame=frame*cf(0,0,if paper then 0 else .14)
    s[1].Transparency=fade;s[2].Transparency=fade
   end
  end
 elseif id=="ItachiBind" or id=="ItachiSeal" then
  local seal=id=="ItachiSeal"
  local ring=rings(make,f,18,if seal then light else blood)
  local pins={}
  for j=1,6 do
   local p=make(f,if seal then "SealRibbon" else "BindingPin",v(.16,.16,3.8),if seal then light else ink,.05)
   pins[j]={p,oval(make,f,"Point",v(.21,.21,.46),blood)}
  end
  return function(t,fade)
   if seal and t*msg.duration>.25 and (not victim or not victim:GetAttribute("ItachiSealed")) then return false end
   local pos=if seal then point else anchor()
   local close=math.min(1,t*msg.duration/1.05)
   local radius=if seal then 2.45*(1-close)^3+.87+.08*math.sin(t*22) else 2.24
   ring(cf(pos)*rot(math.pi/2,0,t*3),radius,.9,fade)
   for j,s in pins do
    local frame=cf(pos)*rot(0,j*tau/6+(if seal then t*15 else 0),.18)*cf(0,j%3-1,radius*.64+fade*3)*rot(.22,0,0)
    if seal then s[1].Size=v(.16,.16,3.8-2.9*close);frame*=rot(0,.75*close,0) end
    s[1].CFrame=frame;s[2].CFrame=frame*cf(0,0,-s[1].Size.Z*.49)
    s[1].Transparency=fade;s[2].Transparency=fade
   end
  end
 elseif id=="MirrorReturn" or id=="Windup" then
  local slash=oval(make,f,"Glint",v(.2,.2,1),light)
  local edge=oval(make,f,"Blade",v(.42,.42,1),blood)
  return function(t,fade)
   local a,b=owner()+v(0,1,0),anchor()
   if id=="Windup" and source then
    local avatar=source:FindFirstChild("ItachiAvatar")
    local grip=avatar and avatar:FindFirstChild("Guard")
    if grip then a=grip.Position end
   end
   local delta=b-a
   local dir=if delta.Magnitude>.01 then delta.Unit else Vector3.zAxis
   local u=if id=="Windup" then math.clamp((t-.48)/.48,0,1) else t
   local endPoint=a+delta*u*u*(3-2*u)
   local len=math.max(.08,(endPoint-a).Magnitude*(if id=="Windup" then 1 else .45))
   local frame=cf(endPoint)*CFrame.lookAt(Vector3.zero,dir)*cf(0,0,len/2)
   slash.Size=v(.14,.14,len);slash.CFrame=frame;slash.Transparency=fade
   edge.Size=v(.46,.46,len);edge.CFrame=frame;edge.Transparency=.43+.57*fade
  end
 elseif id=="ItachiLoop" or id=="LoopHold" or id=="ItachiMirror" then
  local mirror=id=="ItachiMirror"
  local r1=rings(make,f,20,blood)
  local r2=rings(make,f,16,if mirror then light else ink)
  local icon=iris(make,f,1.2,true)
  return function(t,fade)
   if id=="LoopHold" and t*msg.duration>.2 and (not victim or not victim:GetAttribute("SoulHeld")) then return false end
   local pos=if mirror then owner() else anchor()
   local base=cf(pos)*rot(math.pi/2,0,0)
   local lift=if id=="LoopHold" then (1-math.cos(t*msg.duration*tau))*.8 else 0
   r1(base*cf(0,0,2.6-lift)*rot(0,0,6*t),2.68,.78,.15+.85*fade)
   r2(base*cf(0,0,2.53+lift)*rot(0,0,-8*t),2.26,.6,.18+.82*fade)
   icon(face(pos+v(0,3,0))*rot(0,0,t*6),fade)
  end
 elseif id=="ItachiYata" or id=="ItachiSusanoo" or id=="ItachiRibs" then
  local guard=id=="ItachiYata"
  local a=rings(make,f,21,light)
  local b=rings(make,f,15,blood)
  return function(t,fade)
   local frame=if source and source.Parent then source:GetPivot() else cf(point)
   local base=if guard then frame*cf(0,.7,-3.8) else cf(frame.Position)*rot(math.pi/2,0,0)*cf(0,0,2.6-t*6)
   local radius=if guard then 3.35 else 2.25+t*2.45
   a(base*rot(0,0,3*t),radius,1,fade)
   b(base*rot(0,0,-5*t),radius*.81,.8,.21+.79*fade)
  end
 elseif id=="ItachiEye" or id=="ItachiFlame" or id=="ItachiExtinguish" then
  local icon=iris(make,f,if id=="ItachiEye" then 1.3 else 2.25,id~="ItachiEye")
  return function(t,fade)
   local pos=if id=="ItachiEye" then owner()+v(0,3,0) else point+v(0,1.5,0)
   icon(face(pos)*rot(0,0,3.5*(1-(1-t)^2)),fade)
  end
 end
 return nil
end
return build
