--!strict
-- Keep the R15 skeleton and its animations even if avatar mesh downloads fail.
-- The face and cloak skirt already have complete local geometry.
local Content=game:GetService("ContentProvider")
local Flash=require(script.Parent.SharinganFlash)
local bodyNames={UpperTorso=true,LowerTorso=true} :: {[string]:boolean}
for _,side in {"Left","Right"} do
 for _,part in {"UpperArm","LowerArm","Hand","LowerLeg","Foot"} do
  bodyNames[side..part]=true
 end
end

local function cover(body:MeshPart,folder:Folder)
 local part=Instance.new("Part")
 part.Name="Backup"..body.Name
 part:SetAttribute("HeroCosmetic",true)
 part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.Massless=true
 part.CastShadow=false;part.Material=Enum.Material.SmoothPlastic
 part.CFrame=body.CFrame
 local weld=Instance.new("WeldConstraint")
 weld.Part0=body;weld.Part1=part;weld.Parent=part
 local function sync()
  part.Size=body.Size
  part.Color=body.Color
  part.Transparency=body.Transparency
  part.LocalTransparencyModifier=body.LocalTransparencyModifier
 end
 local connections={}
 for _,key in {"Size","Color","Transparency","LocalTransparencyModifier"} do
  table.insert(connections,body:GetPropertyChangedSignal(key):Connect(sync))
 end
 part.Destroying:Once(function()
  for _,connection in connections do connection:Disconnect() end
 end)
 sync()
 part.Parent=folder
 return part
end

local function watch(body:MeshPart,folder:Folder):()->()
 local backup:Part?=nil
 local signal:RBXScriptConnection?=nil
 local function refresh()
  local mesh=body.MeshId
  if mesh~="" and Content:GetAssetFetchStatus(mesh)==Enum.AssetFetchStatus.Success then
   if backup then backup:Destroy();backup=nil end
  elseif not backup and body.Parent and folder.Parent then
   backup=cover(body,folder)
  end
 end
 local function track()
  if signal then signal:Disconnect();signal=nil end
  if body.MeshId~="" then signal=Content:GetAssetFetchStatusChangedSignal(body.MeshId):Connect(refresh) end
  refresh()
 end
 local change=body:GetPropertyChangedSignal("MeshId"):Connect(track)
 track()
 return function()
  change:Disconnect()
  if signal then signal:Disconnect() end
  if backup then backup:Destroy() end
 end
end

return function(model:Model,folder:Folder)
 local watchers:{[Instance]:()->()}={}
 local function add(child:Instance)
  if child:IsA("MeshPart") and bodyNames[child.Name] and not watchers[child] then
   watchers[child]=watch(child,folder)
  end
 end
 local function remove(child:Instance)
  if watchers[child] then watchers[child]();watchers[child]=nil end
 end
 local function eyes()
  local on=model:GetAttribute("ItachiEye")==true and not model:GetAttribute("KakashiConcealed")
   and not model:GetAttribute("ItachiHidden") and not model:GetAttribute("KakashiDimension")
  for _,item in folder:GetChildren() do
   if not item:IsA("BasePart") or (item.Name~="Face" and item.Name~="Iris") then continue end
   if on then Flash(item,.55) else
    local glow=item:FindFirstChild("SharinganFlash")
    if glow then glow:Destroy() end
   end
  end
 end
 local connections={
  model.ChildAdded:Connect(add),model.ChildRemoved:Connect(remove),
  folder:GetAttributeChangedSignal("RosterVariant"):Connect(eyes),
  model:GetAttributeChangedSignal("KakashiConcealed"):Connect(function()
   if model:GetAttribute("KakashiConcealed") then eyes() end
  end),
 }
 for _,child in model:GetChildren() do add(child) end
 folder.Destroying:Once(function()
  for _,conn in connections do conn:Disconnect() end
  for _,stop in watchers do stop() end
  table.clear(watchers)
 end)
end
