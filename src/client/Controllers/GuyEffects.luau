--!nonstrict
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Effects={}
local v=Vector3.new
local function flash(cf,size,goal,final,color,duration,shape)
 local part=Instance.new("Part")
 part.Name="GuyFX";part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
 part.CastShadow=false;part.Material=Enum.Material.Neon;part.Color=color
 part.Transparency=.27;part.Shape=shape or Enum.PartType.Ball
 part.Size=size;part.CFrame=cf;part.Parent=workspace
 Tween:Create(part,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=goal,Size=final,Transparency=1}):Play()
 Debris:AddItem(part,duration+.04)
end
local function burst(p,c,n)
 for i=1,12 do
  local frame=CFrame.new(p)*CFrame.Angles(0,i*math.pi/6,0)
  flash(frame,v(.4,.32,1),frame*CFrame.new(0,.8,-n),v(.04,.08,n*.75),c,.36)
 end
end
local function beast(a,b,dragon,c)
 local direction=b-a
 if direction.Magnitude<.01 then return end
 local frame=CFrame.lookAt(a,b)
 local duration=if dragon then .4 else .61
 local model=Instance.new("Model");model.Name=if dragon then "CrimsonDragon" else "AirTiger"
 local function piece(name,size,offset,color,rotation)
  local part=Instance.new("Part");part.Name=name
  part.Anchored=true;part.CanCollide=false;part.CanQuery=false;part.CanTouch=false;part.CastShadow=false
  part.Material=Enum.Material.Neon;part.Size=size;part.Color=color;part.Transparency=if name=="Eye" then 0 else .27
  part.Shape=Enum.PartType.Ball;part.CFrame=frame*CFrame.new(offset)*(rotation or CFrame.identity)
  part.Parent=model
 end
 local white=Color3.fromHex("FFF4C9")
 piece("Brow",v(5.6,4.5,5),v(0,0,0),c)
 piece("Jaw",v(3.6,1.1,3.2),v(0,-2,-1.6),c)
 piece("Snout",v(3.8,1.6,3.5),v(0,-.51,-2),white)
 for _,s in {-1,1} do
  piece("Eye",v(1.15,.39,.42),v(1.24*s,.58,-2.1),Color3.fromHex("37203C"),CFrame.Angles(0,-s*.33,s*.39))
  piece("Fang",v(.4,1.45,.45),v(s*1.16,-1.36,-2.7),white)
  piece("Ear",if dragon then v(.8,4,.7) else v(1.48,1.68,1),v(1.86*s,2,0),white,CFrame.Angles(.53,0,-.48*s))
  for i=1,3 do piece("Mane",v(.73,.63,5),v(s*(2.3-.27*i),1.9-i,1.6+i*.5),c,CFrame.Angles(.23,s*.32,0)) end
 end
 model.WorldPivot=frame;model.Parent=workspace
 Debris:AddItem(model,duration+.25)
 local started=os.clock()
 local last=-1
 while model.Parent do
  local t=math.clamp((os.clock()-started)/duration,0,1)
  local p=a:Lerp(b,t)+Vector3.yAxis*(math.sin(t*math.pi)*2)
  local cf=CFrame.new(p)*frame.Rotation
  model:PivotTo(cf)
  if t-last>.045 then
   last=t
   flash(cf,v(4,4,7),cf*CFrame.new(0,1,1),v(.6,.6,4),c,.3)
  end
  if t>=1 then break end
  game:GetService("RunService").Heartbeat:Wait()
 end
 model:Destroy();burst(b,c,if dragon then 26 else 31)
end
function Effects.play(msg)
 local m,id,a,b=msg.character,msg.id,msg.origin,msg.point
 local cam=workspace.CurrentCamera
 if not m or not m.Parent or not cam or math.min((cam.CFrame.Position-a).Magnitude,(cam.CFrame.Position-b).Magnitude)>210 then return end
 local color=Color3.fromHex(if msg.gate==8 then "FF3B24" elseif msg.gate==7 then "91EBFF" else "92FFC0")
 local root=m:FindFirstChild("HumanoidRootPart")
 if not root then return end
 if id=="GuyTiger" then task.delay(.44,beast,a,b,false,color)
 elseif id=="Dragon" then task.spawn(beast,a,b,true,color)
 elseif id=="GuyNight" or id=="GuyGate" then
  local length=if id=="GuyNight" then 2 else .55
  for i=1,14 do
   local cf=CFrame.new(a)*CFrame.Angles(0,i*math.pi/7,0)*CFrame.new(0,-2,-2.7)
   flash(cf,v(.48,1,.5),cf*CFrame.new(0,5,1),v(.09,12,.16),color,length)
  end
  burst(a,color,if msg.gate==6 then 25 else 8)
 elseif id=="GuyAsa" then
  for i=1,25 do
   task.delay(i*.06,function()
    if not root.Parent or m:GetAttribute("GuyCast")~=id then return end
    local cf=root.CFrame*CFrame.new((if i%2==0 then 1 else -1),.6,0)*CFrame.Angles(math.sin(i)*.32,math.cos(i*4)*.53,0)
    flash(cf,v(.7,.7,2),cf*CFrame.new(0,0,-12),v(.18,.18,6),Color3.fromHex(if i%2==0 then "FF641C" else "FFCA46"),.25)
   end)
  end
 elseif id=="GuySekizo" and (b-a).Magnitude>.01 then
  local cf=CFrame.lookAt(a,b)
  flash(cf,v(.6,.6,1),cf*CFrame.new(0,0,-(b-a).Magnitude*.6),v(6,6,(b-a).Magnitude),Color3.new(1,1,1),.32)
  task.delay(.2,burst,b,color,10)
 elseif id=="GuyJump" or id=="GuySenpu" then
  burst(a,color,5)
 elseif id=="Impact" or id=="GuyNingame" then burst(b,Color3.fromHex("FFE6BF"),12)
 end
end
return Effects
