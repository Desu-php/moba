--!strict
-- A pooled view is never used as a target. The combat Model remains the key everywhere.
local Run=game:GetService("RunService")
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Visibility=require(script.Parent.KamuiVisibility)
local CameraRules=require(RS.Shared.Combat.CombatCameraRules)
local Rig=require(RS.Shared.Combat.RigJoints)
local Costume=require(script.Parent.HeroAppearanceTransition)
local Tags=game:GetService("CollectionService")
local Roster=require(script.Parent.RosterCostume)
local Guard=require(script.Parent.GuardCostume)
local Stream=require(script.Parent.NpcMotion)
local Views={appeared=Instance.new("BindableEvent"),mounted=Instance.new("BindableEvent")}
local shown: {[Model]:boolean}=setmetatable({},{__mode="k"}) :: any
type View={rig: Model, root: BasePart, hp: Humanoid, key: string, last: CFrame, from: CFrame, at: number, speed:number, distance:number, wood:boolean, keepUntil:number}
local live: {[Model]: View}={}
local spare: {[string]: {Model}}={}
local pending: {[Model]: boolean}={}
local count=0
local lifespan=require(RS.Shared.Abilities.NarutoDefinitions).Clones.Lifetime
local parent=Instance.new("Folder")
parent.Name="LocalNpcViews"
parent.Parent=workspace
local function recycle(rig:Model,key:string)
 Costume.conceal(rig,0)
 rig.Parent=nil
 if count>=36 then
  -- Replace a spare from a different form so a full pool can still adapt to new casts.
  local largest=spare[key]
  for _,batch in spare do
   if not largest or #batch>#largest then largest=batch end
  end
  if not largest or largest==spare[key] then rig:Destroy();return end
  local evicted=table.remove(largest)
  if evicted then evicted:Destroy();count-=1 end
 end
 for _,item in rig:GetDescendants() do
  if item:IsA("Motor6D") then item.Transform=CFrame.identity
  elseif item:IsA("AnimationConstraint") then item.Transform=CFrame.identity
  elseif item:IsA("Beam") and item.Name=="ChakraChain" then item.Enabled=false
  elseif item:IsA("Trail") then item.Enabled=false; item:Clear()
  elseif item:IsA("ParticleEmitter") then item.Enabled=false; item:Clear()
  elseif item:IsA("Weld") and item.Part1 then
   local base=item.Part1:GetAttribute("CosmeticOffset")
   if typeof(base)=="CFrame" then item.C0=base end
   if item.Part1.Name=="Gunbai" or item.Part1.Name=="Kubikiribocho" then
    item.Part0=rig:FindFirstChild("UpperTorso") :: BasePart
    if item.Part1.Name=="Kubikiribocho" then item.C0=item.Part1:GetAttribute("Rest") :: CFrame end
   end
  elseif item:IsA("BasePart") then item.LocalTransparencyModifier=0 end
 end
 if not spare[key] then spare[key]={} end
 table.insert(spare[key],rig)
 count+=1
end
local function release(m:Model,v:View)
 live[m]=nil
 recycle(v.rig,v.key)
end
local function take(key:string):Model?
 local cached=if spare[key] then table.remove(spare[key]) else nil
 if cached then count-=1 end
 return cached
end
local function prepare(rig:Model)
 rig:SetAttribute("EntityKind","Cosmetic")
 -- Classic clothes require R15 before the view enters Workspace.
 local h=Instance.new("Humanoid")
 h.RigType=Enum.HumanoidRigType.R15
 h.RequiresNeck=false
 h.BreakJointsOnDeath=false
 h.AutomaticScalingEnabled=false
 h.EvaluateStateMachine=false
 h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 h.Parent=rig
