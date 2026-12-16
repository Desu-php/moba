--!nonstrict
-- Local water rig. A curved ribbon joins each pair of knots, so the current stays
-- continuous even on long casts. No meshes, downloaded textures or physics.
local V,CF,rot=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local deep,blue,aqua,foam=Color3.fromHex("075080"),Color3.fromHex("098ECD"),Color3.fromHex("47DFF8"),Color3.fromHex("E6FFFF")
local function unit(t) return math.clamp(t,0,1) end
local function smooth(t)
 t=unit(t)
 return t*t*(3-2*t)
end

local function ribbon(root,n,color,alpha)
 local knots,spans={},{}
 for i=1,n+1 do
  local a=Instance.new("Attachment")
  a.Parent=root;knots[i]=a
  if i>1 then
   local b=Instance.new("Beam")
   b.Attachment0=knots[i-1];b.Attachment1=a
   b.FaceCamera=false;b.Segments=6;b.LightInfluence=.18;b.LightEmission=.12
   b.Color=ColorSequence.new(color);b.Transparency=NumberSequence.new(alpha)
   b.Parent=root;spans[i-1]=b
  end
 end
 local points,widths={},{}
 local function draw()
  -- Adjacent spans share the same screen-facing edge, even in tight bends.
  local eye=root.CFrame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
  for i,a in knots do
   local p=points[i]
   local d=(points[i+1] or p)-(points[i-1] or p)
   local axis=if d.Magnitude>.001 then d.Unit else Vector3.xAxis
   local up=axis:Cross(eye-p)
   if up.Magnitude<.001 then up=axis:Cross(if math.abs(axis.Y)>.97 then Vector3.zAxis else Vector3.yAxis) end
   a.CFrame=CFrame.fromMatrix(p,axis,up.Unit)
   if i>1 then
    local b=spans[i-1]
    local curve=(p-points[i-1]).Magnitude*.34
    b.CurveSize0=curve;b.CurveSize1=curve
    b.Width0=widths[i-1];b.Width1=widths[i]
   end
  end
 end
 return {points=points,widths=widths,draw=draw}
end

local function spray(parent,rate,spread)
 local e=Instance.new("ParticleEmitter")
 e.Texture="rbxasset://textures/particles/smoke_main.dds"
 e.Size=NumberSequence.new(1.2,3.6)
 e.Lifetime=NumberRange.new(.27,.54);e.Rate=rate
 e.Color=ColorSequence.new(foam,aqua)
 e.Transparency=NumberSequence.new(.34,1)
 e.Speed=NumberRange.new(8,18);e.Acceleration=V(0,-32,0)
 e.SpreadAngle=Vector2.new(spread,spread)
 e.Rotation=NumberRange.new(0,360);e.RotSpeed=NumberRange.new(-100,100)
 e.LightInfluence=.12;e.Parent=parent
 return e
end

