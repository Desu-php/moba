--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Profiles = require(Shared.Config.CombatConfig).Profiles
local AttackRules = require(Shared.Combat.BasicAttackRules)
local Query = require(Shared.Combat.MeleeQuery)
local Fountain = require(Shared.Game.FountainZone)
local Camera = require(script.Parent.CameraController)
local Abilities = require(script.Parent.AbilityController)
local Targeting = require(script.Parent.AbilityTargeting)

local Controller = {}
local player = Players.LocalPlayer
local neutral = Color3.fromRGB(182, 209, 220)
local ready = Color3.fromRGB(112, 236, 167)

local function eligible(model: Model): boolean
	local ownTeam = player:GetAttribute("TeamId")
	local kind = model:GetAttribute("EntityKind")
	if model:GetAttribute("KakashiBuried") or model:GetAttribute("NagatoHidden") or model:GetAttribute("CombatDisabled") or model:GetAttribute("IsDestroyed") then return false end
	if ownTeam ~= nil and model:GetAttribute("TeamId") == ownTeam then
		return ((model:GetAttribute("SleepUntil") or 0) :: number) > workspace:GetServerTimeNow()
	end
	if model:GetAttribute("ProtectedByTowers") or model:GetAttribute("ProtectedByPreviousTower") or Fountain.Protects(model) then return false end
	return kind ~= "Summon" or model:GetAttribute("AutonomousSummon") == true or model:GetAttribute("MadaraGunbaiBarrier") == true or model:GetAttribute("NativeNarutoClone") == true or model:GetAttribute("NativeMeditationClone") == true
		or model:GetAttribute("NativeGamakichi") == true or model:GetAttribute("NativeAoda") == true or model:GetAttribute("NativeNagatoSummon")==true or model:GetAttribute("KakashiSummon")==true
end

local function guarded(model: Model, snake: Model, now: number): boolean
	local untilAt = model:GetAttribute("AodaGuardUntil")
	return typeof(untilAt) == "number" and untilAt > now and untilAt == snake:GetAttribute("AodaGuardUntil")
end

local function makeBrackets(): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "AimBrackets"
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(40, 10)
	gui.StudsOffsetWorldSpace = Vector3.new(0, -1.4, 0)
	gui.LightInfluence = 0
	gui.Enabled = false
	for _, x in {0, 1} do
		for _, vertical in {true, false} do
			local bar = Instance.new("Frame")
			bar.AnchorPoint = Vector2.new(x, 1)
			bar.Position = UDim2.fromScale(x, 1)
			bar.Size = UDim2.fromOffset(if vertical then 2 else 10, if vertical then 8 else 2)
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = ready
			bar.Parent = gui
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function Controller.Start()
	local guide = Instance.new("Folder")
	guide.Name = "LocalMeleeAim"
	local edges: {Part} = {}
	for i = 1, 3 do
		local edge = Instance.new("Part")
		edge.Name = "Reach"
		edge.Anchored = true
		edge.CanCollide, edge.CanQuery, edge.CanTouch, edge.CastShadow = false, false, false, false
		edge.Material = Enum.Material.Neon
		edge.Parent = guide
		edges[i] = edge
	end
	local brackets = makeBrackets()
	local nextScan = 0
	local nearby = false
	local selected: Model? = nil
	local selectedOffset: Vector3? = nil
	local previous: Model? = nil
	local previousThrow = false
	local function hide()
		guide.Parent = nil
		brackets.Enabled = false
		brackets.Adornee = workspace.Terrain
		selected, previous = nil, nil
	end
	RunService:BindToRenderStep("BasicAttackGuide", Enum.RenderPriority.Character.Value + 2, function()
		local model = player.Character
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		local hp = if model then model:FindFirstChildOfClass("Humanoid") else nil
		local match = game.ReplicatedStorage:FindFirstChild("SurvivalState")
		if not model or not root or not root:IsA("BasePart") or not hp or hp.Health <= 0
			or not Camera.IsCaptured() or model:GetAttribute("CombatDisabled") or player:GetAttribute("SelectingCloneTarget")
			or model:GetAttribute("CombatState") == "Stunned" or (match and match:GetAttribute("Phase") ~= "InProgress") then hide(); return end
		local throwing = Abilities.ThrowEquipped(model)
		local profile = Profiles[tostring(model:GetAttribute("CombatProfileId"))]
		if not profile or (not throwing and profile.ContactWindow <= 0) then hide(); return end
		if throwing and model:GetAttribute("RasenganPhase") ~= "Holding" then hide(); return end
		local now = os.clock()
		if previous ~= model or previousThrow ~= throwing or now >= nextScan then
			nextScan = now + 0.05
			previous, previousThrow = model, throwing
			nearby = throwing or Targeting.EnemyNearby(root.Position, profile.MaxTargetDistance + 10)
			local lastSelected = selected
			selected = nil
			if throwing then
				local target = Targeting.Evaluate("RasenshurikenThrow")
				if typeof(target) == "Instance" then selected = target :: Model end
			elseif nearby then
				local focus = model:FindFirstChild("MeleeFocus")
				local value = if focus and focus:IsA("ObjectValue") then focus.Value else nil
				local locked = if value and value:IsA("Model") then value else nil
				local nowServer = workspace:GetServerTimeNow()
				local ready = (model:GetAttribute("CombatNextAttackAt") or 0) :: number
				local step = (model:GetAttribute("CombatStrikeStep") or 0) :: number
				if locked and model:GetAttribute("CombatState") == "Attacking" then
					selected = locked
					if selected ~= lastSelected then selectedOffset = nil end
				else
					local preferred = if AttackRules.nextStep(profile.MeleeStyle, step, ready, nowServer) > 1 then locked else nil
					local target, point = Query.Acquire(model, root, profile, eligible, guarded, preferred)
					if target then selected = target.Parent :: Model end
					selectedOffset = if selected and point then selected:GetPivot():PointToObjectSpace(point) else nil
				end
			end
		end
		local victimRoot = if selected then selected:FindFirstChild("HumanoidRootPart") else nil
		brackets.StudsOffsetWorldSpace = if selected and selectedOffset and not throwing then selected:GetPivot():VectorToWorldSpace(selectedOffset) else Vector3.new(0,-1.4,0)
		brackets.Adornee = victimRoot or workspace.Terrain
		brackets.Enabled = victimRoot ~= nil
		if not nearby or throwing then guide.Parent = nil; return end
		local box, size = Query.Bounds(root.CFrame, profile)
		local floorY = -hp.HipHeight - root.Size.Y / 2 + 0.09
		for i, edge in edges do
			local side = i - 2
			local front = side == 0
			edge.Size = if front then Vector3.new(size.X, 0.035, 0.085) else Vector3.new(0.07, 0.035, size.Z)
			edge.CFrame = box * CFrame.new(side * size.X / 2, floorY, if front then -size.Z / 2 else 0)
			edge.Color = if selected then ready else neutral
			edge.Transparency = if selected then 0.32 else 0.62
		end
		guide.Parent = workspace
	end)
end
return Controller
