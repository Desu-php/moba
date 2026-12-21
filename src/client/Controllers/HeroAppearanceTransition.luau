--!strict
-- One visibility mask for the original R15 body, locally mounted gear and
-- techniques. Replacing a costume must not reveal a hidden player.
local Tags=game:GetService("CollectionService")
local Players=game:GetService("Players")
local Controller={}
local started=false
-- Only models with an active mask are tracked. Preserve independent local
-- modifiers (phase, tail fade, mesh fallback) and never change replicated alpha.
type Surface = BasePart | Decal
type Effect = ParticleEmitter | Beam | Trail | Light | Highlight | BillboardGui | Fire | Smoke | Sparkles
type Muted = {connection:RBXScriptConnection?,restore:boolean}
type Mask = {
 alpha:number, parts:{[Surface]:number}, effects:{[Effect]:Muted},
 added:RBXScriptConnection?, removing:RBXScriptConnection?, outline:Highlight?,
}
local masks:{[Model]:Mask}={}
local layers:{[Surface]:Mask}={}

function Controller.localFade(part:Surface,base:number)
 local mask=layers[part]
 if mask then mask.parts[part]=base end
 part.LocalTransparencyModifier=if mask then math.max(base,mask.alpha) else base
end

local function unmask(mask:Mask,item:Instance)
 if item:IsA("BasePart") or item:IsA("Decal") then
  local base=mask.parts[item]
  if base~=nil then
   layers[item]=nil
   mask.parts[item]=nil
   item.LocalTransparencyModifier=base
  end
 elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Light")
  or item:IsA("Highlight") or item:IsA("BillboardGui") or item:IsA("Fire") or item:IsA("Smoke") or item:IsA("Sparkles") then
  local muted=mask.effects[item]
  if muted then
   if muted.connection then muted.connection:Disconnect() end
   mask.effects[item]=nil
   if muted.restore then item.Enabled=true end
  end
 end
end

local function applyMask(mask:Mask,item:Instance)
 if item:IsA("BasePart") or item:IsA("Decal") then
  if mask.parts[item]~=nil then return end
  -- Backups mirror the matching limb, including changes to its modifier.
  if item.Name:sub(1,6)=="Backup" and item:GetAttribute("HeroCosmetic") then return end
  layers[item]=mask
  Controller.localFade(item,item.LocalTransparencyModifier)
 elseif mask.alpha==1 and (item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Light")
  or item:IsA("Highlight") or item:IsA("BillboardGui") or item:IsA("Fire") or item:IsA("Smoke") or item:IsA("Sparkles")) then
  if mask.effects[item] then return end
  if item:IsA("ParticleEmitter") then item:Clear() elseif item:IsA("Trail") then item:Clear() end
  local muted:Muted={restore=item.Enabled,connection=nil}
  mask.effects[item]=muted
  item.Enabled=false
  muted.connection=item:GetPropertyChangedSignal("Enabled"):Connect(function()
   if mask.effects[item] and item.Enabled then
    muted.restore=true
    item.Enabled=false
   end
  end)
 end
end

function Controller.conceal(model:Model,transparency:number)
 local old=masks[model]
 if old then
  if old.alpha==transparency then return end
  if old.added then old.added:Disconnect() end
  if old.removing then old.removing:Disconnect() end
  if old.outline then old.outline:Destroy() end
  for part in old.parts do unmask(old,part) end
  for effect in old.effects do unmask(old,effect) end
  masks[model]=nil
 end
 if transparency==0 then return end
 local mask:Mask={alpha=transparency,parts={},effects={},added=nil,removing=nil,outline=nil}
 masks[model]=mask
 if transparency<1 then
  local outline=Instance.new("Highlight")
  outline.Name="StealthSilhouette"
  outline.DepthMode=Enum.HighlightDepthMode.Occluded
  outline.Adornee=model
  outline.FillColor=Color3.fromRGB(72,164,201)
  outline.FillTransparency=.89
  outline.OutlineColor=Color3.fromRGB(143,232,247)
  outline.OutlineTransparency=.34
  outline.Archivable=false
  outline.Parent=model
  mask.outline=outline
 end
 for _,item in model:GetDescendants() do applyMask(mask,item) end
 mask.added=model.DescendantAdded:Connect(function(item) applyMask(mask,item) end)
 mask.removing=model.DescendantRemoving:Connect(function(item) unmask(mask,item) end)