local function dragon(msg,facing,part)
 local windup,flight=msg.duration,.71
 local endAt=windup+flight
 local root=part(Vector3.one,deep,1)
 root.CFrame=facing
 local goal=facing:PointToObjectSpace(msg.point)
 local function path(t)
  -- Coil out of the water, then bank behind the caster before the dive.
  if t<windup then
   local u=unit(t/windup)
   local a=pi-(1-u)*7.3
   local r=6.8+.85*sin(4*u)
   return V(cos(a)*r, -3+15*smooth(u)+1.2*sin(u*2*pi),sin(a)*r)
  end
  local k=unit((t-windup)/flight)
  local u=k*(.55+.45*k)
  local start=V(-6.8-.85*sin(4),12,0)
  return start:Lerp(goal,u)+V(4.6*sin(u*pi)^2,6.3*sin(u*pi),-3*sin(u*pi))
 end
 local head={}
 local function detail(off,size,color,alpha,jaw)
  local p=part(size,color,alpha)
  table.insert(head,{p,off,size,jaw})
  return p
 end
 detail(CF(0,.3,.3),V(5.45,4.3,5.6),blue,.09)
 detail(CF(0,.48,-2.8)*rot(.12,0,0),V(4.3,2,6),aqua,.08)
 detail(CF(0,-.22,-2.6),V(3.8,1.22,5.45),deep,.04)
 detail(CF(0,-.38,-2.45),V(3.95,1.02,5.9),aqua,.08,true)
 detail(CF(0,.04,-2.55),V(3.4,.48,4.9),deep,.08,true)
 for _,s in {-1,1} do
  detail(CF(s*1.9,1.31,-1.66)*rot(.14,-s*.48,s*.4),V(1.6,.96,2.7),deep,.02)
  detail(CF(s*2.48,1.38,-2.43)*rot(.1,-s*.82,s*.48),V(.86,.64,1.56),Color3.fromHex("FF462F"),0).Material=Enum.Material.Neon
  detail(CF(s*2.08,1.99,-1.42)*rot(-.19,s*.34,s*.48),V(1.2,.7,3.6),foam,.06)
  detail(CF(s*2.32,2.55,2.46)*rot(-.55,s*.37,0),V(.83,.93,6.8),aqua,.08)
  detail(CF(s*2.96,3.66,4.44)*rot(-.71,s*.48,0),V(.4,.59,4.9),foam,.1)
  for j=1,3 do
   detail(CF(s*(2.1+j*.27),1.85-j*.96,2.05)*rot(-.24,s*(.28+j*.12),0),V(.66,1.25,5.9-j*.45),if j==2 then blue else aqua,.17)
   detail(CF(s*1.34,-.63,-1.82-j*.84)*rot(.22,0,s*.13),V(.48,if j==3 then 1.76 else 1,.48),foam,.01)
  end
 end
 local n=14
 local spine=ribbon(root,n,blue,.14)
 local neck={}
 for i=1,n do neck[i]=part(Vector3.one,blue,.27) end
 local belly=ribbon(root,n,deep,.27)
 local crest=ribbon(root,n,aqua,.08)
 local glint=ribbon(root,n,foam,.11)
 local whiskers={ribbon(root,5,foam,.05),ribbon(root,5,foam,.05)}
 local vapor=spray(head[1][1],30,85)
 local wake=spray(root,18,75)
 local ring=ribbon(root,12,foam,.14)
 local surge=ribbon(root,12,aqua,.36)
 local function impact(u)
  local r=1+20.875*(1-(1-u)^2)
  for i=0,12 do
   local a=i*pi/6
   local h=sin(pi*u)*(2.6+1.5*cos(a*5))
   local q=goal+V(cos(a)*r,h+.38,sin(a)*r)
   ring.points[i+1]=q;ring.widths[i+1]=1.3*(1-u)
   surge.points[i+1]=q-V(0,h*.5,0);surge.widths[i+1]=(1-u)*(h+1.8)
  end
  ring.draw();surge.draw()
 end
 impact(1)
 local function update(t)
  if t>.24 and t<windup-.12 and msg.character:GetAttribute("ZabuzaCast")~=msg.id then return false end
  local flash=smooth((t-windup+.28)/.52)
  local scale=.02+.98*smooth(t/.48)*(1-smooth((t-endAt+.08)/.14))
  local u=math.min(endAt,t)
  local pos=path(u)
  local forward=path(u+.022)-path(u-.022)
  local frame=CFrame.lookAlong(pos,forward.Unit)*rot(0,0,.23*sin(t*4))
  local bite=rot(-(.13+.14*smooth(t/.75)+.44*flash)*(1-smooth((t-endAt+.18)/.18)),0,0)
  for _,item in head do
   local off=if item[4] then bite*item[2] else item[2]
   item[1].CFrame=facing*frame*CF(off.Position*scale)*off.Rotation
   item[1].Size=item[3]*scale
  end
  for j,w in whiskers do
   for i=0,5 do
    local x=i/5
    w.points[i+1]=frame*(V((j*2-3)*(1.8+3.7*sin(x*2.3)),.5+1.3*sin(t*7-x*6)*x,-4.2+x*x*12)*scale)
    w.widths[i+1]=scale*.34*(1-x)
   end
   w.draw()
  end
  for i=0,n do
   local x=i/n
   local tau=t-x*(1.46-.83*smooth((t-windup)/flight))
   local p=path(tau)
   local d=(1-x^.95)*(1+.06*sin(x*22-t*11))*smooth(tau/.25)*(1-smooth((tau-endAt+.08)/.09))
   local a=x*10-t*6
   local radial=V(cos(a),sin(a),0)
   local k=i+1
   spine.points[k]=p;spine.widths[k]=5.25*d
   belly.points[k]=p-V(0,1.06*d,0);belly.widths[k]=3.45*d
   crest.points[k]=p+V(0,1.4*d,0)+radial*d;crest.widths[k]=1.84*d
   glint.points[k]=p+V(0,1.9*d,0)+radial*d;glint.widths[k]=.48*d
  end
  -- Give the current volume when it points straight into the camera.
  for i,p in neck do
   local a,b=spine.points[i],spine.points[i+1]
   local length=(a-b).Magnitude
   local width=.45*(spine.widths[i]+spine.widths[i+1])
   if length<.01 or width<.03 then
    p.Transparency=1
   else
    p.Transparency=.27
    p.Size=V(width,width,length*1.36+.48*width)
    p.CFrame=facing*CFrame.lookAt((a+b)*.5,b)
   end
  end
  spine.draw();belly.draw();crest.draw();glint.draw()
  if t>=endAt then impact(unit((t-endAt)/.65)) end
  wake.Enabled=t<windup
  if t>=endAt and vapor.Enabled then vapor.Enabled=false;vapor:Emit(35) end
 end
 return update,endAt+.65
