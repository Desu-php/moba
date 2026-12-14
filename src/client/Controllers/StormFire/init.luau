--!strict
local Shared = game.ReplicatedStorage.Shared
local Rules = require(Shared.Abilities.SasukeFireRules)
local Units = require(Shared.Abilities.WorldUnits)
local Atlas = require(script.Parent.EffectAtlas)

-- The first 16 tiles are the 4efb_gkk1_blt00 shell. The last 16 are its fire03 particles.
local sprites = Atlas.new(script, 16)
local Fire = {}
local plumeCount = 8

local function billboard(anchor: Part, name: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(1, 1)
	gui.LightInfluence = 0
	gui.MaxDistance = 370
	local sprite = sprites.create(gui)
	gui.Parent = anchor
	return {gui = gui, sprite = sprite}
end

-- A ground-level volume of the same fire atlas, sized from the server's hit zone.
function Fire.attachZone(parent: Folder, position: Vector3)
	local anchor=Instance.new("Part")
	anchor.Anchored=true
	anchor.CanCollide,anchor.CanTouch,anchor.CanQuery=false,false,false
	anchor.Transparency=1
	anchor.Size=Vector3.one*.1
	anchor.Position=position
	anchor.Parent=parent
	return {anchor=anchor,plume=billboard(anchor,"Flames")}
end

function Fire.updateZone(zone: typeof(Fire.attachZone(nil :: any,Vector3.zero)), center: Vector3, radius: number, age: number, index: number)
	zone.anchor.Position=center
	local plume=zone.plume
	plume.gui.StudsOffsetWorldSpace=Vector3.yAxis*(radius*.18)
	plume.gui.Size=UDim2.fromScale(2*radius,radius*(1+.06*math.sin(age*12+index)))
	sprites.show(plume.sprite,16+(math.floor(age*15)+index*3)%16)
end

-- The breath uses overlapping native volumes. Each one spans the next
-- centre, so the jet stays connected from the mouth even at low quality.
local amber=Color3.fromRGB(255,121,12)
local scarlet=Color3.fromRGB(181,33,4)
local function lobe(parent:Folder,point:Vector3,name:string,color:Color3)
 local p=Instance.new("Part")
 p.Name=name;p.Anchored=true;p.CastShadow=false
 p.CanCollide=false;p.CanQuery=false;p.CanTouch=false
 p.Color=color;p.Material=Enum.Material.Neon;p.Transparency=1;p.Position=point
 Instance.new("SpecialMesh",p).MeshType=Enum.MeshType.Sphere
 p.Parent=parent
 return p
end
local function fire(p:Part,scale:number)
 local e=Instance.new("ParticleEmitter")
 e.Name="FireTongues";e.Texture="rbxasset://textures/particles/fire_main.dds"
 e.Color=ColorSequence.new(amber,scarlet);e.LightEmission=.52;e.LightInfluence=0
 e.Lifetime=NumberRange.new(.23,.45);e.Rate=26
 e.Rotation=NumberRange.new(-180,180);e.RotSpeed=NumberRange.new(-95,95)
 e.EmissionDirection=Enum.NormalId.Front;e.SpreadAngle=Vector2.new(42,42)
 e.Speed=NumberRange.new(8,18);e.Acceleration=Vector3.new(0,12,0)
 e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.25*scale),NumberSequenceKeypoint.new(.25,scale),NumberSequenceKeypoint.new(1,0)})
 e.Transparency=NumberSequence.new(.08,1);e.Parent=p
 return e
end
function Fire.attach(parent: Folder, mouth: Vector3)
 local nodes={}
 local anchor=lobe(parent,mouth,"StormKaton",amber)
 local glow=Instance.new("PointLight");glow.Color=amber;glow.Range=12;glow.Brightness=0;glow.Parent=anchor
 for i=1,plumeCount do
  local t=i/plumeCount
  local core=lobe(parent,mouth,"Heart",Color3.fromRGB(255,209-70*t,44))
  local mantle=lobe(parent,mouth,"Flame",Color3.fromRGB(255,77,7))
  local flare=lobe(parent,mouth,"Tongue",Color3.fromRGB(242,58,8))
  local emitter=fire(mantle,1+12*t)
  table.insert(nodes,{core=core,mantle=mantle,flare=flare,emitter=emitter})
 end
 return {anchor=anchor,glow=glow,nodes=nodes}
end
type Effect = typeof(Fire.attach(nil :: any,Vector3.zero))
function Fire.update(effect: Effect, mouth: Vector3, origin: Vector3, direction: Vector3, age: number)
 local rise=math.clamp(age/.22,0,1)
 local launch=rise*rise*(3-2*rise)
 local length=math.max(.02,(Units.toStuds(Rules.front(age))-(mouth-origin):Dot(direction))*launch)
 local base=CFrame.lookAt(mouth,mouth+direction)
 effect.anchor.Position=mouth
 effect.glow.Brightness=launch*(1.55+.22*math.sin(age*17))
 local stride=length/plumeCount
 for i,node in effect.nodes do
  local t=(i-.5)/plumeCount
  local pulse=math.sin(age*16-i*1.61)
  local width=math.max(.05,(.52+Units.toStuds(Rules.radius(age))*.66*t^1.48)*launch)
  local depth=math.max(.15,stride*1.9+width*.75)
  local frame=base*CFrame.new(0,t*t*1.4,-length*t)
  node.core.CFrame=frame
  node.core.Size=Vector3.new(width*.71,width*.64,depth)
  node.core.Transparency=1-launch*(.94-.22*t)
  node.mantle.CFrame=frame*CFrame.Angles(0,0,age*2+i)
  node.mantle.Size=Vector3.new(width*(1.14+.12*pulse),width*1.05,depth*1.05)
  node.mantle.Transparency=1-launch*(.52+.09*pulse)
  local spin=age*4+i*2.4
  node.flare.CFrame=frame*CFrame.Angles(0,0,spin)*CFrame.new(width*.48,0,-width*.12)*CFrame.Angles(0,-.38,0)
  node.flare.Size=Vector3.new(width*.55,width*.48,depth*(.77+.14*pulse))
  node.flare.Transparency=1-launch*.54
 end
end
return Fire
