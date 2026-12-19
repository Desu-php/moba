--!strict
-- Presentation only: keep a loaded costume while its successor is replicated/preloaded.
local Content=game:GetService("ContentProvider")
local Run=game:GetService("RunService")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Controller={}
type State={model:Model,source:Folder?,shown:Folder?,generation:number,connection:RBXScriptConnection?}
local states:{[Model]:State}={}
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


local function hide(folder:Instance)
 for _,part in folder:GetDescendants() do if part:IsA("BasePart") then part.Transparency=1 end end
end
local function alpha(folder:Folder,value:number)
 for _,part in folder:GetChildren() do
  if part:IsA("BasePart") then
   local model=folder.Parent
   if model and model:GetAttribute("HeroId")=="Sasuke" and ((model:GetAttribute("SusanooForm") or 0) :: number)>=3 and part:GetAttribute("SusanooChakra")~=true then part.Transparency=1;continue end
   local original=part:GetAttribute("TransitionTransparency")
   part.Transparency=(if typeof(original)=="number" then original else 0)+(1-(if typeof(original)=="number" then original else 0))*value
  end
 end
end
local function visualCopy(source:Folder,model:Model):Folder
 local copy=Instance.new("Folder");copy.Name="DisplayedHeroAppearance"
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
  part.Transparency=if typeof(target)=="number" then target else 0
  part:SetAttribute("TransitionTransparency",part.Transparency)
  part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.Massless=true;part.Anchored=false
  part.LocalTransparencyModifier=0;part.CFrame=body.CFrame*offset;part.Parent=copy
  local weld=Instance.new("Weld");weld.Name="FormVisualWeld";weld.Part0=body;weld.Part1=part;weld.C0=offset;weld.Parent=part
 end
 return copy
end
Controller.visualCopy=visualCopy
local function stage(state:State,folder:Folder)
 if state.source==folder then return end
 if folder:GetAttribute("AppearanceForm")=="Itachi" or state.model:GetAttribute("HeroId")=="Itachi" then
  require(script.Parent.ItachiBody)(state.model,folder)
 end
 if folder:GetAttribute("AppearanceForm")=="Itachi" or state.model:GetAttribute("HeroId")=="Itachi" or folder:GetAttribute("AppearanceForm")=="Neji" or state.model:GetAttribute("HeroId")=="Zabuza" or state.model:GetAttribute("HeroId")=="Neji" or folder:GetAttribute("AppearanceForm")=="Guy" or state.model:GetAttribute("HeroId")=="Guy" or folder:GetAttribute("AppearanceForm")=="Madara" or state.model:GetAttribute("HeroId")=="Madara" or state.model:GetAttribute("HeroId")=="Obito" or folder:GetAttribute("AppearanceForm")=="Kakashi" or state.model:GetAttribute("HeroId")=="Kakashi" then
  state.generation+=1;state.source=folder
  if state.shown then state.shown:Destroy();state.shown=nil end
  return
 end
 state.source=folder;state.generation+=1
 local generation=state.generation
 hide(folder)
 if state.shown then alpha(state.shown,0) end
 task.spawn(function()
  local function current():boolean return state.model.Parent~=nil and state.generation==generation and folder.Parent==state.model end
  -- Attribute/descendant replication is not atomic, even when the server builds off-tree.
  while current() do
   local expected=folder:GetAttribute("AppearanceParts")
   local descendants=folder:GetAttribute("AppearanceDescendants")
   if typeof(expected)=="number" and #folder:GetChildren()>=expected and typeof(descendants)=="number" and #folder:GetDescendants()>=descendants then break end
   Run.Heartbeat:Wait()
  end
  if not current() then return end
  local copy=visualCopy(folder,state.model)
  if not state.shown then
   -- First spawn has no previous costume; show it while warming its textures.
   copy.Parent=state.model;state.shown=copy
   pcall(function() Content:PreloadAsync({copy}) end)
   return
  end
  local fetched=true
  local ready=true
  if folder:GetAttribute("AppearanceForm")=="Sasuke" then
   -- Sasuke has a procedural face. A slow optional mesh must not hold an entire
   -- mode transition (or mode exit) behind an obsolete costume for many seconds.
   task.spawn(function() pcall(function() Content:PreloadAsync({copy}) end) end)
  else
   ready=pcall(function() Content:PreloadAsync({copy},function(_id,status)
    if status~=Enum.AssetFetchStatus.Success then fetched=false end
   end) end)
  end
  if not current() or not ready or not fetched then copy:Destroy();return end
  local previous=state.shown
  alpha(copy,1);copy.Parent=state.model
  local at=os.clock()
  while current() do
   local t=math.clamp((os.clock()-at)/.55,0,1)
   -- Keep the old face fully opaque until the new face is opaque.
   local incoming=math.clamp(t/.6,0,1);incoming=incoming*incoming*(3-2*incoming)
   local outgoing=math.clamp((t-.6)/.4,0,1);outgoing=outgoing*outgoing*(3-2*outgoing)
   alpha(copy,1-incoming);if previous then alpha(previous,outgoing) end
   if t>=1 then break end
   Run.RenderStepped:Wait()
  end
  if not current() then copy:Destroy();if previous and previous.Parent then alpha(previous,0) end;return end
  if previous then previous:Destroy() end
  state.shown=copy;alpha(copy,0)
 end)