end

local function vortex(msg,facing,part)
 local windup=msg.duration
 local travel=38*.04
 local root=part(Vector3.one,deep,1)
 local pool=part(Vector3.one,deep,.49)
 local core=part(Vector3.one,blue,.48)
 local arms={}
 local n=13
 for j=1,3 do
  arms[j]={sheet=ribbon(root,n,if j==1 then blue else aqua,.53),
   lip=ribbon(root,n,foam,.12),curl=ribbon(root,n,blue,.44),
   mist=spray(part(Vector3.one,foam,1),19,60)}
 end
 local drops={}
 for i=1,18 do drops[i]=part(Vector3.one,if i%3==1 then aqua else foam,.13) end
 local function update(t)
  if t>.2 and t<windup-.1 and msg.character:GetAttribute("ZabuzaCast")~=msg.id then return false end
  local run=unit((t-windup)/travel)
  local collapse=smooth((t-windup-travel+.07)/.42)
  local power=smooth(t/windup)
  local scale=.02+(.98+.06*sin(11*t))*power
  local height=scale*(1-collapse)
  local radius=scale*(1+.18*collapse)
  -- Follow the 38 server pulses, 25 Warcraft units per pulse after the first 100.
  local base=facing*CF(0,-2.55,-(100+25*37*run)/16)
  root.CFrame=base
  pool.CFrame=base;pool.Size=V(44*radius,.48,44*radius);pool.Transparency=.54+.46*collapse
  core.CFrame=base*CF(0,1.4*height,0)
  core.Size=V(25*radius,4.2*height+.04,25*radius);core.Transparency=.42+.58*collapse
  local spin=t*4.5+run*1.5
  for j,arm in arms do
   local start=spin+j*2*pi/3
   for i=0,n do
    local u=i/n
    local a=start-u*8.1
    local radial=V(cos(a),0,sin(a))
    local r=radius*(2+20.6*u^.83)
    local lift=(1.4+10*u*u+1.5*u*sin(a*3+t*6)+2*sin(u*pi))*height
    local p=radial*r+V(0,lift,0)
    local k=i+1
    local thickness=(.06+.94*math.max(0,sin(u*pi))^.42)*height
    arm.sheet.points[k]=p
    arm.sheet.widths[k]=(5+u*6)*thickness
    arm.curl.points[k]=p+radial*(1.75*thickness)-V(0,2*thickness,0)
    arm.curl.widths[k]=6*thickness
    arm.lip.points[k]=p+V(0,(2+3*u)*thickness,0)-radial*(.8*thickness)
    arm.lip.widths[k]=(.73+.53*sin(16*u+spin))*thickness
   end
   arm.sheet.draw();arm.curl.draw();arm.lip.draw()
   arm.mist.Parent.Position=base*arm.lip.points[n]
   arm.mist.Enabled=collapse==0
  end
  for i,p in drops do
   local u=(i*.618+t*1.33)%1
   local a=spin+i*2.4-u*.95
   local r=radius*(12+(i%5)+u*8)
   local h=height*(6+9*sin(pi*u)+i%4)
   p.CFrame=base*rot(0,a,0)*CF(r,h,0)*rot((u-.5)*1.8,0,0)
   p.Size=V(.35,.34,2.7+i%3)*math.max(.02,height*sin(u*pi))
   p.Transparency=.12+.88*collapse
  end
 end
 return update,windup+travel+.35
end
return {dragon=dragon,vortex=vortex}
