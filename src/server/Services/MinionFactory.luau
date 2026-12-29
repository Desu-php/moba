--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local Physics = game:GetService("PhysicsService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.MinionConfig)
local Factory = {}
local registered = false
function Factory.Create(kind: string, teamId: string, color: Color3, position: Vector3, stats: {MaxHealth: number, WalkSpeed: number}): Model
	if not registered then
		if not Physics:IsCollisionGroupRegistered("SurvivalMinions") then Physics:RegisterCollisionGroup("SurvivalMinions") end
		Physics:CollisionGroupSetCollidable("SurvivalMinions", "SurvivalMinions", true)
		registered = true
	end
	local model = Instance.new("Model"); model.Name = teamId .. kind
	model:SetAttribute("TeamId", teamId); model:SetAttribute("EntityKind", if kind=="TrainingHero" then "Hero" else "Minion")
	if kind~="TrainingHero" then model:SetAttribute("MinionType", kind) end
	local function part(name: string, size: Vector3, offset: Vector3): Part
		local item = Instance.new("Part"); item.Name = name; item.Size = size; item.Position = position + offset
		item.Color = color; item.Material = Enum.Material.SmoothPlastic
		item.TopSurface = Enum.SurfaceType.Smooth; item.BottomSurface = Enum.SurfaceType.Smooth
		item.CollisionGroup = if kind=="TrainingHero" then "SurvivalHeroes" else "SurvivalMinions"; item.CanCollide = name == "Torso"; item.CanTouch = false
		item.Transparency = 1; item.CastShadow = false; item.Parent = model
		return item
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero)
	local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.zero)
	local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0))
	local function joint(name: string, parent: BasePart, child: BasePart, offset: Vector3): Motor6D
		local motor = Instance.new("Motor6D"); motor.Name = name; motor.Part0 = parent; motor.Part1 = child
		motor.C0 = CFrame.new(offset); motor.Parent = parent
		return motor
	end
	joint("RootJoint", root, torso, Vector3.zero); joint("Neck", torso, head, Vector3.new(0, 1.5, 0))
	-- Rotation-independent body clearance; limbs/cosmetics do not snag each other.
	local body=part("CrowdBody",Vector3.new(4.5,Config.BodyDiameter,Config.BodyDiameter),Vector3.zero)
	body.Shape=Enum.PartType.Cylinder;body.CFrame=root.CFrame*CFrame.Angles(0,0,math.pi/2)
	body.CanCollide=true;body.CanQuery=false;body.Massless=true
	body.CustomPhysicalProperties=PhysicalProperties.new(.7,0,0,100,100)
	local bodyWeld=Instance.new("WeldConstraint");bodyWeld.Part0=root;bodyWeld.Part1=body;bodyWeld.Parent=body
	for _, side in { -1, 1 } do
		local label = if side == -1 then "Left" else "Right"
		local arm = part(label .. " Arm", Vector3.new(1, 2, 1), Vector3.new(side * 1.5, 0, 0))
		local leg = part(label .. " Leg", Vector3.new(1, 2, 1), Vector3.new(side * 0.5, -2, 0))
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
	humanoid.Parent = model
	model.PrimaryPart = root
	-- Invisible physics and selection only. EnemyVitals owns the health bar.
	humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	if kind~="Jungle" and kind~="TrainingHero" then
		model:SetAttribute("MinionVisual", if teamId=="Red" then "WhiteZetsu" else "Alliance")
	end
	Metrics.created+=1+#model:GetDescendants()
	return model
end
return Factory
