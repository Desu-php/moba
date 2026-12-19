--!strict
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Profiles = require(Shared.Config.CombatConfig).Profiles
local AttackRules = require(Shared.Combat.BasicAttackRules)
local Protocol = require(Shared.Combat.CombatProtocol)
local Query = require(Shared.Combat.MeleeQuery)
local Fountain = require(Shared.Game.FountainZone)
local Camera = require(script.Parent.CameraController)
local Abilities = require(script.Parent.AbilityController)
local Targeting = require(script.Parent.AbilityTargeting)

local Controller = {}
local player = Players.LocalPlayer
local neutral = Color3.fromRGB(182, 209, 220)
local ready = Color3.fromRGB(112, 236, 167)

local approach = Color3.fromRGB(255, 200, 79)
local pinned: Model? = nil
local holding = false
local pressSerial = 0

local function heroesOnly(): boolean
	return Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift)
end

function Controller.SetHeld(value: boolean)
	if value and not holding then
		local model = player.Character
		pressSerial = if model then (model:GetAttribute("CombatAttackSerial") or 0) :: number else 0
	end
	holding = value
end

local function continuingHold(): boolean
	local model = player.Character
	return holding and model ~= nil and ((model:GetAttribute("CombatAttackSerial") or 0) :: number) > pressSerial
end

local function eligible(model: Model): boolean
	local ownTeam = player:GetAttribute("TeamId")
	local kind = model:GetAttribute("EntityKind")
	if model:GetAttribute("ZabuzaHidden") or model:GetAttribute("KakashiBuried") or model:GetAttribute("NagatoHidden") or model:GetAttribute("CombatDisabled") or model:GetAttribute("IsDestroyed") then return false end
	if ownTeam ~= nil and model:GetAttribute("TeamId") == ownTeam then
		return ((model:GetAttribute("SleepUntil") or 0) :: number) > workspace:GetServerTimeNow()
	end
	local own = player.Character
	if own and model:GetAttribute("ObitoRealm") ~= own:GetAttribute("ObitoRealm") then return false end
	if Visibility.hidden(own,model) or model:GetAttribute("ObitoPhase") or model:GetAttribute("MadaraGuardActive") then return false end
	if model:GetAttribute("ProtectedByTowers") or model:GetAttribute("ProtectedByPreviousTower") or Fountain.Protects(model) then return false end
	return kind ~= "Summon" or model:GetAttribute("AutonomousSummon") == true or model:GetAttribute("MadaraGunbaiBarrier") == true or model:GetAttribute("NativeNarutoClone") == true or model:GetAttribute("NativeMeditationClone") == true
		or model:GetAttribute("NativeGamakichi") == true or model:GetAttribute("NativeAoda") == true or model:GetAttribute("NativeNagatoSummon")==true or model:GetAttribute("KakashiSummon")==true
end

local function guarded(model: Model, snake: Model, now: number): boolean
	local untilAt = model:GetAttribute("AodaGuardUntil")
	return typeof(untilAt) == "number" and untilAt > now and untilAt == snake:GetAttribute("AodaGuardUntil")
end

local function enemyHero(model: Model): boolean
	return model:GetAttribute("EntityKind") == "Hero" and model:GetAttribute("TeamId") ~= player:GetAttribute("TeamId") and eligible(model)
end

