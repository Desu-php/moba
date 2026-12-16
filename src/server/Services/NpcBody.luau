--!strict
local Metrics=require(script.Parent.SimulationMetrics)
-- Only a combat body enters Workspace. Costumes are immutable per hero/form.
local RS = game:GetService("ReplicatedStorage")
local Appearance = require(script.Parent.HeroAppearanceService)
local templates = Instance.new("Folder")
templates.Name = "NpcSkins"
templates.Parent = RS
local Body = {}
local function skin(source: Model, hero: string, form: string): string
 local key = hero.."_"..form
 if templates:FindFirstChild(key) then return key end
 debug.profilebegin("NPC.Template")
 local rig = Instance.new("Model")
 rig.Name = key
 local parts: {[BasePart]: BasePart} = {}
 -- Copy individual R15 body parts, never a Character, its scripts or its active costume.
 for _,part in source:GetChildren() do
  if not part:IsA("BasePart") or (part.Name~="HumanoidRootPart" and part.Name~="Head"
   and not part.Name:match("Torso$") and not part.Name:match("Arm$") and not part.Name:match("Hand$")
   and not part.Name:match("Leg$") and not part.Name:match("Foot$")) then continue end
  local limb=part:Clone()
  for _,item in limb:GetDescendants() do
   if not (item:IsA("Attachment") or item:IsA("AnimationConstraint") or item:IsA("Motor6D")
    or item:IsA("DataModelMesh") or item:IsA("SurfaceAppearance")) then item:Destroy() end
  end
  for attr in limb:GetAttributes() do limb:SetAttribute(attr,nil) end
  limb.Transparency=if part.Name=="HumanoidRootPart" then 1 else 0
  limb.Parent=rig
  parts[part]=limb
  if part.Name=="HumanoidRootPart" then rig.PrimaryPart=limb end
 end
 local function remap(a: Attachment?): Attachment?
  if not a then return nil end
  local parent=parts[a.Parent :: BasePart]
  return if parent then parent:FindFirstChild(a.Name) :: Attachment? else a
 end
 for _,j in rig:GetDescendants() do
  if j:IsA("Motor6D") then
   if j.Part0 then j.Part0=parts[j.Part0] or j.Part0 end
   if j.Part1 then j.Part1=parts[j.Part1] or j.Part1 end
   j.Transform=CFrame.identity
  elseif j:IsA("AnimationConstraint") then
   j.Attachment0=remap(j.Attachment0)
   j.Attachment1=remap(j.Attachment1)
   j.Transform=CFrame.identity
  end
 end
 rig:SetAttribute("HeroId",hero)
 rig:SetAttribute("SagePhase",if form=="Sage" then "Active" else "")
 rig:SetAttribute("KcmActive",form=="KCM" or form=="Rikudo")
 rig:SetAttribute("KcmRank",if form=="Rikudo" then 3 else 1)
 rig:SetAttribute("KuramaActive",form=="Kurama")
 if rig:FindFirstChild("UpperTorso") then Appearance.Dress(rig) end
 for _,item in rig:GetDescendants() do
  if item:IsA("BasePart") then
   item.Anchored=item==rig.PrimaryPart
   item.Massless=true
   item.CanCollide=false
   item.CanQuery=false
   item.CanTouch=false
  end
 end
 rig:SetAttribute("PartsReady",#rig:GetDescendants())
 Metrics.created+=1+#rig:GetDescendants()
 rig.Parent=templates
 debug.profileend()
 return key
end
function Body.create(source: Model, form: string?): Model
 local original=source:FindFirstChild("HumanoidRootPart") :: BasePart
 local owner=source:FindFirstChildOfClass("Humanoid") :: Humanoid
 local hero=tostring(source:GetAttribute("HeroId") or "OrangeNinja")
 local outfit=form or tostring(source:GetAttribute("HeroVisualForm") or (if hero=="OrangeNinja" then "Normal" else hero))
 local m=Instance.new("Model")
 for _,name in {"HeroId","TeamId","RoundId","ObitoRealm"} do m:SetAttribute(name,source:GetAttribute(name)) end
 m:SetAttribute("NpcSkin",skin(source,hero,outfit))
 m:SetAttribute("HeroVisualForm",outfit)
 local root=Instance.new("Part")
 root.Name="HumanoidRootPart"
 root.Size=original.Size
 root.CFrame=original.CFrame
 root.Transparency=1
 root.Anchored=true
 root.CanCollide=false
 root.CanTouch=false
 root.CastShadow=false
 root.Parent=m
 m.PrimaryPart=root
 -- Keep body-height queries separate from the movement footprint.
 local hit=root:Clone()
 hit.Name="BodyQuery"
 hit.Size=Vector3.new(math.max(2,original.Size.X),math.max(4.5,owner.HipHeight*2+1),math.max(1,original.Size.Z))
 hit.Anchored=false
 hit.Massless=true
 local weld=Instance.new("WeldConstraint")
 weld.Part0=root
 weld.Part1=hit
 weld.Parent=hit
 hit.Parent=m
 local hp=Instance.new("Humanoid")
 hp.RequiresNeck=false
 hp.BreakJointsOnDeath=false
 hp.AutomaticScalingEnabled=false
 hp.EvaluateStateMachine=false
 hp.AutoRotate=false
 hp.HipHeight=owner.HipHeight
 hp.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 hp.Parent=m
 Metrics.created+=1+#m:GetDescendants()
 return m
end
return Body
