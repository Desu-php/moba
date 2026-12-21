--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.TowerConfig)
local GameMode = require(script.Parent.GameModeService)
local Map = require(Shared.Config.MapConfig)
local Mode = require(Shared.Config.GameModeConfig)
local Appearance = require(script.Parent.TowerAppearance)
local Factory = {}
local styleVersion = 1
local materials = {
    Slate = Enum.Material.Slate, Wood = Enum.Material.Wood, Plaster = Enum.Material.Concrete,
    Metal = Enum.Material.Metal, Neon = Enum.Material.Neon, Fabric = Enum.Material.Fabric,
    SmoothPlastic = Enum.Material.SmoothPlastic,
} :: {[string]: Enum.Material}

local function dress(model: Model, root: BasePart, team: string, tier: number, rise: number)
    if model:GetAttribute("TowerStyleVersion") == styleVersion then return end
    -- An authored map can contain the original tower. Preserve its combat objects and unrelated children.
    for _,child in model:GetChildren() do
        if child:IsA("BasePart") and child:GetAttribute("StructureCosmetic")==true then
            child:Destroy()
        end
    end
    root.Transparency = 1
    local anchor = root.CFrame
    Appearance.describe(team,tier,rise,function(name,color,material,shape,x,y,z,w,h,d,face,pitch,yaw,roll)
        local part: BasePart = if shape=="Wedge" then Instance.new("WedgePart") else Instance.new("Part")
        part.Name = name
        part.Size = Vector3.new(w,h,d)
        part.CFrame = anchor * CFrame.Angles(0,math.rad(face),0) * CFrame.new(x,y,z)
            * CFrame.Angles(math.rad(pitch),0,0) * CFrame.Angles(0,math.rad(yaw),0) * CFrame.Angles(0,0,math.rad(roll))
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = math.min(w,h,d) > .15
        part:SetAttribute("StructureCosmetic",true)
        part.Color = Color3.fromHex(color)
        part.Material = materials[material]
        if shape=="Ball" and part:IsA("Part") then part.Shape = Enum.PartType.Ball end
        part.TopSurface = Enum.SurfaceType.Smooth
        part.BottomSurface = Enum.SurfaceType.Smooth
        if name=="Crystal" then
            model:SetAttribute("CrystalSize",w)
            local light = Instance.new("PointLight")
            light.Color = part.Color
            light.Brightness = .8
            light.Range = 12
            light.Parent = part
        end
        part.Parent = model
    end)
    model:SetAttribute("TowerStyleVersion",styleVersion)
end

local function setAttackStats(model: Model, profile: typeof(Config.Tiers[1]))
    model:SetAttribute("AttackDamage", profile.HeroDamage)
    model:SetAttribute("MinionDamage", profile.MinionDamage)
    model:SetAttribute("AttackInterval", Config.AttackInterval * profile.IntervalMultiplier)
    model:SetAttribute("AttackRange", if GameMode.Layout().id=="SingleLane" then Config.SingleLaneRange else Config.Range)
end

function Factory.Build(map: Folder): Folder
    local existing = map:FindFirstChild("Towers")
    assert(not existing or existing:IsA("Folder"), "Map.Towers must be a Folder")
    local container = existing or Instance.new("Folder"); container.Name = "Towers"; container.Parent = map
    local layout = GameMode.Layout()
    local layouts = layout.towers
    for _, team in Mode.Teams do for _, lane in layout.lanes do for tier = 1, layout.tiers do
        local profile = Config.Tiers[tier]
        local name = team.Id .. "_" .. lane .. (if tier == 1 then "" else "_T" .. tier)
        local previous = container:FindFirstChild(name)
        if previous then
            assert(previous:IsA("Model") and previous:GetAttribute("ManagedTower") == true, "Unknown object occupies tower slot " .. name)
            local root = previous:FindFirstChild("HumanoidRootPart")
            assert(root and root:IsA("BasePart"), "Missing tower combat root: " .. name)
            setAttackStats(previous, profile)
            dress(previous,root,team.Id,tier,profile.Height)
            continue
        end
        local positions = layouts[team.Id] and layouts[team.Id][lane]
        local coordinates = positions and positions[tier]; assert(coordinates, "Tower layout missing: " .. name)
        local model = Instance.new("Model"); model.Name = name
        model:SetAttribute("ManagedTower", true); model:SetAttribute("EntityKind", "Tower"); model:SetAttribute("TeamId", team.Id)
        model:SetAttribute("Lane", lane); model:SetAttribute("IsDestroyed", false); model:SetAttribute("TowerState", "Idle")
        model:SetAttribute("TowerTier", tier); model:SetAttribute("TowerTitle", profile.Name)
        setAttackStats(model, profile)
        local shield=Instance.new("Highlight");shield.Name="ProtectionShield";shield.Adornee=model
        shield.FillColor=Color3.fromRGB(150,190,235);shield.FillTransparency=.87
        shield.OutlineColor=Color3.fromRGB(190,215,250);shield.OutlineTransparency=.35
        shield.DepthMode=Enum.HighlightDepthMode.Occluded;shield.Enabled=tier>1;shield.Parent=model
        local root = Instance.new("Part")
        root.Name = "HumanoidRootPart"; root.Size = Vector3.new(5,6,5)
        root.Position = Map.Origin + Vector3.new(coordinates[1],coordinates[2],coordinates[3])
        root.Anchored = true; root.CanCollide = true; root.CanQuery = true; root.CanTouch = false
        root:SetAttribute("StructureCosmetic",false); root.Parent = model; model.PrimaryPart = root
        dress(model,root,team.Id,tier,profile.Height)
        local humanoid = Instance.new("Humanoid"); humanoid.RequiresNeck = false; humanoid.BreakJointsOnDeath = false
        humanoid.MaxHealth = Config.Health*profile.HealthMultiplier; humanoid.Health = humanoid.MaxHealth; humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        humanoid.Parent = model; model.Parent = container
    end end end
    return container :: Folder
end
return Factory