end
local function mount(rig:Model,container:Instance)
 rig.Parent=container
 local outfit=rig:FindFirstChild("HeroAppearance")
 if outfit and outfit:GetAttribute("CostumeKey") then Roster.dress(rig,outfit) end
 -- Humanoid can re-enable torso collisions when entering Workspace, even with AI off.
 for _,name in {"UpperTorso","LowerTorso"} do
  local part=rig:FindFirstChild(name)
  if part and part:IsA("BasePart") then part.CanCollide=false end
 end
end
local eyeAttributes: {[string]:{string}}={
 Madara={"MadaraEyeRank","MadaraEye"}, Itachi={"ItachiEye","ItachiMS"},
 Obito={"ObitoEye","ObitoMangekyo","ObitoEyeRank"}, Neji={"NejiEye"},
 Sasuke={"SasukeMode","SasukeEyeRank"}, Guy={"GuyNunchakuBonus"},
}
local function copyEyes(rig:Model,source:Model)
 local names=eyeAttributes[rig:GetAttribute("HeroId") :: string]
 if not names then return end
 for _,name in names do
  local value=source:GetAttribute(name)
  if rig:GetAttribute(name)~=value then rig:SetAttribute(name,value) end
 end
end
local function woodEyes(rig:Model,m:Model)
 local id=m:GetAttribute("SummonOwner")
 local owner=if typeof(id)=="number" then Players:GetPlayerByUserId(id) else nil
 local source=if owner then owner.Character else nil
 copyEyes(rig,if source and source:GetAttribute("HeroId")=="Madara" then source else m)
end
local function template(key:string):Model?
 local skins=RS:FindFirstChild("NpcSkins")
 local guard=Guard.isGuard(key)
 local skin=skins and skins:FindFirstChild(if guard then "BaseShinobi" else key)
 if not skin or not skin:IsA("Model") or not skin.PrimaryPart then return nil end
 if #skin:GetDescendants()~=skin:GetAttribute("PartsReady") then return nil end
 local rig=skin:Clone()
 if guard then Guard.dress(rig,key) end
 return rig
end
function Views.gait(m:Model,stride:number):(number,number)
 local v=live[m]
 if not v then return 0,0 end
 return v.speed,(v.distance/stride)%1
end
-- Lane units keep their own visibility and death clock. Lease from the same
-- bounded pool without firing mounted (HeroMotionController must not pose them).
local bones:{[Model]:{Rig.Entry}}=setmetatable({},{__mode="k"}) :: any
local lane: {[Model]:Model} = {}
function Views.lane(m: Model, key: string, frame: CFrame): Model?
 local current = lane[m]
 if current then return current end
 local cached = take(key)
 local rig = cached or template("BaseShinobi")
 if not rig then return nil end
 if not cached then
  bones[rig] = Rig.Collect(rig)
  prepare(rig)
 end
 rig.Name = key
 rig:PivotTo(frame)
 mount(rig,parent)
 lane[m] = rig
 return rig
end
function Views.returnLane(m: Model)
 local rig = lane[m]
 if not rig then return end
 lane[m] = nil
 recycle(rig,rig.Name)
end
function Views.get(m: Model): Model
 local v=live[m]
 return if v then v.rig else lane[m] or m
end
local function visible(m: Model): boolean
 return Visibility.presentation(m)<1
