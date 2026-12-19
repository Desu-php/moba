--!strict
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Profiles = Config.Profiles
local AttackRules = require(Shared.Combat.BasicAttackRules)
local Protocol = require(Shared.Combat.CombatProtocol)
local Query = require(Shared.Combat.MeleeQuery)
local Fountain = require(Shared.Game.FountainZone)
local Camera = require(script.Parent.CameraController)
local Abilities = require(script.Parent.AbilityController)
local Targeting = require(script.Parent.AbilityTargeting)

local Controller = {}
local player = Players.LocalPlayer
local Ink = require(script.Parent.AimGuide)
local NpcViews = require(script.Parent.NpcViews)
local ready, approach = Ink.chakra, Ink.gold
local pinned: Model? = nil
local holding = false
local pressSerial = 0
local touchDrag: Vector2? = nil

function Controller.SetTouchDrag(delta: Vector2?)
	if touchDrag == delta then return end
	touchDrag = delta
	Camera.SetTouchDirection(if delta then Camera.MoveDirection(delta.X, delta.Y) else nil)
end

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

local function meleeFocus(model: Model): Model?
	local focus = model:FindFirstChild("MeleeFocus")
	local value = if focus and focus:IsA("ObjectValue") then focus.Value else nil
	return if value and value:IsA("Model") then value else nil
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
local function cursorAim(root: BasePart, profile: Config.AttackProfile, onlyHeroes: boolean, lock: Model?): (Vector3?, Model?)
	local reach = profile.MaxTargetDistance
	local direction = Camera.GetAimDirection()
	if not direction then return nil, nil end
	if Input.PreferredInput == Enum.PreferredInput.Touch then
		-- A manual swipe takes precedence over nearby units. In automatic
		-- mode only propose a heading and target. Query.Acquire and the
		-- server still check the actual strike, including walls and limbs.
		if touchDrag then return direction, nil end
		local origin = root.Position
		local own = player.Character
		local focus = if own and continuingHold() then meleeFocus(own) else nil
		local hp = if own then own:FindFirstChildOfClass("Humanoid") else nil
		local motion = if hp then hp.MoveDirection else Vector3.zero
		local radiusLimit = if profile.MeleeStyle ~= "" then AttackRules.assistReach(reach) else reach
		local target, point = Targeting.MeleeEnemy(origin, radiusLimit, focus, function(model, position)
			if not eligible(model) then return false end
			local offset = position-origin
			local radius = (model:GetAttribute("CombatBodyRadius") or 0) :: number
			local kind = model:GetAttribute("EntityKind")
			if profile.MeleeStyle == "" or radius > 0 or kind == "Tower" or kind == "Base" then return offset.Magnitude <= reach+radius end
			local flat = offset * Vector3.new(1,0,1)
			if flat.Magnitude < .01 then return false end
			if offset.Magnitude > reach then
				if not hp or hp.WalkSpeed <= 0 or hp.FloorMaterial == Enum.Material.Air then return false end
				if motion.Magnitude > .01 and not AttackRules.canApproach(motion.Unit:Dot(flat.Unit)) then return false end
			end
			return AttackRules.inAssistCone(0,flat.Magnitude,offset.Y,reach)
		end)
		if point then
			local flat = (point-origin) * Vector3.new(1,0,1)
			if flat.Magnitude > .01 then return flat.Unit, target end
		end
		return direction, nil
	end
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
	local lock = if standard and Input.PreferredInput ~= Enum.PreferredInput.Touch and pinned and pinned.Parent and enemyHero(pinned) then pinned else nil
	local onlyHeroes = standard and (lock ~= nil or heroesOnly())
	local heading, hover = cursorAim(root, profile, onlyHeroes, lock)
	if not heading then return nil end
	if lock then return { heading = heading, mode = "Pin", target = lock } end
	if Input.PreferredInput == Enum.PreferredInput.Touch and not touchDrag then
		-- A snake's flank, a dragon segment or a sleeping ally can be within
		-- striking distance even when there is no enemy navigation root nearby.
		if not hover then
			local hits = Query.GetTargets(model, root, profile, eligible, guarded, CFrame.lookAlong(root.Position, heading))
			if not hits[1] then return nil end
			hover = hits[1].Parent :: Model
		end
		-- The giant paw still sweeps all bodies along its animated trajectory.
		return { heading = heading, mode = if profile.MaxTargets == 1 then "Auto" else "Press", target = hover }
	end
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
	local heading, hover = cursorAim(root, profile, true)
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
	local canvas = Ink.new("LocalMeleeAim",true)
	local brackets = makeBrackets()
	-- One local overlay, reused for every opponent. Occluded geometry stays hidden.
	local outline = Instance.new("Highlight")
	outline.Name = "MeleeTarget"
	outline.FillTransparency = 1
	outline.OutlineTransparency = .15
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = canvas.layer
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
	local direct = false
	local function clearMarker()
		marker.Enabled, outline.Enabled = false, false
		marker.Adornee, outline.Adornee = workspace.Terrain, nil
	end
	local nextScan = 0
	local nearby = false
	local selected: Model? = nil
	local selectedOffset: Vector3? = nil
	local previous: Model? = nil
	local showingThrow = false
	local guideDirection: Vector3? = nil
	local function clearThrow()
		if showingThrow then Targeting.ClearThrow(); showingThrow = false end
	end
	local function hide(keepPin: boolean?)
		clearThrow()
		canvas.hide()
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
			or not Camera.CanMove() or model:GetAttribute("CombatDisabled") or player:GetAttribute("SelectingCloneTarget") or player:GetAttribute("TouchSkillHeld")
			or model:GetAttribute("CombatState") == "Stunned" or (match and match:GetAttribute("Phase") ~= "InProgress") then hide(); return end
		if not Camera.CanAim() then hide(true); return end
		local throwing = Abilities.ThrowEquipped(model)
		local profile = Profiles[tostring(model:GetAttribute("CombatProfileId"))]
		if not profile or (not throwing and profile.ContactWindow <= 0) then hide(); return end
		if throwing then
			if model:GetAttribute("RasenganPhase") ~= "Holding" then hide(); return end
			if not showingThrow then hide(); showingThrow = true; nextScan = 0 end
			if Input.PreferredInput == Enum.PreferredInput.Touch then
				if os.clock() < nextScan then return end
				nextScan = os.clock() + .05
				Targeting.Preview("RasenshurikenThrow",Targeting.TouchPoint("RasenshurikenThrow",touchDrag))
			else
				Targeting.Preview("RasenshurikenThrow")
			end
			return
		end
		clearThrow()
		if (previous and previous ~= model) or Input.PreferredInput == Enum.PreferredInput.Touch then pinned = nil end
		local now = os.clock()
		if previous ~= model or now >= nextScan then
			nextScan = now + 0.05
			previous = model
			nearby = Targeting.EnemyNearby(root.Position, profile.MaxTargetDistance + 10)
			selected, selectedOffset, direct, guideDirection = nil, nil, false, nil
			if nearby then
				local locked = meleeFocus(model)
				local standard = profile.MaxTargetDistance <= 6
				if not standard then pinned = nil end
				local attacking = model:GetAttribute("CombatState") == "Attacking"
				local onlyHeroes = standard and (pinned ~= nil or heroesOnly())
				local hover: Model? = nil
				if not attacking then
					guideDirection, hover = cursorAim(root, profile, onlyHeroes, pinned)
				end
				if attacking then
					local committed = model:GetAttribute("CombatSwingDirection")
					if typeof(committed) == "Vector3" then guideDirection = committed end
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
		brackets.StudsOffsetWorldSpace = if selected and selectedOffset then selected:GetPivot():VectorToWorldSpace(selectedOffset) else Vector3.new(0,-1.4,0)
		brackets.Adornee = victimRoot or workspace.Terrain
		canvas.begin()
		local color = if not selected then Ink.paper elseif direct then ready else approach
		if selected and victimRoot and victimRoot:IsA("BasePart") and not selectedOffset
			and selected:GetAttribute("TeamId") ~= player:GetAttribute("TeamId")
			and (selected:GetAttribute("EntityKind") == "Hero" or selected:GetAttribute("EntityKind") == "Minion"
				or selected:GetAttribute("EntityKind") == "Summon") and not selected:GetAttribute("CombatBodyRadius") then
			outline.Adornee, outline.OutlineColor, outline.Enabled = NpcViews.get(selected), color, true
			-- On touch the outline and floor ring mark the target without covering its face.
			marker.Adornee, marker.Enabled = victimRoot, Input.PreferredInput ~= Enum.PreferredInput.Touch
			diamond.BackgroundColor3 = color
			border.Thickness = if selected == pinned then 3 else 1
			border.Color = if selected == pinned then Color3.new(1,1,1) else Color3.fromRGB(41,24,24)
			local victim = selected:FindFirstChildOfClass("Humanoid")
			local lift = if victim and victim.RigType == Enum.HumanoidRigType.R15 then victim.HipHeight else 2
			canvas.disc(victimRoot.Position - Vector3.yAxis * (lift + victimRoot.Size.Y/2 - .12), 1.95, color, .91)
		else
			clearMarker()
		end
		brackets.Enabled = victimRoot ~= nil and not outline.Enabled
		if not (nearby or holding) then canvas.hide(); return end
		local reach = profile.MaxTargetDistance
		local dir = guideDirection or Camera.GetAimDirection() or root.CFrame.LookVector
		dir = Vector3.new(dir.X,0,dir.Z)
		if dir.Magnitude < .001 then canvas.hide(); return end
		dir = dir.Unit
		local base = root.Position - Vector3.yAxis*(hp.HipHeight + root.Size.Y/2 - .11)
		local side = dir:Cross(Vector3.yAxis)
		local alpha = if selected then .12 else .48
		canvas.disc(base,1.48,ready,1,true)
		if reach <= 6 then
			local half = math.rad(AttackRules.AssistAngle)
			canvas.arc(base,dir,reach,half,.14,color,alpha)
			for sign=-1,1,2 do
				local edge = dir*math.cos(half) + side*(sign*math.sin(half))
				canvas.line(base+edge*1.55,base+edge*reach,.095,color,alpha+.2)
			end
			if selected and not direct then
				local limit = AttackRules.assistReach(reach)
				canvas.line(base+dir*reach,base+dir*limit,.13,color,.27)
				canvas.tip(base+dir*limit,dir,1.1,color)
			else
				canvas.tip(base+dir*(reach-.32),dir,1.25,color)
			end
		else
			local box, size = Query.Bounds(CFrame.lookAlong(base,dir),profile)
			local front = box.Position+dir*(size.Z*.5)
			local offset = side*(size.X*.5)
			for sign=-1,1,2 do
				canvas.line(front+offset*sign-dir*size.Z,front+offset*sign,.12,color,alpha+.15)
			end
			canvas.line(front-offset,front+offset,.14,color,alpha)
			canvas.tip(front-dir*.35,dir,1.55,color)
		end
		canvas.finish()
	end)
end
return Controller