end
local function bind(model:Model)
 if model:GetAttribute("EntityKind")=="Cosmetic" and model:GetAttribute("HeroId")~="Itachi" then return end
 -- Shadow clones keep their spawn costume for their entire lifetime.
 if model:GetAttribute("NativeNarutoClone")==true or states[model] then return end
 local state:State={model=model,source=nil,shown=nil,generation=0,connection=nil};states[model]=state
 state.connection=model.DescendantAdded:Connect(function(item)
  local parent=item.Parent
  if parent and model:GetAttribute("HeroId")~="Itachi" and parent:GetAttribute("AppearanceForm")~="Itachi" and model:GetAttribute("HeroId")~="Zabuza" and parent:GetAttribute("AppearanceForm")~="Zabuza" and model:GetAttribute("HeroId")~="Neji" and parent:GetAttribute("AppearanceForm")~="Neji" and model:GetAttribute("HeroId")~="Guy" and parent:GetAttribute("AppearanceForm")~="Guy" and model:GetAttribute("HeroId")~="Madara" and parent:GetAttribute("AppearanceForm")~="Madara" and model:GetAttribute("HeroId")~="Obito" and parent:GetAttribute("AppearanceForm")~="Obito" and model:GetAttribute("HeroId")~="Kakashi" and parent:GetAttribute("AppearanceForm")~="Kakashi" and (parent.Name=="HeroAppearance" or parent.Name=="PreviousHeroAppearance") and item:IsA("BasePart") then item.Transparency=1 end
  if item:IsA("Folder") and item.Parent==model and item.Name=="HeroAppearance" then stage(state,item) end
 end)
 for _,child in model:GetChildren() do
  if child.Name=="PreviousHeroAppearance" then hide(child) end
  if child:IsA("Folder") and child.Name=="HeroAppearance" then stage(state,child) end
 end
 model.Destroying:Once(function()
  state.generation+=1;if state.connection then state.connection:Disconnect() end
  if state.shown then state.shown:Destroy() end;states[model]=nil
 end)
end
function Controller.Start()
 if started then return end;started=true
 task.spawn(function()
  local cache=Instance.new("Folder");local factory=require(Shared.CreatorVisualFactory)
  local data=require(Shared.Config.SasukeVisualData)
  for _,specs in {data.appearance,data.susanoo} do for _,spec in specs do factory.Part(spec :: any).Parent=cache end end
  pcall(function() Content:PreloadAsync({cache}) end);cache:Destroy()
 end)
 -- Warm every form's mesh/face IDs before the first transformation when possible.
 task.spawn(function()
  local cache=Instance.new("Folder")
  local factory=require(Shared.CreatorVisualFactory)
  local data=require(Shared.Config.CreatorVisualData)
  local forms=require(Shared.Config.NarutoFormVisualData)
  -- Typed Instances ensure mesh IDs are fetched as meshes, not as generic images.
  local function add(specs:any) for _,s in specs do factory.Part(s).Parent=cache end end
  add(data.appearance);for _,specs in forms do add(specs) end
  for _,id in {"rbxassetid://9477576334","rbxassetid://9449064416"} do
   local part=Instance.new("Part");part.Parent=cache;local decal=Instance.new("Decal");decal.Texture=id;decal.Parent=part
  end
  pcall(function() Content:PreloadAsync({cache}) end);cache:Destroy()
 end)
 workspace.DescendantAdded:Connect(function(item)
  if item:IsA("Folder") and item.Name=="HeroAppearance" and item.Parent and item.Parent:IsA("Model") then bind(item.Parent) end
 end)
 for _,item in workspace:GetDescendants() do
  if item:IsA("Folder") and item.Name=="HeroAppearance" and item.Parent and item.Parent:IsA("Model") then bind(item.Parent) end
 end
end
return Controller
