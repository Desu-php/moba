--!strict
-- Keep a warm, visible fire core even when editable images or particles are unavailable.
local Phoenix = {}
local hot=Color3.fromRGB(255,228,97)
local orange=Color3.fromRGB(255,110,12)
local red=Color3.fromRGB(211,37,4)
local function embers(part:BasePart,impact:boolean)
 local e=Instance.new("ParticleEmitter")
 e.Name="Cinders"
 e.Texture="rbxasset://textures/particles/sparkles_main.dds"
 e.Color=ColorSequence.new(hot,orange)
 e.LightEmission=.95
 e.LightInfluence=0
 e.Rate=if impact then 0 else 23
 e.Speed=if impact then NumberRange.new(7,19) else NumberRange.new(3,8)
 e.Lifetime=NumberRange.new(.14,.34)
 e.Acceleration=Vector3.new(0,6,0)
 e.Size=NumberSequence.new(.24,0)
 e.EmissionDirection=Enum.NormalId.Back
 e.SpreadAngle=if impact then Vector2.new(180,180) else Vector2.new(43,43)
 e.Parent=part
 if impact then e:Emit(13) end
end
local function tail(body:Part,side:number)
 local a,b=Instance.new("Attachment"),Instance.new("Attachment")
 a.Position=Vector3.new(0,side*.15,.08)
 b.Position=Vector3.new(.22*side,side*.63,.25)
 a.Parent=body;b.Parent=body
 local trail=Instance.new("Trail")
 trail.Name="FlameTail"
 trail.Attachment0=a;trail.Attachment1=b
 trail.FaceCamera=true
 trail.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,hot),ColorSequenceKeypoint.new(.35,orange),ColorSequenceKeypoint.new(1,red)})
 trail.Transparency=NumberSequence.new(.08,1)
 trail.WidthScale=NumberSequence.new(1,0)
 trail.MinLength=.04;trail.LightEmission=.72;trail.LightInfluence=0
 trail.Lifetime=if side>0 then .12 else .085
 trail.Parent=body
end
function Phoenix.launch(folder: Folder, origin: Vector3, finish: Vector3)
 local delta = finish - origin
 local direction = if delta.Magnitude > .001 then delta.Unit else Vector3.zAxis
 local body=Instance.new("Part")
 body.Name="PhoenixCore"
 body.Material=Enum.Material.Neon;body.Color=hot
 body.Anchored=true;body.CanCollide=false;body.CanTouch=false;body.CanQuery=false;body.CastShadow=false
 body.Size=Vector3.new(.82,.82,1.36)
 Instance.new("SpecialMesh",body).MeshType=Enum.MeshType.Sphere
 body.CFrame=CFrame.lookAt(origin,origin+direction)
 local shell=body:Clone()
 shell.Name="PhoenixMantle";shell.Color=orange;shell.Transparency=.31
 shell.Size=Vector3.new(1.29,1.29,2.42);shell.Parent=folder
 tail(body,1);tail(body,-1);embers(body,false)
 local flame=Instance.new("ParticleEmitter")
 flame.Texture="rbxasset://textures/particles/fire_main.dds"
 flame.Name="PhoenixWake";flame.Color=ColorSequence.new(orange,red)
 flame.LightInfluence=0;flame.LightEmission=.65
 flame.EmissionDirection=Enum.NormalId.Back;flame.SpreadAngle=Vector2.new(15,15)
 flame.Speed=NumberRange.new(2,6);flame.Rate=48
 flame.Size=NumberSequence.new(2.1,0);flame.Lifetime=NumberRange.new(.07,.145)
 flame.Rotation=NumberRange.new(-180,180);flame.RotSpeed=NumberRange.new(-90,90)
 flame.Parent=body
 body.Parent=folder
 return {body=body,shell=shell,start=body.CFrame,delta=delta}
end

type Shot = typeof(Phoenix.launch(nil :: any, Vector3.zero, Vector3.zero))
function Phoenix.fly(shot: Shot, progress: number, age: number)
 shot.body.CFrame=(shot.start+shot.delta*progress)*CFrame.Angles(0,0,age*12)
 local width=1.27+.13*math.sin(age*32)
 shot.shell.Size=Vector3.new(width,width,2.46)
 shot.shell.CFrame=shot.body.CFrame*CFrame.new(0,0,.37)
end
function Phoenix.impact(anchor: BasePart)
 embers(anchor,true)
 local bloom=Instance.new("ParticleEmitter")
 bloom.Name="FlamePetals";bloom.Texture="rbxasset://textures/particles/fire_main.dds"
 bloom.Rate=0;bloom.LightEmission=.47;bloom.LightInfluence=0
 bloom.Lifetime=NumberRange.new(.21,.46);bloom.Speed=NumberRange.new(3,9)
 bloom.Rotation=NumberRange.new(-180,180);bloom.SpreadAngle=Vector2.new(180,180)
 bloom.Color=ColorSequence.new(orange,red);bloom.Size=NumberSequence.new(2.65,0)
 bloom.Parent=anchor;bloom:Emit(12)
 anchor.Material=Enum.Material.Neon;anchor.Color=hot
 Instance.new("SpecialMesh",anchor).MeshType=Enum.MeshType.Sphere
 return anchor
end
function Phoenix.burst(anchor:BasePart,progress:number)
 anchor.Size=Vector3.one*(.15+3.1*(1-(1-progress)^4))
 anchor.Color=hot:Lerp(red,math.min(progress*1.7,1))
 anchor.Transparency=math.min(.2+progress*1.75,1)
end
return Phoenix