end
-- Ability helpers may appear before the first combat summon publishes a skin.
-- In that case copy only the skeleton, classic clothes and the current costume.
local leases:{[Model]:{key:string,source:Model}}={}
local function localSkin(source:Model,hero:string):Model?
 local outfit=source:FindFirstChild("HeroAppearance")
 if not outfit or not outfit:IsA("Folder") then return nil end
 local expected=outfit:GetAttribute("AppearanceParts")
 if typeof(expected)=="number" and #outfit:GetChildren()<expected then return nil end
 local descendants=outfit:GetAttribute("AppearanceDescendants")
 if typeof(descendants)=="number" and #outfit:GetDescendants()<descendants then return nil end
 local rig=Instance.new("Model")
 rig:SetAttribute("HeroId",hero)
 Rig.copyBody(source,rig)
 if not rig.PrimaryPart then rig:Destroy();return nil end
 for _,item in source:GetChildren() do
  if item:IsA("Shirt") or item:IsA("Pants") then item:Clone().Parent=rig end
 end
 if hero=="Madara" or outfit:GetAttribute("CostumeKey") then
  -- Reuse the same client dressing path as the replicated NPC templates.
  -- Copying the current mesh children would freeze the eyes and fallback.
  local display=Instance.new("Folder")
  display.Name="HeroAppearance"
  display:SetAttribute("AppearanceVersion",outfit:GetAttribute("AppearanceVersion"))
  display:SetAttribute("AppearanceForm",outfit:GetAttribute("AppearanceForm"))
  display:SetAttribute("CostumeKey",outfit:GetAttribute("CostumeKey"))
  rig:SetAttribute("HeroAppearanceVersion",outfit:GetAttribute("AppearanceVersion"))
  for _,tag in outfit:GetTags() do display:AddTag(tag) end
  display.Parent=rig
 else
  local display=Costume.visualCopy(outfit,rig)
  display.Parent=rig
  if #display:GetChildren()==0 then rig:Destroy();return nil end
 end
 Rig.cosmetic(rig)
 return rig
end
function Views.helper(source:Model,name:string,container:Instance):Model?
 if not source.Parent then return nil end
 local root=source:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") or not visible(source) then return nil end
 -- One-shot helpers can travel into the frame from an off-screen cast.
 local camera=workspace.CurrentCamera
 if camera and (root.Position-camera.Focus.Position).Magnitude>290 and not CameraRules.intersects(CameraRules.view(camera),root.Position,32) then return nil end
 local hero=tostring(source:GetAttribute("HeroId") or "OrangeNinja")
 local form=tostring(source:GetAttribute("HeroVisualForm") or (if hero=="OrangeNinja" then "Normal" else hero))
 local skin=hero.."_"..form
 -- Only preparation helpers are driven by HeroMotionController. Other effects
 -- can share an identical costume because they supply their own joint poses.
 local key=(if name=="RasenganPreparationHelper" then "Preparation_" else "Effect_")..skin
 local rig=take(key)
 local cached=rig~=nil
 if not rig then
  local outfit=source:FindFirstChild("HeroAppearance")
  rig=template(skin)
  if not rig and outfit and outfit:GetAttribute("AppearanceForm")==form then rig=localSkin(source,hero) end
 end
 if not rig then return nil end
 if not cached then
  local entries=Rig.Collect(rig)
  if #entries~=15 then rig:Destroy();return nil end
  bones[rig]=entries
  prepare(rig)
  rig:SetAttribute("RasenganHeld",false)
  rig:SetAttribute("RasenganVisible",false)
 end
 rig.Name=name
 copyEyes(rig,source)
 leases[rig]={key=key,source=source}
 rig:PivotTo(root.CFrame)
 mount(rig,container)
 return rig
end
function Views.joints(rig:Model):{Rig.Entry}
 return bones[rig]
end
function Views.giveBack(rig:Model)
 local lease=leases[rig]
 if not lease then return end
 leases[rig]=nil
 for _,name in {"RasenganHelper","RasenganPhase","RasenganVariant","RasenganStartedAt"} do rig:SetAttribute(name,nil) end
 recycle(rig,lease.key)
end
-- Static silhouettes distort individual parts. Never lease an entire animated rig for them.
-- Weak keys let an old costume go when its source is replaced.
local fragments:{[BasePart]:{BasePart}}=setmetatable({},{__mode="k"}) :: any
local freeFragments=0
local afterimages:{[Folder]:()->boolean}={}
function Views.afterimage(folder:Folder,step:()->boolean)
 afterimages[folder]=step
