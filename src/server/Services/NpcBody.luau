--!strict
local Metrics=require(script.Parent.SimulationMetrics)
-- Only a combat body enters Workspace. Costumes are immutable per hero/form.
local RS = game:GetService("ReplicatedStorage")
local Appearance = require(script.Parent.HeroAppearanceService)
local templates = Instance.new("Folder")
templates.Name = "NpcSkins"
templates.Parent = RS
local Rig = require(RS.Shared.Combat.RigJoints)
local Avatar = require(RS.Shared.Config.KuramaAvatarConfig)
local Body = {}
local function publish(rig: Model)
 Rig.cosmetic(rig)
 local size=#rig:GetDescendants()
 rig:SetAttribute("PartsReady",size)
 Metrics.created+=1+size
 rig.Parent=templates
end
local function skin(source: Model, hero: string, form: string, armor: ((Model,number)->())?): string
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
 if armor then armor(rig,2) end
 publish(rig)
 debug.profileend()
 return key
end
-- The wood clone still has one queryable root. Publish one R15 template per
-- form, with no owner-specific eyes or ability state on the cached template.
function Body.wood(source: Model, model: Model, armor: ((Model,number)->())?)
 model:SetAttribute("NpcSkin",skin(source,"Madara",if armor then "WoodArmor" else "Wood",armor))
 -- Snapshot for clients that see the clone before the owner streams in.
 model:SetAttribute("MadaraEye",source:GetAttribute("MadaraEye"))
 model:SetAttribute("MadaraEyeRank",source:GetAttribute("MadaraEyeRank"))
end
-- Kamui retains its own stationary hitbox and damage forwarding. Share only
-- the R15 visual template and the appearance at entry with its local view.
function Body.phase(source: Model, model: Model)
 model:SetAttribute("NpcSkin",skin(source,"Obito","Obito",nil))
 for _,key in {"ObitoEye","ObitoMangekyo","ObitoEyeRank"} do
  model:SetAttribute(key,source:GetAttribute(key))
 end
end
-- Both maps share one bare R15 template for lane units and guards.
local function publishBase(source: Model): boolean
 local h=source:FindFirstChildOfClass("Humanoid")
 if not h or h.RigType~=Enum.HumanoidRigType.R15 or h.Health<=0 then return false end
 local rig=Instance.new("Model")
 rig.Name="BaseShinobi"
 Rig.copyBody(source,rig)
 if not rig.PrimaryPart or #Rig.Collect(rig)~=15 then rig:Destroy();return false end
 for _,part in rig:GetChildren() do
  if part:IsA("BasePart") then
   part.Transparency=if part==rig.PrimaryPart then 1 else 0
   part.Material=Enum.Material.SmoothPlastic
   part.Color=Color3.fromRGB(42,43,48)
   -- Do not inherit the first player's clothing, tints or facial texture.
   if part:IsA("MeshPart") then part.TextureID="" end
   for _,child in part:GetChildren() do
    if child:IsA("SurfaceAppearance") then child:Destroy() end
   end
  end
 end
 publish(rig)
 return true
end
local nextTemplate = 0
function Body.ensureBase(now: number)
 if now < nextTemplate then return end
 nextTemplate = now + .5
 for _,player in game:GetService("Players"):GetPlayers() do
  local source = player.Character
  if source and publishBase(source) then nextTemplate = math.huge; return end
 end
end
function Body.combat(frame: CFrame,size: Vector3,hip: number): Model
 local m=Instance.new("Model")
 local root=Instance.new("Part")
 root.Name="HumanoidRootPart"
 root.Size=size
 root.CFrame=frame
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
 hit.Size=Vector3.new(math.max(2,size.X),math.max(4.5,hip*2+1),math.max(1,size.Z))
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
 hp.HipHeight=hip
 hp.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 hp.Parent=m
 Metrics.created+=1+#m:GetDescendants()
 return m
end
function Body.create(source: Model, form: string?): Model
 local original=source:FindFirstChild("HumanoidRootPart") :: BasePart
 local owner=source:FindFirstChildOfClass("Humanoid") :: Humanoid
 local hero=tostring(source:GetAttribute("HeroId") or "OrangeNinja")
 local outfit=form or tostring(source:GetAttribute("HeroVisualForm") or (if hero=="OrangeNinja" then "Normal" else hero))
 local m=Body.combat(original.CFrame,original.Size,owner.HipHeight)
 if outfit=="Kurama" then
  m:SetAttribute("CombatBodyRadius",Avatar.BodyRadius)
  local body=m:FindFirstChild("BodyQuery") :: BasePart
  body.Size=Vector3.new(Avatar.BodySize.X,Avatar.BodySize.Y,Avatar.BodySize.Z)
 end
 for _,name in {"HeroId","TeamId","RoundId","ObitoRealm"} do m:SetAttribute(name,source:GetAttribute(name)) end
 if hero=="Itachi" then
  m:SetAttribute("ItachiEye",source:GetAttribute("ItachiEye"))
  m:SetAttribute("ItachiMS",source:GetAttribute("ItachiMS"))
 end
 m:SetAttribute("NpcSkin",skin(source,hero,outfit,nil))
 m:SetAttribute("HeroVisualForm",outfit)
 return m
end
function Body.heroSkin(source:Model,hero:string):string
 return skin(source,hero,hero,nil)
end
return Body
