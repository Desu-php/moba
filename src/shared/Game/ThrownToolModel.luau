--!strict
local Art = {}
local steel = Color3.fromRGB(169,191,203)
local edge = Color3.fromRGB(225,237,235)
local wrap = Color3.fromRGB(70,64,60)

function Art.make(id: string): Model
 local model = Instance.new("Model")
 model.Name = id
 local function piece(name: string, size: Vector3, pose: CFrame, color: Color3, wedge: boolean?)
  local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
  part.Name = name
  part.Anchored = true
  part.CanQuery = false
  part.CanTouch = false
  part.CanCollide = false
  part.CastShadow = false
  part.Material = Enum.Material.Metal
  part.Color = color
  part.Size = size
  part.CFrame = pose
  part.Parent = model
  return part
 end
 if id=="ThrowShuriken" then
  for i=0,3 do
   local angle = CFrame.Angles(0,i*math.pi/2,0)
   piece("Blade",Vector3.new(.13,.44,.92),angle*CFrame.new(.16,0,-.56)*CFrame.Angles(0,0,math.pi/2),if i%2==0 then edge else steel,true)
   piece("Hub",Vector3.new(.49,.12,.16),angle*CFrame.new(0,0,-.22),steel)
  end
 elseif id=="ThrowSenbon" then
  piece("Needle",Vector3.new(.08,.08,1.9),CFrame.identity,edge)
  piece("Thread",Vector3.new(.13,.14,.34),CFrame.new(0,0,.75),Color3.fromRGB(100,166,162))
 else
  for _,side in {-1,1} do
   piece("Blade",Vector3.new(.15,.27,1.12),CFrame.new(side*.13,0,-.4)*CFrame.Angles(0,0,side*math.pi/2),if side==1 then edge else steel,true)
  end
  piece("Grip",Vector3.new(.19,.19,.63),CFrame.new(0,0,.42),wrap)
  for i=0,7 do
   local angle = i*math.pi/4
   piece("Ring",Vector3.new(.17,.1,.08),CFrame.new(.19*math.sin(angle),0,.93+.19*math.cos(angle))*CFrame.Angles(0,angle,0),steel)
  end
  if id=="ThrowTag" then
   local paper = CFrame.new(.31,0,.54)*CFrame.Angles(0,-.48,0)
   piece("Seal",Vector3.new(.44,.08,.78),paper,Color3.fromRGB(243,207,150))
   for i=-1,1 do piece("Ink",Vector3.new(.25,.035,.072),paper*CFrame.new(0,.055,i*.19),Color3.fromRGB(144,42,36)) end
  end
 end
 model.WorldPivot=CFrame.identity
 return model
end
return Art