end
Run.PreRender:Connect(function()
 if not next(afterimages) then return end
 if freeFragments>=180 then
  -- Recount once per frame at capacity, after weak keys may have disappeared.
  freeFragments=0
  for _,batch in fragments do freeFragments+=#batch end
 end
 for folder,step in afterimages do
  if not step() then afterimages[folder]=nil;folder:Destroy() end
 end
end)
function Views.fragment(source:BasePart):BasePart
 local batch=fragments[source]
 local part=if batch then table.remove(batch) else nil
 if part then
  freeFragments-=1
  part.Size=source.Size
  part.Color=source.Color
 else
  part=source:Clone()
  for _,item in part:GetChildren() do
   if not (item:IsA("DataModelMesh") or item:IsA("Decal") or item:IsA("SurfaceAppearance")) then item:Destroy() end
  end
  for _,tag in part:GetTags() do part:RemoveTag(tag) end
  part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.CastShadow=false
  part.LocalTransparencyModifier=0
 end
 return assert(part)
end
function Views.releaseFragment(source:BasePart,part:BasePart)
 if not part.Parent or not source.Parent then return end
 if freeFragments>=180 then return end
 local batch=fragments[source]
 if not batch then batch={};fragments[source]=batch end
 if #batch>=4 then return end
 part.Parent=nil
 table.insert(batch,part)
 freeFragments+=1
end
-- Non-pooled summons keep their actual geometry under the combat model.
-- The same mask also covers late-arriving meshes, trails and silhouettes.
local masked:{[Model]:boolean}={}
local groups={"HeroSummons","ThrownTools","BaseGuards","TrainingBots"}
local function track(item: Instance)
 if not item:IsA("Model") then return end
 local kind=item:GetAttribute("EntityKind")
 if item:GetAttribute("NpcSkin") then
  pending[item]=true
 elseif (kind=="Summon" or kind=="WatchBell") and not visible(item) then
  Costume.conceal(item,1)
  masked[item]=true
  return
 end
 if masked[item] then Costume.conceal(item,0);masked[item]=nil end
end
local function watch(folder: Instance)
 if not table.find(groups,folder.Name) then return end
 folder.ChildAdded:Connect(track)
 for _,m in folder:GetChildren() do track(m) end
end
workspace.ChildAdded:Connect(watch)
Tags:GetInstanceAddedSignal("ObitoPhysicalBody"):Connect(track)
for _,name in groups do
 local group=workspace:FindFirstChild(name)
 if group then watch(group) end
