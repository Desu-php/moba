--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local Physics = game:GetService("PhysicsService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.MinionConfig)
local Factory = {}
local registered = false
function Factory.Create(kind: string, teamId: string, color: Color3, position: Vector3, stats: Config.Stats): Model
	if not registered then
		if not Physics:IsCollisionGroupRegistered("SurvivalMinions") then Physics:RegisterCollisionGroup("SurvivalMinions") end
		Physics:CollisionGroupSetCollidable("SurvivalMinions", "SurvivalMinions", true)
		registered = true
	end
	local model = Instance.new("Model"); model.Name = teamId .. kind
	model:SetAttribute("TeamId", teamId); model:SetAttribute("EntityKind", "Minion"); model:SetAttribute("MinionType", kind)
	local function part(name: string, size: Vector3, offset: Vector3, visible: boolean): Part
		local item = Instance.new("Part"); item.Name = name; item.Size = size; item.Position = position + offset
		item.Color = color; item.Material = Enum.Material.SmoothPlastic
		item.TopSurface = Enum.SurfaceType.Smooth; item.BottomSurface = Enum.SurfaceType.Smooth
		item.CollisionGroup = "SurvivalMinions"; item.CanCollide = name == "Torso"; item.CanTouch = false
		item.Transparency = if visible then 0 else 1; item.Parent = model
		return item
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, false)
	local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.zero, true)
	local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), true)
	head.Color = if kind == "Ranged" then Color3.fromRGB(255, 217, 105) else color:Lerp(Color3.new(1, 1, 1), 0.3)
	local function joint(name: string, parent: BasePart, child: BasePart, offset: Vector3): Motor6D
		local motor = Instance.new("Motor6D"); motor.Name = name; motor.Part0 = parent; motor.Part1 = child
		motor.C0 = CFrame.new(offset); motor.Parent = parent
		return motor
	end
	joint("RootJoint", root, torso, Vector3.zero); joint("Neck", torso, head, Vector3.new(0, 1.5, 0))
	-- Rotation-independent body clearance; limbs/cosmetics do not snag each other.
	local body=part("CrowdBody",Vector3.new(4.5,Config.BodyDiameter,Config.BodyDiameter),Vector3.zero,false)
	body.Shape=Enum.PartType.Cylinder;body.CFrame=root.CFrame*CFrame.Angles(0,0,math.pi/2)
	body.CanCollide=true;body.CanQuery=false;body.Massless=true
	body.CustomPhysicalProperties=PhysicalProperties.new(.7,0,0,100,100)
	local bodyWeld=Instance.new("WeldConstraint");bodyWeld.Part0=root;bodyWeld.Part1=body;bodyWeld.Parent=body
	for _, side in { -1, 1 } do
		local label = if side == -1 then "Left" else "Right"
		local arm = part(label .. " Arm", Vector3.new(1, 2, 1), Vector3.new(side * 1.5, 0, 0), true)
		local leg = part(label .. " Leg", Vector3.new(1, 2, 1), Vector3.new(side * 0.5, -2, 0), true)
		-- Rotate around shoulders/hips while preserving all original part positions and sizes.
		local shoulder = joint(label .. " Shoulder", torso, arm, Vector3.new(side * 1.5, .75, 0))
		shoulder.C1 = CFrame.new(0, .75, 0)
		local hip = joint(label .. " Hip", torso, leg, Vector3.new(side * 0.5, -1, 0))
		hip.C1 = CFrame.new(0, 1, 0)
	end
	local humanoid = Instance.new("Humanoid"); humanoid.MaxHealth = stats.MaxHealth; humanoid.Health = stats.MaxHealth
	-- Prevent two walking rigs from using one another as ladders.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid.AutoJumpEnabled = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false);humanoid.JumpPower=0;humanoid.JumpHeight=0
	humanoid.WalkSpeed = stats.WalkSpeed; humanoid.BreakJointsOnDeath = false; humanoid.DisplayName = teamId .. " " .. kind
	humanoid.HealthDisplayDistance = 45; humanoid.NameDisplayDistance = 30; humanoid.Parent = model
	model.PrimaryPart = root
	if kind=="Jungle" then
		for _,item in model:GetChildren() do if item:IsA("BasePart") then item.Transparency=1 end end
		humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	else
		-- Keep the base silhouette and collision rig identical at every distance.
		local zetsu = teamId == "Red"
		model:SetAttribute("MinionVisual", if zetsu then "WhiteZetsu" else "Alliance")
		local uniform = if zetsu then Color3.fromRGB(224, 233, 208) else Color3.fromRGB(39, 49, 65)
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") and item ~= root then item.Color = uniform end
		end
		if not zetsu then head.Color = Color3.fromRGB(218, 177, 141) end
	end
	Metrics.created+=1+#model:GetDescendants()
	return model
end
return Factory