-- Use the same ray for the guide, a fresh click, and M3. At arm's length a
-- ray through a head can intersect the horizontal aim plane behind the body.
local function cursorAim(root: BasePart, reach: number, onlyHeroes: boolean, lock: Model?): (Vector3?, Model?)
	local direction = Camera.GetAimDirection()
	if not direction then return nil, nil end
	local target = Targeting.PickModel()
	if not target or (lock and lock ~= target) then return direction, nil end
	if not eligible(target) or (onlyHeroes and target:GetAttribute("EntityKind") ~= "Hero") then return direction, nil end
	local hp = target:FindFirstChildOfClass("Humanoid")
	local body = target:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not body or not body:IsA("BasePart") or target:FindFirstChildOfClass("ForceField") then return direction, nil end
	if target:GetAttribute("NativeAoda") or target:HasTag("MadaraWoodDragon") or target:GetAttribute("CombatBodyRadius") then
		return direction, target -- these bodies have contact points separate from their navigation root
	end
	local offset = (body.Position - root.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude > AttackRules.assistReach(reach) then return direction, nil end
	return if offset.Magnitude > .01 then offset.Unit else direction, target
end

function Controller.Intent(continuing: boolean): Protocol.Aim?
	local model = player.Character
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") or not Camera.CanAim() then return nil end
	local profile = Profiles[tostring(model:GetAttribute("CombatProfileId"))]
	if not profile then return nil end
	local standard = profile.MaxTargetDistance <= 6 and profile.ContactWindow > 0
	local lock = if standard and pinned and pinned.Parent and enemyHero(pinned) then pinned else nil
	local onlyHeroes = standard and (lock ~= nil or heroesOnly())
	local heading, hover = cursorAim(root, profile.MaxTargetDistance, onlyHeroes, lock)
	if not heading then return nil end
	if lock then return { heading = heading, mode = "Pin", target = lock } end
	continuing = standard and continuing and continuingHold()
	local mode = if onlyHeroes then (if continuing then "HoldHeroes" else "Heroes") else (if continuing then "Hold" else "Press")
	return { heading = heading, mode = mode, target = hover }
end

function Controller.TogglePin()
	if pinned then pinned = nil; return end
	local model = player.Character
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") or not Camera.CanAim() or Abilities.ThrowEquipped(model) then return end
	local profile = Profiles[tostring(model:GetAttribute("CombatProfileId"))]
	if not profile or profile.MaxTargetDistance > 6 or profile.ContactWindow <= 0 then return end
	local heading, hover = cursorAim(root, profile.MaxTargetDistance, true)
	if not heading then return end
	local hp = Query.Acquire(model, root, profile, enemyHero, guarded, nil, CFrame.lookAlong(root.Position, heading), hover)
	if hp then pinned = hp.Parent :: Model end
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
	-- One local overlay, reused for every opponent. Occluded geometry stays hidden.
	local outline = Instance.new("Highlight")
	outline.Name = "MeleeTarget"
	outline.FillTransparency = 1
	outline.OutlineTransparency = .15
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = guide
	local marker = Instance.new("BillboardGui")
	marker.Name = "MeleeMarker"
	marker.ResetOnSpawn = false
	marker.Size = UDim2.fromOffset(22, 22)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	marker.LightInfluence = 0
	marker.Enabled = false
	marker.Parent = player:WaitForChild("PlayerGui")
	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(.5,.5)
	diamond.Position = UDim2.fromScale(.5,.5)
	diamond.Size = UDim2.fromOffset(10,10)
	diamond.Rotation = 45
	diamond.BorderSizePixel = 0
	diamond.Parent = marker
	local border = Instance.new("UIStroke")
	border.Color = Color3.fromRGB(41,24,24)
	border.Parent = diamond
	local ring = Instance.new("Part")
	ring.Name = "TargetRing"
	ring.Anchored, ring.CanCollide, ring.CanTouch, ring.CanQuery = true, false, false, false
	ring.Size, ring.Transparency = Vector3.new(4,.02,4), 1
	local surface = Instance.new("SurfaceGui")
	surface.Face, surface.CanvasSize, surface.LightInfluence = Enum.NormalId.Top, Vector2.new(128,128), 0
	surface.Parent = ring
	local circle = Instance.new("Frame")
	circle.BackgroundTransparency = 1
	circle.Position, circle.Size = UDim2.fromOffset(6,6), UDim2.fromOffset(116,116)
	circle.Parent = surface
	Instance.new("UICorner", circle).CornerRadius = UDim.new(.5,0)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = Color3.fromRGB(255,75,66), 4
	stroke.Parent = circle
	local direct = false
	local function clearMarker()
		marker.Enabled, outline.Enabled = false, false
		marker.Adornee, outline.Adornee, ring.Parent = workspace.Terrain, workspace.Terrain, nil
	end
	local nextScan = 0
	local nearby = false
	local selected: Model? = nil
	local selectedOffset: Vector3? = nil
	local previous: Model? = nil
	local previousThrow = false
	local guideDirection: Vector3? = nil
	local function hide(keepPin: boolean?)
		guide.Parent = nil
		brackets.Enabled = false
		brackets.Adornee = workspace.Terrain
		selected, previous, guideDirection = nil, nil, nil
		if not keepPin then pinned = nil end
		clearMarker()
	end
	RunService:BindToRenderStep("BasicAttackGuide", Enum.RenderPriority.Character.Value + 2, function()
		local model = player.Character
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		local hp = if model then model:FindFirstChildOfClass("Humanoid") else nil
		local match = game.ReplicatedStorage:FindFirstChild("SurvivalState")
		if not model or not root or not root:IsA("BasePart") or not hp or hp.Health <= 0
			or not Camera.CanMove() or model:GetAttribute("CombatDisabled") or player:GetAttribute("SelectingCloneTarget")
			or model:GetAttribute("CombatState") == "Stunned" or (match and match:GetAttribute("Phase") ~= "InProgress") then hide(); return end
		if not Camera.CanAim() then hide(true); return end
		local throwing = Abilities.ThrowEquipped(model)
		local profile = Profiles[tostring(model:GetAttribute("CombatProfileId"))]
		if not profile or (not throwing and profile.ContactWindow <= 0) then hide(); return end
		if throwing and model:GetAttribute("RasenganPhase") ~= "Holding" then hide(); return end
		if previous and previous ~= model then pinned = nil end
		local now = os.clock()
		if previous ~= model or previousThrow ~= throwing or now >= nextScan then
			nextScan = now + 0.05
			previous, previousThrow = model, throwing
			nearby = throwing or Targeting.EnemyNearby(root.Position, profile.MaxTargetDistance + 10)
			selected, selectedOffset, direct, guideDirection = nil, nil, false, nil
			if throwing then
				pinned = nil
				local target = Targeting.Evaluate("RasenshurikenThrow")
				if typeof(target) == "Instance" then selected = target :: Model end
			elseif nearby then
				local focus = model:FindFirstChild("MeleeFocus")
				local value = if focus and focus:IsA("ObjectValue") then focus.Value else nil
				local locked = if value and value:IsA("Model") then value else nil
				local standard = profile.MaxTargetDistance <= 6
				if not standard then pinned = nil end
				local attacking = model:GetAttribute("CombatState") == "Attacking"
				local onlyHeroes = standard and (pinned ~= nil or heroesOnly())
				local hover: Model? = nil
				if not attacking then
					guideDirection, hover = cursorAim(root, profile.MaxTargetDistance, onlyHeroes, pinned)
				end
				local origin = if guideDirection then CFrame.lookAlong(root.Position, guideDirection) else root.CFrame
				local function admit(candidate: Model): boolean
					if attacking and locked then return candidate == locked and eligible(candidate) end
					if pinned and candidate ~= pinned then return false end
					return if onlyHeroes then enemyHero(candidate) else eligible(candidate)
				end
				local nextStep = AttackRules.nextStep(profile.MeleeStyle, (model:GetAttribute("CombatStrikeStep") or 0) :: number,
					(model:GetAttribute("CombatNextAttackAt") or 0) :: number, workspace:GetServerTimeNow())
				local prefer = if standard then continuingHold() else nextStep > 1
				local target, point, inBox = Query.Acquire(model, root, profile, admit, guarded, if prefer then locked else nil, origin, hover)
				if target then selected = target.Parent :: Model end
				if pinned and not attacking and selected ~= pinned then pinned = nil end
				direct = inBox
				selectedOffset = if selected and point then selected:GetPivot():PointToObjectSpace(point) else nil
			else
				pinned = nil
			end
		end
		if selected and selected:GetAttribute("TeamId") ~= player:GetAttribute("TeamId") and Visibility.hidden(player.Character,selected) then selected=nil;pinned=nil end
		local victimRoot = if selected then selected:FindFirstChild("HumanoidRootPart") else nil
		brackets.StudsOffsetWorldSpace = if selected and selectedOffset and not throwing then selected:GetPivot():VectorToWorldSpace(selectedOffset) else Vector3.new(0,-1.4,0)
		brackets.Adornee = victimRoot or workspace.Terrain
		local color = if direct then ready else approach
		if selected and victimRoot and victimRoot:IsA("BasePart") and not throwing and not selectedOffset
			and selected:GetAttribute("TeamId") ~= player:GetAttribute("TeamId")
			and (selected:GetAttribute("EntityKind") == "Hero" or selected:GetAttribute("EntityKind") == "Minion"
				or selected:GetAttribute("EntityKind") == "Summon") and not selected:GetAttribute("CombatBodyRadius") then
			outline.Adornee, outline.OutlineColor, outline.Enabled = selected, color, true
			marker.Adornee, marker.Enabled = victimRoot, true
			diamond.BackgroundColor3 = color
			border.Thickness = if selected == pinned then 3 else 1
			border.Color = if selected == pinned then Color3.new(1,1,1) else Color3.fromRGB(41,24,24)
			local victim = selected:FindFirstChildOfClass("Humanoid")
			local lift = if victim and victim.RigType == Enum.HumanoidRigType.R15 then victim.HipHeight else 2
			ring.CFrame = CFrame.new(victimRoot.Position - Vector3.yAxis * (lift + victimRoot.Size.Y/2 - .12))
			ring.Parent = guide
		else
			clearMarker()
		end
		brackets.Enabled = victimRoot ~= nil and not marker.Enabled
		if not nearby or throwing then guide.Parent = nil; return end
		local box, size = Query.Bounds(if guideDirection then CFrame.lookAlong(root.Position, guideDirection) else root.CFrame, profile)
		local floorY = -hp.HipHeight - root.Size.Y / 2 + 0.09
		for i, edge in edges do
			local side = i - 2
			local front = side == 0
			edge.Size = if front then Vector3.new(size.X, 0.035, 0.085) else Vector3.new(0.07, 0.035, size.Z)
			edge.CFrame = box * CFrame.new(side * size.X / 2, floorY, if front then -size.Z / 2 else 0)
			edge.Color = if selected then color else neutral
			edge.Transparency = if selected then 0.32 else 0.62
		end
		guide.Parent = workspace
	end)
end
return Controller