end
local nextScan=0
local lastEye:Vector3?=nil
Run.PreSimulation:Connect(function(dt)
 local now=os.clock()
 local serverNow=workspace:GetServerTimeNow()
 debug.profilebegin("NPC.Views")
 local view=CameraRules.view(workspace.CurrentCamera)
 local eye=if view then view.frame.Position else nil
 local scan=now>=nextScan or (eye and (not lastEye or (eye-lastEye).Magnitude>12))
 if scan then
  lastEye=eye
  nextScan=now+.1
  -- Preparation helpers may outlive their caster's time in sight.
  for rig,lease in leases do
   local alpha=if lease.source.Parent then Visibility.presentation(lease.source) else 1
   if rig:GetAttribute("HeroId")=="Madara" then
    copyEyes(rig,lease.source)
    Costume.conceal(rig,alpha)
   else
    Costume.conceal(rig,if alpha<1 then 0 else 1)
   end
  end
  for _,body in Tags:GetTagged("ObitoPhysicalBody") do
   if body:IsA("Model") and not live[body] then track(body) end
  end
  for model in masked do
   local parentFolder=model.Parent
   if not parentFolder or parentFolder.Parent~=workspace or not table.find(groups,parentFolder.Name) then
    Costume.conceal(model,0);masked[model]=nil
   end
  end
  for _,name in groups do
   local group=workspace:FindFirstChild(name)
   if group then
    for _,m in group:GetChildren() do if m:IsA("Model") and not live[m] then track(m) end end
   end
  end
 end
 local budget=3
 for m in pending do
  if not m.Parent then pending[m]=nil;continue end
  local root=m:FindFirstChild("HumanoidRootPart")
  local hp=m:FindFirstChildOfClass("Humanoid")
  if not root or not root:IsA("BasePart") or not hp then continue end
  -- Prewarm outside the edge. A larger exit margin and a short grace
  -- period avoid rebuilding a group on brief Alt taps.
  local radius=if m:GetAttribute("KuramaActive") then 44 else 24
  if hp.Health<=0 or not CameraRules.intersects(view,root.Position,radius) or not visible(m) then pending[m]=nil;continue end
  local key=tostring(m:GetAttribute("NpcSkin"))
  local previous=live[m]
  if previous and previous.key==key then pending[m]=nil;continue end
  local cached=take(key)
  local rig=cached or template(key)
  if not rig then continue end
  if not cached then prepare(rig) end
  if previous then release(m,previous) end
  local frame=root.CFrame
  local wood=rig:GetAttribute("HeroId")=="Madara"
  if wood then woodEyes(rig,m) else copyEyes(rig,m) end
  rig:PivotTo(frame)
  mount(rig,parent)
  if m:GetAttribute("NativeNarutoClone") and not shown[m] then
   shown[m]=true
   local ends=m:GetAttribute("RasenganExpiresAt")
   if typeof(ends)=="number" and ends-serverNow>lifespan-1 then
    Views.appeared:Fire(frame.Position)
   end
  end
  live[m]={rig=rig,root=root,hp=hp,key=key,last=frame,from=frame,at=now,wood=wood,speed=if previous then previous.speed else 0,distance=if previous then previous.distance else 0,keepUntil=now+.35}
  Views.mounted:Fire(m)
  pending[m]=nil
  budget-=1
  if budget==0 then break end
 end
 for m,v in live do
  if not m.Parent or not v.root.Parent or not v.hp.Parent or v.hp.Health<=0 then release(m,v);continue end
  local alpha=Visibility.presentation(m)
  if alpha>=1 then release(m,v);continue end
  if v.wood then
   Costume.conceal(v.rig,alpha)
   if scan then woodEyes(v.rig,m) end
  end
  if CameraRules.intersects(view,v.root.Position,if m:GetAttribute("KuramaActive") then 60 else 40) then
   v.keepUntil=now+.35
  elseif now>=v.keepUntil then release(m,v);continue end
  if v.wood and m:GetAttribute("NpcSkin")~=v.key then pending[m]=true end
  local step,flags=Stream.sample(m)
  local swing=m:GetAttribute("SummonSwingAt")
  local planted=typeof(swing)=="number" and serverNow<swing+((m:GetAttribute("SummonSwingDuration") or 0) :: number)
  local moving=not planted and (flags==1 or (v.root.Position-v.last.Position).Magnitude>.025 or (now-v.at<.09 and v.root.Anchored and (v.from.Position-v.last.Position).Magnitude>.02))
  if (m:GetAttribute("SummonMoving")==true)~=moving then m:SetAttribute("SummonMoving",moving) end
  local frame=v.root.CFrame
  local body=v.rig.PrimaryPart
  if not body then continue end
  local before=body.Position
  if planted or not v.root.Anchored then v.last=frame;body.CFrame=frame
  elseif frame~=v.last then
   local delta=frame.Position-v.last.Position
   -- Never predict beyond the newest authoritative point or through a teleport.
   v.from=if delta.Magnitude>4 then frame elseif delta.Magnitude>1.6 and step:Dot(delta)>0 and step.Magnitude<delta.Magnitude then frame-step else body.CFrame
   v.last,v.at=frame,now
  end
  if body.CFrame~=frame then body.CFrame=v.from:Lerp(frame,math.min(1,(now-v.at)/.05)) end
  if v.wood then
   local delta=((body.Position-before)*Vector3.new(1,0,1)).Magnitude
   if delta>4 then delta=0 end
   v.distance+=delta
   v.speed+=(delta/math.max(.001,dt)-v.speed)*(1-math.exp(-dt*14))
  end
 end
 debug.profileend()
end)
return Views
