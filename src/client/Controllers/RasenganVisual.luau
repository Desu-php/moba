--!strict
-- Chakra currents with a reviewed Creator Store wind-blade mesh. See docs/CREATOR-ASSETS.md.
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StoreData=require(Shared.Config.CreatorVisualData)
local Factory=require(Shared.CreatorVisualFactory)
local Wind=require(script.Parent.Fx.Wind)
local Visual = {}
local cyan = Color3.fromRGB(80,198,255)
local ice = Color3.fromRGB(213,250,255)
local white = Color3.fromRGB(248,255,255)
type Current = { part: Part, ring: number, segment: number }
export type Orb = { group: Model, core: Part, heart: Part, plasma: Part, glow: Part, currents: {Current}, streams: {{Part}}, needles: {Part},
 storeBlade: Part, storeMesh: SpecialMesh, satellites:{Part}, light: PointLight, variant: string, changedAt: number, radius: number, detailed: boolean, size: number }
export type Burst = { group: Model, position: Vector3, started: boolean, at: number, duration: number, radius: number, variant: string }
local function part(parent: Instance, name: string, color: Color3): Part
 local p=Instance.new("Part"); p.Name=name; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false
 p.Material=Enum.Material.Neon; p.Color=color; p.CastShadow=false; p.Size=Vector3.one*.1; p.Parent=parent; return p
end
local function sphere(parent: Instance, name: string, color: Color3, transparency: number): Part
 local p=part(parent,name,color); p.Shape=Enum.PartType.Ball; p.Transparency=transparency; return p
end
function Visual.Create(parent: Instance, source: Model, detailed: boolean): Orb
 local group=Instance.new("Model"); group.Name="RasenganChakra"; group:SetAttribute("Source",source.Name); group.Parent=parent
 -- A bright ball wrapped in chakra fibres, with big streams spiralling around it.
 -- Saturated mid-value Neon stays cyan instead of clipping to white.
 local core=sphere(group,"ChakraCore",Color3.fromRGB(24,160,232),.3)
 local heart=sphere(group,"ChakraHeart",Color3.fromRGB(150,232,255),0)
 local plasma=sphere(group,"BluePlasma",Color3.fromRGB(80,200,255),.86)
 local glow=sphere(group,"ChakraHalo",Color3.fromRGB(30,132,235),.9)
 local function stick(name: string, color: Color3): Part
  local p=part(group,name,color); p.Shape=Enum.PartType.Cylinder; return p
 end
 local currents: {Current}={}
 for ring=1,if detailed then 7 else 3 do for segment=1,8 do
  table.insert(currents,{part=stick("RotatingChakraCurrent",if ring%2==0 then Color3.fromRGB(214,250,255) else Color3.fromRGB(16,112,214)),ring=ring,segment=segment})
 end end
 -- Each stream is a wide ribbon of three flat tones: deep outer edge, cyan body, pale inner edge.
 local streams: {{Part}}={}
 local tones={Color3.fromRGB(20,104,222),Color3.fromRGB(34,188,246),Color3.fromRGB(190,244,255)}
 for _=1,if detailed then 4 else 3 do
  for _,tone in if detailed then tones else {tones[2]} do
   local stream: {Part}={}
   for _=1,if detailed then 14 else 8 do table.insert(stream,stick("ChakraStream",tone)) end
   table.insert(streams,stream)
  end
 end
 local needles: {Part}={}
 for _=1,if detailed then 12 else 0 do table.insert(needles,stick("ChakraNeedle",white)) end
 local storeBlade,storeMesh=Factory.Part(StoreData.blade)
 storeBlade.Name="CreatorStoreWindBlades";storeBlade.Anchored=true;storeBlade.Transparency=1
 storeBlade.Material=Enum.Material.Neon;storeBlade.Color=Color3.fromRGB(145,230,255);storeBlade.Parent=group
 local light=Instance.new("PointLight"); light.Color=cyan; light.Range=5; light.Brightness=.22; light.Shadows=false; light.Parent=core
 local satellites:{Part}={};for i=1,3 do local p=sphere(group,"OrbitingRasengan"..i,Color3.fromRGB(33,169,238),1);table.insert(satellites,p) end
 return {group=group,core=core,heart=heart,plasma=plasma,glow=glow,currents=currents,streams=streams,needles=needles,
  storeBlade=storeBlade,storeMesh=storeMesh,light=light,satellites=satellites,variant="",changedAt=0,radius=.1,detailed=detailed,size=0}