end

function Controller.visualCopy(source:Folder,model:Model):Folder
 local copy=Instance.new("Folder");copy.Name="HeroAppearance"
 copy:SetAttribute("AppearanceVersion",source:GetAttribute("AppearanceVersion"))
 copy:SetAttribute("AppearanceForm",source:GetAttribute("AppearanceForm"))
 for _,original in source:GetChildren() do
  if not original:IsA("BasePart") then continue end
  local bodyName=original:GetAttribute("CosmeticBody");local offset=original:GetAttribute("CosmeticOffset")
  local body=if typeof(bodyName)=="string" then model:FindFirstChild(bodyName) else nil
  if not body or not body:IsA("BasePart") or typeof(offset)~="CFrame" then continue end
  local part=original:Clone()
  for _,child in part:GetDescendants() do
   if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then child:Destroy() end
  end
  local target=original:GetAttribute("AppearanceTransparency")
  if typeof(target)=="number" then part.Transparency=target end
  part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.Massless=true;part.Anchored=false
  part.LocalTransparencyModifier=0;part.CFrame=body.CFrame*offset;part.Parent=copy
  local weld=Instance.new("Weld");weld.Name="FormVisualWeld";weld.Part0=body;weld.Part1=part;weld.C0=offset;weld.Parent=part
 end
 return copy
end

-- Keep the phase visible to its owner even when the detailed costume arrives
-- after activation. Enemy masks compose with this local effect via localFade.
local function phase(model:Model,folder:Folder)
 local active=false
 local function apply(item:Instance)
  if item:IsA("BasePart") and item.Name~="HumanoidRootPart" then
   Controller.localFade(item,if active then .42 else 0)
  end
 end
 local function refresh()
  local on=model:GetAttribute("ObitoPhase")==true and model==Players.LocalPlayer.Character
  if on==active then return end
  active=on
  for _,item in model:GetChildren() do apply(item) end
  for _,item in folder:GetChildren() do apply(item) end
 end
 local changed=model:GetAttributeChangedSignal("ObitoPhase"):Connect(refresh)
 local body=model.ChildAdded:Connect(function(item) if active then apply(item) end end)
 local added=folder.ChildAdded:Connect(function(item) if active then apply(item) end end)
 folder.Destroying:Once(function()
  changed:Disconnect()
  body:Disconnect()
  added:Disconnect()
  if active then
   active=false
   for _,item in model:GetChildren() do apply(item) end
  end
 end)
 refresh()
end

local bound:{[Instance]:boolean}=setmetatable({},{__mode="k"}) :: any
local function bind(folder:Instance)
 if bound[folder] or not folder:IsA("Folder") or not folder:IsDescendantOf(workspace) then return end
 local model=folder.Parent
 if not model or not model:IsA("Model") or model:GetAttribute("EntityKind")=="Cosmetic" then return end
 bound[folder]=true
 local key=folder:GetAttribute("CostumeKey")
 if key=="Itachi" then require(script.Parent.ItachiBody)(model,folder)
 elseif key=="Sasuke" then
  require(script.Parent.SasukeAvatar).bind(model,folder,function(part,alpha) Controller.localFade(part,alpha) end)
 elseif key=="Obito" then phase(model,folder) end
end

function Controller.Start()
 if started then return end
 started=true
 Tags:GetInstanceAddedSignal("RosterR15Costume"):Connect(bind)
 for _,folder in Tags:GetTagged("RosterR15Costume") do bind(folder) end
end
return Controller
