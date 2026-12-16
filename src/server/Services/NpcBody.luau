--!strict
local Metrics=require(script.Parent.SimulationMetrics)
-- Only a combat body enters Workspace. Costumes are immutable per hero/form.
local RS = game:GetService("ReplicatedStorage")
local Appearance = require(script.Parent.HeroAppearanceService)
local templates = Instance.new("Folder")
templates.Name = "NpcSkins"
templates.Parent = RS
local Rig = require(RS.Shared.Combat.RigJoints)
local Body = {}
local function publish(rig: Model)
 Rig.cosmetic(rig)
 local size=#rig:GetDescendants()
 rig:SetAttribute("PartsReady",size)
 Metrics.created+=1+size
 rig.Parent=templates
end
-- Keep the original queryable wood root. The store rig and optional armor are visual only.
function Body.wood(model: Model, armor: ((Model,number)->())?)
 local key=if armor then "Madara_WoodArmor" else "Madara_Wood"
 if not templates:FindFirstChild(key) then
  local rig=Instance.new("Model")
  rig.Name=key
  local root=Instance.new("Part")
  root.Name="HumanoidRootPart"
  root.Size=Vector3.new(2,2,1)
  root.Transparency=1
  root.Parent=rig
  rig.PrimaryPart=root
  rig:SetAttribute("HeroId","Madara")
  Appearance.Dress(rig)
  if armor then armor(rig,2) end
  publish(rig)
 end
 model:SetAttribute("NpcSkin",key)
end
local function skin(source: Model, hero: string, form: string): string
 local key = hero.."_"..form
 if templates:FindFirstChild(key) then return key end
 debug.profilebegin("NPC.Template")
 local rig = Instance.new("Model")
 rig.Name = key
 Rig.copyBody(source,rig)
 for _,part in rig:GetChildren() do
  if part:IsA("BasePart") then part.Transparency=if part==rig.PrimaryPart then 1 else 0 end
 end
 rig:SetAttribute("HeroId",hero)
 rig:SetAttribute("SagePhase",if form=="Sage" then "Active" else "")
 rig:SetAttribute("KcmActive",form=="KCM" or form=="Rikudo")
 rig:SetAttribute("KcmRank",if form=="Rikudo" then 3 else 1)
 rig:SetAttribute("KuramaActive",form=="Kurama")
 if rig:FindFirstChild("UpperTorso") then Appearance.Dress(rig) end
 publish(rig)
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