end
function Visual.Update(state: Orb, source: Model, hand: BasePart, now: number, dt: number)
 local attr=source:GetAttribute("RasenganVariant")
 local variant=if attr=="Odama" or attr=="Rasenshuriken" or attr=="RasenRenShuriken" or attr=="ChoOdama" or attr=="PlanetaryRasengan" then attr else "Rasengan"
 if variant=="RasenRenShuriken" then variant="Rasenshuriken" end
 if variant~=state.variant then
  state.variant=variant; state.changedAt=now; state.group:SetAttribute("Variant",variant)
  state.group.Name=if variant=="Odama" then "OdamaRasenganChakra" elseif variant=="Rasenshuriken" then "RasenshurikenChakra" else "RasenganChakra"
 end
 local ready=source:GetAttribute("RasenganReadyAt"); local started=source:GetAttribute("RasenganStartedAt")
 -- CFrame stores float32 values. Unix-sized angles erase small ring offsets and
 -- frame-to-frame movement; keep all rotations relative to this short-lived cast.
 local animationTime=if typeof(started)=="number" then math.max(0,now-started) else now%100
 local preparation=if typeof(ready)=="number" and typeof(started)=="number" then math.clamp((now-started)/math.max(.1,ready-started),0,1) else 1
 local charge=if source:GetAttribute("RasenganPhase")=="Preparing" then .16+.84*preparation^1.2 else 1
 local targetRadius=(if variant=="ChoOdama" then math.min(9,3+animationTime*9) elseif variant=="Odama" then 2.15 elseif variant=="PlanetaryRasengan" then 1.3 elseif variant=="Rasenshuriken" then .95 else .72)*charge
 state.radius+=(targetRadius-state.radius)*(1-math.exp(-16*math.min(dt,.1)))
 local radius=math.max(.04,state.radius)
 local upgrade=math.max(0,1-(now-state.changedAt)/.35)
 local offset=if variant=="Odama" then Vector3.new(0,-1.9,-.3) elseif variant=="Rasenshuriken" then Vector3.new(0,-1,-.25) else Vector3.new(0,-.85,-.35)
 local position=hand.CFrame:PointToWorldSpace(offset)
 for i,p in state.satellites do
  p.Transparency=if variant=="PlanetaryRasengan" then .12 else 1
  local angle=animationTime*4.5+i*math.pi*2/3
  p.Size=Vector3.one*radius*.65
  p.Position=position+Vector3.new(math.cos(angle),math.sin(angle)*.55,math.sin(angle))*radius*1.7
 end
 local shuriken=variant=="Rasenshuriken"
 local center=CFrame.new(position)
 state.core.CFrame=center; state.heart.CFrame=center; state.plasma.CFrame=center; state.glow.CFrame=center
 local pulse=1+math.sin(animationTime*17)*.03
 state.core.Size=Vector3.one*radius*1.88*pulse
 state.heart.Size=Vector3.one*radius*.8*(2-pulse)
 state.plasma.Size=Vector3.one*radius*2.05*pulse
 state.glow.Size=Vector3.one*radius*(2.45+upgrade*.35)
 state.glow.Transparency=.9-upgrade*.05
 state.light.Range=math.min(12,radius*4+3); state.light.Brightness=.5+upgrade*.2
 state.size=radius*2
 -- Fibres: short arcs racing over the surface on differently tilted planes.
 for _,current in state.currents do
  local ring,index=current.ring,current.segment
  local rotation=center*CFrame.Angles(ring*1.27+animationTime*.9,ring*2.1+animationTime*.6,ring*.8)
  local spin=(if ring%2==0 then -1 else 1)*animationTime*(if variant=="Odama" then 7 else 10)
  local span=math.pi*1.2
  local angle=spin+(index-1)*span/8
  local nextAngle=angle+span/8*1.05
  local r=radius*(.99+(ring%3)*.04)
  local taper=math.sin(math.pi*(index-.5)/8)
  local p=current.part
  Wind.rod(p,rotation:PointToWorldSpace(Vector3.new(math.cos(angle)*r,math.sin(angle)*r,0)),
   rotation:PointToWorldSpace(Vector3.new(math.cos(nextAngle)*r,math.sin(nextAngle)*r,0)),radius*(.03+.085*taper))
  p.Transparency=.3*(1-taper)
 end
 -- Streams curl outward from the ball. Their plane faces the camera, so the
 -- spiral reads the same way from any side.
 local camera=workspace.CurrentCamera
 local facing=center*(if camera then camera.CFrame.Rotation else CFrame.identity)
 local arms=if state.detailed then 4 else 3
 local lanes=#state.streams/arms
 for index,stream in state.streams do
  local arm=(index-1)//lanes+1
  -- -1 outer, 0 body, 1 inner strand of the same ribbon.
  local lane=if lanes==1 then 0 else (index-1)%lanes-1
  local count=#stream
  local base=arm*math.pi*2/arms+animationTime*(if variant=="Odama" then 4 else 5.5)
  local plane=facing*CFrame.Angles((arm%2-.5)*.5,((arm%3)-1)*.4,0)
  local function width(t: number): number
   return math.sin(math.pi*math.min(1,t*.82+.14))*(1-t*.35)
  end
  local function at(t: number): Vector3
   local angle=base+t*3
   local r=radius*(1.05+1.55*t^1.2)-lane*radius*.23*width(t)
   return (plane:PointToWorldSpace(Vector3.new(math.cos(angle)*r,math.sin(angle)*r,
    math.sin(t*math.pi)*radius*(if arm%2==0 then .45 else -.3)+lane*radius*.05)))
  end
  for i,p in stream do
   local t=(i-.5)/count
   Wind.rod(p,at((i-1)/count),at(i/count),radius*(if lane==0 then .4 elseif lane<0 then .24 else .17)*width(t))
   p.Transparency=if shuriken then 1 else math.clamp((if lane==0 then .12 else .05)+t*t*.75+(1-charge)*.5,0,1)
  end
 end
 -- Speed lines flicking away from the ball.
 local tick=math.floor(animationTime*16)
 for i,p in state.needles do
  local seed=math.abs(math.sin(i*12.9898+tick*78.233)*43758.5453)%1
  local angle=i*2.39996+seed
  local direction=facing:VectorToWorldSpace(Vector3.new(math.cos(angle),math.sin(angle),0))
  local from=radius*(1.7+seed*.8)
  Wind.rod(p,position+direction*from,position+direction*(from+radius*(.6+1.1*seed)),radius*.045)
  p.Transparency=if shuriken then 1 else .3+.5*seed
 end
 if shuriken then
  local root=source:FindFirstChild("HumanoidRootPart")
  local turned=if root and root:IsA("BasePart") then root.CFrame.Rotation else CFrame.identity
  -- Tilted wind-disc remains recognisable from the shoulder camera, with its
  -- normal independent of wrist rotation so all four points remain readable.
  local bladeFrame=center*turned*CFrame.Angles(math.rad(-35),0,0)*CFrame.Angles(0,animationTime*10,0)
  local size=math.clamp(radius/.95,0,1)
  -- The store mesh is 20.72 studs wide at its authored scale. Fit the same 7.3-stud disc.
  local factor=7.3/StoreData.blade.size[1]*size
  state.storeBlade.CFrame=bladeFrame
  state.storeMesh.Scale=Factory.Vector(StoreData.blade.scale)*factor
  state.storeBlade.Transparency=.3
 else
  state.storeBlade.Transparency=1
 end
end
function Visual.Destroy(state: Orb) state.group:Destroy() end
function Visual.Burst(parent: Instance, position: Vector3, variant: string, kind: string, now: number): Burst
 local group=Instance.new("Model"); group.Name=variant..kind; group.Parent=parent
 local radius=if variant=="Odama" then 6 elseif variant=="Rasenshuriken" then 5 else 3.2
 local duration=if kind=="Contact" then .24 elseif kind=="Impact" then .48 else .62
 if kind=="Contact" then radius*=.42 end
 return {group=group,position=position,started=false,at=now,duration=duration,radius=radius,variant=variant}
end
function Visual.UpdateBurst(state: Burst, position: Vector3, _now: number)
 state.position=position
 if state.started then return end
 -- Started on the first update so the caller can still adjust radius and duration.
 state.started=true
 Wind.burst(state.group,function() return state.position end,function() return state.radius end,
  state.at,state.duration,state.variant=="Rasenshuriken")
end
return Visual
