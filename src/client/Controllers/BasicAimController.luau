--!strict
-- Only render local feedback. Attack orders, movement and skill assists
-- all consume the same target, independent of this overlay's refresh rate.
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Rules = require(Shared.Combat.BasicAttackRules)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Melee = require(script.Parent.MeleeController)
local Ink = require(script.Parent.AimGuide)
local Targeting = require(script.Parent.AbilityTargeting)
local Abilities = require(script.Parent.AbilityController)
local Camera = require(script.Parent.CameraController)
local NpcViews = require(script.Parent.NpcViews)
local Controller = {}

local function reticle()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AttackReticle"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(.5,.5)
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.fromOffset(29,29)
	Instance.new("UICorner",ring).CornerRadius = UDim.new(.5,0)
	local rim = Instance.new("UIStroke",ring)
	rim.Thickness = 2
	for i = 0,3 do
		local tick = Instance.new("Frame")
		tick.BackgroundColor3 = Ink.paper
		tick.BorderSizePixel = 0
		tick.AnchorPoint = Vector2.new(.5,.5)
		tick.Position = UDim2.new(.5,15*math.cos(i*math.pi/2),.5,15*math.sin(i*math.pi/2))
		tick.Size = UDim2.fromOffset(9,2)
		tick.Rotation = 90*i
		tick.Parent = ring
	end
	ring.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return function(at: Vector2?, hit: boolean)
		gui.Enabled = at~=nil
		if at then
			local relative = at-gui.AbsolutePosition
			ring.Position = UDim2.fromOffset(relative.X,relative.Y)
			rim.Color = if hit then Ink.gold else Ink.paper
		end
	end
end

local function floor(root: BasePart,hp: Humanoid): Vector3
	local height = if hp.RigType==Enum.HumanoidRigType.R6 then 2 else hp.HipHeight
	return root.Position - Vector3.yAxis*(height+root.Size.Y*.5-.13)
end

function Controller.Start()
	local canvas = Ink.new("LocalMeleeAim",true)
	local cursor = reticle()
	local outline = Instance.new("Highlight")
	outline.Name = "MeleeTarget"
	outline.FillTransparency = 1
	outline.OutlineTransparency = .18
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = canvas.layer
	local nextScan = 0
	local selected: Model? = nil
	local offset: Vector3? = nil
	local direction: Vector3? = nil
	local locked, active, aiming, throw = false,false,false,false
	local function clear()
		if throw then Targeting.ClearThrow(); throw=false end
		outline.Adornee=nil
		outline.Enabled=false
		canvas.hide()
		cursor(nil,false)
		nextScan,selected,offset,direction=0,nil,nil,nil
	end
	Run:BindToRenderStep("BasicAttackGuide",Enum.RenderPriority.Character.Value+2,function()
		local actor = player.Character
		local root = if actor then actor:FindFirstChild("HumanoidRootPart") else nil
		local hp = if actor then actor:FindFirstChildOfClass("Humanoid") else nil
		local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
		if not actor or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or actor:GetAttribute("CombatDisabled")
			or not Camera.CanMove() or not Camera.CanAim() or player:GetAttribute("TouchSkillHeld") or player:GetAttribute("Spectating")
			or actor:GetAttribute("CombatState")=="Stunned" or player:GetAttribute("SelectingCloneTarget")
			or (state and state:GetAttribute("Phase")~="InProgress") then clear(); return end
		local profile = Config.Profiles[tostring(actor:GetAttribute("CombatProfileId"))]
		if not profile then clear(); return end
		local mobile = Input.PreferredInput==Enum.PreferredInput.Touch
		local now = os.clock()
		if Abilities.ThrowEquipped(actor) then
			if actor:GetAttribute("RasenganPhase")~="Holding" then clear(); return end
			if not throw then clear(); throw=true end
			if now>=nextScan then
				nextScan=now+.05
				Targeting.Preview("RasenshurikenThrow",if mobile then Targeting.TouchPoint("RasenshurikenThrow",Melee.ThrowDelta()) else nil)
			end
			return
		end
		if throw then clear() end
		if now>=nextScan then
			local point: Vector3? = nil
			local cross: Vector2? = nil
			selected,point,direction,cross,locked,active=Melee.Guide(root,profile)
			aiming = cross~=nil
			nextScan=now+(if aiming then 1/45 elseif active or locked then .05 else .1)
			cursor(cross,selected~=nil)
			offset = if selected and point then selected:GetPivot():PointToObjectSpace(point) else nil
		end
		local target=selected
		local body=if target then target:FindFirstChild("HumanoidRootPart") else nil
		local health=if target then target:FindFirstChildOfClass("Humanoid") else nil
		if target and (not body or not health or health.Health<=0 or Visibility.hidden(actor,target)
			or target:GetAttribute("ZabuzaHidden") or not target:IsDescendantOf(workspace)) then clear(); return end
		if not active and not target then outline.Enabled=false; outline.Adornee=nil; canvas.hide(); return end
		local start=floor(root,hp)
		local reach=profile.MaxTargetDistance
		local shade = if locked then Ink.gold else Ink.chakra
		local aim = direction
		canvas.begin()
		outline.Enabled=false
		outline.Adornee=nil
		if target and body and body:IsA("BasePart") and health then
			local focus=if offset then target:GetPivot():PointToWorldSpace(offset) else body.Position
			local vector=(focus-root.Position)*Vector3.new(1,0,1)
			if vector.Magnitude>.01 then aim=vector.Unit end
			local dist=vector.Magnitude
			local radius=(target:GetAttribute("CombatBodyRadius") or 0) :: number
			local approach=dist>reach+radius
			if not locked and approach then shade=Ink.paper end
			local part=target:GetAttribute("NativeAoda") or target:HasTag("MadaraWoodDragon")
			local ground=if part then Vector3.new(focus.X,start.Y,focus.Z) else floor(body,health)
			if not part and radius<=0 and target:GetAttribute("EntityKind")~="Tower" and target:GetAttribute("EntityKind")~="Base" then
				outline.Adornee=NpcViews.get(target)
				outline.OutlineColor=shade
				outline.Enabled=true
			end
			canvas.disc(ground,math.max(1.85,radius),shade,if locked then .84 else .94,not locked)
			if aim and approach and (active or locked) and dist>4 then
				canvas.line(start+aim*1.8,ground-aim*1.85,.075,shade,.48)
				canvas.tip(ground-aim*2,aim,1,shade)
			end
		end
		if active or locked then canvas.disc(start,reach,shade,1,true) end
		if not mobile and aim then
			canvas.arc(start,aim,reach,math.rad(Rules.AssistAngle),.095,shade,.23)
			canvas.tip(start+aim*reach,aim,1,shade)
		end
		canvas.finish()
	end)
end
return Controller
