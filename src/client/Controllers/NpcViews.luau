--!strict
-- A pooled view is never used as a target. The combat Model remains the key everywhere.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local Visibility=require(RS.Shared.Combat.EnemyVisibility)
local Stream=require(script.Parent.NpcMotion)
local Views={appeared=Instance.new("BindableEvent")}
local shown: {[Model]:boolean}=setmetatable({},{__mode="k"}) :: any
type View={rig: Model, root: BasePart, hp: Humanoid, key: string, last: CFrame, from: CFrame, at: number}
local live: {[Model]: View}={}
local spare: {[string]: {Model}}={}
local pending: {[Model]: boolean}={}
local count=0
local lifespan=require(RS.Shared.Abilities.NarutoDefinitions).Clones.Lifetime
local parent=Instance.new("Folder")
parent.Name="LocalNpcViews"
parent.Parent=workspace
local function release(m: Model, v: View)
 live[m]=nil
 local rig=v.rig
 rig.Parent=nil
 if count>=36 then rig:Destroy() return end
 for _,item in rig:GetDescendants() do
  if item:IsA("Motor6D") then item.Transform=CFrame.identity
  elseif item:IsA("AnimationConstraint") then item.Transform=CFrame.identity
  elseif item:IsA("Trail") then item.Enabled=false; item:Clear()
  elseif item:IsA("ParticleEmitter") then item.Enabled=false; item:Clear()
  elseif item:IsA("Weld") and item.Part1 then
   local base=item.Part1:GetAttribute("CosmeticOffset")
   if typeof(base)=="CFrame" then item.C0=base end
   if item.Part1.Name=="Kubikiribocho" then
    item.Part0=rig:FindFirstChild("UpperTorso") :: BasePart
    item.C0=item.Part1:GetAttribute("Rest") :: CFrame
   end
  elseif item:IsA("BasePart") then item.LocalTransparencyModifier=0 end
 end
 if not spare[v.key] then spare[v.key]={} end
 table.insert(spare[v.key],rig)
 count+=1
end
function Views.get(m: Model): Model
 local v=live[m]
 return if v then v.rig else m
end
local function visible(m: Model, root: BasePart, limit: number): boolean
 local cam=workspace.CurrentCamera
 if cam and (cam.CFrame.Position-root.Position).Magnitude>limit then return false end
 local viewer=Players.LocalPlayer.Character
 return not Visibility.hidden(viewer,m) and not m:GetAttribute("ZabuzaHidden")
  and (not viewer or viewer:GetAttribute("ObitoRealm")==m:GetAttribute("ObitoRealm"))
end
local function track(item: Instance)
 if item:IsA("Model") and item:GetAttribute("NpcSkin") then pending[item]=true end
end
local function watch(folder: Instance)
 if folder.Name~="HeroSummons" then return end
 folder.ChildAdded:Connect(track)
 for _,m in folder:GetChildren() do track(m) end
end
workspace.ChildAdded:Connect(watch)
local summons=workspace:FindFirstChild("HeroSummons")
if summons then watch(summons) end
local nextScan=0
Run.PreSimulation:Connect(function()
 local now=os.clock()
 debug.profilebegin("NPC.Views")
 if now>=nextScan then
  nextScan=now+.1
  local folder=workspace:FindFirstChild("HeroSummons")
  if folder then
   for _,m in folder:GetChildren() do if m:IsA("Model") and not live[m] then track(m) end end
  end
 end
 local budget=3
 for m in pending do
  if not m.Parent or live[m] then pending[m]=nil continue end
  local root=m:FindFirstChild("HumanoidRootPart")
  local hp=m:FindFirstChildOfClass("Humanoid")
  if not root or not root:IsA("BasePart") or not hp then continue end
  if hp.Health<=0 or not visible(m,root,260) then pending[m]=nil continue end
  local key=tostring(m:GetAttribute("NpcSkin"))
  local skins=RS:FindFirstChild("NpcSkins")
  local skin=skins and skins:FindFirstChild(key)
  if not skin or not skin:IsA("Model") or not skin.PrimaryPart then continue end
  local cached=if spare[key] then table.remove(spare[key]) else nil
  local rig: Model
  if cached then rig=cached; count-=1 else
   if #skin:GetDescendants()~=skin:GetAttribute("PartsReady") then continue end
   rig=skin:Clone()
   rig:SetAttribute("EntityKind","Cosmetic")
   local h=Instance.new("Humanoid")
   -- Classic clothing needs the R15 layout of the skin before the rig enters Workspace.
   h.RigType=Enum.HumanoidRigType.R15
   h.RequiresNeck=false
   h.BreakJointsOnDeath=false
   h.AutomaticScalingEnabled=false
   h.EvaluateStateMachine=false
   h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
   h.Parent=rig
  end
  local frame=root.CFrame
  rig:PivotTo(frame)
  rig.Parent=parent
  if m:GetAttribute("NativeNarutoClone") and not shown[m] then
   shown[m]=true
   local ends=m:GetAttribute("RasenganExpiresAt")
   if typeof(ends)=="number" and ends-workspace:GetServerTimeNow()>lifespan-1 then
    Views.appeared:Fire(frame.Position)
   end
  end
  live[m]={rig=rig,root=root,hp=hp,key=key,last=frame,from=frame,at=now}
  pending[m]=nil
  budget-=1
  if budget==0 then break end
 end
 for m,v in live do
  if not m.Parent or not v.root.Parent or v.hp.Health<=0 or not visible(m,v.root,290) then release(m,v) continue end
  local step,flags=Stream.sample(m)
  local moving=flags==1 or (v.root.Position-v.last.Position).Magnitude>.025 or (now-v.at<.09 and v.root.Anchored and (v.from.Position-v.last.Position).Magnitude>.02)
  if (m:GetAttribute("SummonMoving")==true)~=moving then m:SetAttribute("SummonMoving",moving) end
  local frame=v.root.CFrame
  local body=v.rig.PrimaryPart
  if not body then continue end
  if not v.root.Anchored then v.last=frame body.CFrame=frame continue end
  if frame~=v.last then
   local delta=frame.Position-v.last.Position
   -- Never predict beyond the newest authoritative point or through a teleport.
   v.from=if delta.Magnitude>4 then frame elseif delta.Magnitude>1.6 and step:Dot(delta)>0 and step.Magnitude<delta.Magnitude then frame-step else body.CFrame
   v.last,v.at=frame,now
  end
  if body.CFrame~=frame then body.CFrame=v.from:Lerp(frame,math.min(1,(now-v.at)/.05)) end
 end
 debug.profileend()
end)
return Views
