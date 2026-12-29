--!strict
local I18n = require(script.Parent.Parent.Localization)
-- Only render local feedback. Attack orders, movement and skill assists
-- all consume the same target, independent of this overlay's refresh rate.
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Rules = require(Shared.Combat.BasicAttackRules)
local Visibility = require(script.Parent.KamuiVisibility)
local Melee = require(script.Parent.MeleeController)
local Combat = require(script.Parent.CombatController)
local View = require(script.Parent.MobaHUDView)
local Ink = require(script.Parent.AimGuide)
local Targeting = require(script.Parent.AbilityTargeting)
local Abilities = require(script.Parent.AbilityController)
local Camera = require(script.Parent.CameraController)
local NpcViews = require(script.Parent.NpcViews)
local Controller = {}

-- The mobile camera is steep. Project one seal at the victim's feet so a
-- second body or uneven ground cannot bury it. Geometry changes only when
-- the radius changes, while moving the seal takes a single position update.
local function targetSeal(gui: ScreenGui)
	local layer = View.frame(gui,"TargetSeal",UDim2.fromOffset(50,34),UDim2.new())
	layer.AnchorPoint = Vector2.one*.5
	layer.BackgroundTransparency = 1
	layer.Visible = false
	local strokes, marks = {} :: {Frame}, {} :: {Frame}
	local previousColor: Color3? = nil
	local previousDash,previousLock = false,false
	for i=0,23 do
		local angle = math.pi*i/12
		local x,y = math.cos(angle),math.sin(angle)
		local pos = UDim2.fromScale(.5+.5*x,.5+.5*y)
		local stroke = View.frame(layer,"Edge",UDim2.fromScale(math.sqrt(625*y*y+289*x*x)*.0056,.068),pos)
		stroke.Rotation = math.deg(math.atan2(17*x,-25*y))
		stroke.AnchorPoint = Vector2.one*.5
		table.insert(strokes,stroke)
		if i%6==0 then
			local mark = View.frame(layer,"Lock",UDim2.fromOffset(6,6),pos)
			mark.AnchorPoint = Vector2.one*.5
			mark.BackgroundColor3 = Color3.fromRGB(255,244,204)
			mark.Rotation = 45
			mark.ZIndex = 2
			table.insert(marks,mark)
		end
	end
	return function(ground: Vector3?, radius: number, color: Color3, locked: boolean, dashed: boolean)
		local camera = workspace.CurrentCamera
		if not ground or not camera then layer.Visible=false; return end
		local point,visible = camera:WorldToScreenPoint(ground)
		layer.Visible = visible
		if not visible then return end
		local edge = camera:WorldToScreenPoint(ground+camera.CFrame.RightVector*math.max(2.45,radius))
		local width = math.clamp(math.round(2*(edge.X-point.X)),44,144)
		layer.Size = UDim2.fromOffset(width,math.round(width*.68))
		layer.Position = UDim2.fromOffset(point.X-gui.AbsolutePosition.X,point.Y-gui.AbsolutePosition.Y)
		if color~=previousColor or dashed~=previousDash or locked~=previousLock then
			for i,stroke in strokes do
				stroke.BackgroundColor3 = color
				stroke.Visible = not dashed or i%2==1
			end
			for _,mark in marks do mark.Visible=locked end
			previousColor,previousDash,previousLock=color,dashed,locked
		end
	end
end

local function reticle()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AttackReticle"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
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
	local status = View.label(gui,"MeleeStatus",UDim2.fromOffset(138,24),UDim2.fromScale(.5,.695),14)
	status.AnchorPoint = Vector2.one*.5
	status.Font = Enum.Font.GothamBold
	status.BackgroundColor3 = View.Ink
	status.BackgroundTransparency = .12
	status.Visible = false
	View.round(status,8)
	local border = View.rim(status,View.Brass,1)
	gui.Parent = player:WaitForChild("PlayerGui")
	local seal = targetSeal(gui)
	local function update(at: Vector2?, hit: boolean, message: string?, marked: boolean?)
		gui.Enabled = at~=nil or message~=nil or marked==true
		if not marked then seal(nil,0,Ink.paper,false,false) end
		ring.Visible = at~=nil
		status.Visible = message~=nil
		if message and message~=I18n.source(status) then
			I18n.set(status, message)
			local color = if message=="Сближение" then Ink.paper else Ink.blocked
			status.TextColor3 = color
			border.Color = color
		end
		if at then
			local relative = at-gui.AbsolutePosition
			ring.Position = UDim2.fromOffset(relative.X,relative.Y)
			rim.Color = if hit then Ink.gold else Ink.paper
		end
	end
	return update,seal
end

local function floor(root: BasePart,hp: Humanoid): Vector3
	local height = if hp.RigType==Enum.HumanoidRigType.R6 then 2 else hp.HipHeight
	return root.Position - Vector3.yAxis*(height+root.Size.Y*.5-.13)
end

function Controller.Start()
	local canvas = Ink.new("LocalMeleeAim",true)
	local cursor,seal = reticle()
	local outline = Instance.new("Highlight")
	outline.Name = "MeleeTarget"
	outline.FillTransparency = 1
	outline.OutlineTransparency = .18
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = canvas.layer
	local nextScan = 0
	local cross: Vector2? = nil
	local committed: Model? = nil
	for _, key in {"MeleeButton","MeleeAiming","MeleePriority","MeleeAutoApproach"} do
		player:GetAttributeChangedSignal(key):Connect(function() nextScan=0 end)
	end
	local selected: Model? = nil
	local offset: Vector3? = nil
	local direction: Vector3? = nil
	local locked, active, aiming, throw = false,false,false,false
	local function clear()
		if throw then Targeting.ClearThrow(); throw=false end
		outline.Adornee=nil
		outline.Enabled=false
		canvas.hide()
		cross,committed = nil,nil
		cursor(nil,false,nil)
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
		local swing = if mobile then Combat.SwingTarget() else nil
		if now>=nextScan or committed~=swing then
			committed = swing
			local point: Vector3? = nil
			selected,point,direction,cross,locked,active=Melee.Guide(root,profile)
			aiming = cross~=nil
			nextScan=now+(if aiming then 1/45 elseif active or locked then .05 else .1)
			offset = if selected and point then selected:GetPivot():PointToObjectSpace(point) else nil
		end
		local target=selected
		local body=if target then target:FindFirstChild("HumanoidRootPart") else nil
		local health=if target then target:FindFirstChildOfClass("Humanoid") else nil
		if target and (not body or not health or health.Health<=0 or Visibility.hidden(target)
			or not target:IsDescendantOf(workspace)) then clear(); return end
		local message = if mobile then Combat.MeleeNotice() else nil
		if not active and not target then
			cursor(nil,false,message)
			outline.Enabled=false; outline.Adornee=nil; canvas.hide(); return
		end
		local start=floor(root,hp)
		local reach=profile.MaxTargetDistance
		local shade = if locked then Ink.gold else Ink.chakra
		local aim = direction
		local marked = false
		canvas.begin()
		outline.Enabled=false
		outline.Adornee=nil
		if target and body and body:IsA("BasePart") and health then
			local focus=if offset then target:GetPivot():PointToWorldSpace(offset) else body.Position
			local vector=(focus-root.Position)*Vector3.new(1,0,1)
			if vector.Magnitude>.01 then aim=vector.Unit end
			local dist=vector.Magnitude
			local radius=(target:GetAttribute("CombatBodyRadius") or 0) :: number
			local approach = if mobile then not swing and not Melee.InReach(root.Position,focus,target,reach) else dist>reach+radius
			if not locked and approach then shade=Ink.paper end
			if mobile and approach and (active or locked) and not aiming and not message then
				message = if active and player:GetAttribute("MeleeAutoApproach")~=false then "Сближение" else "Вне дальности"
			end
			if mobile and message=="Промах" and swing==target then shade=Ink.blocked end
			local part=target:GetAttribute("NativeAoda") or target:HasTag("MadaraWoodDragon")
			local ground=if part then Vector3.new(focus.X,start.Y,focus.Z) else floor(body,health)
			if not part and radius<=0 and target:GetAttribute("EntityKind")~="Tower" and target:GetAttribute("EntityKind")~="Base" then
				outline.Adornee=NpcViews.get(target)
				outline.OutlineColor=shade
				outline.Enabled=true
			end
			if mobile then
				seal(ground,radius,shade,locked,approach)
				marked = true
			else
				canvas.disc(ground,math.max(1.85,radius),shade,if locked then .84 else .94,not locked)
			end
			if aim and approach and (active or locked) and dist>4 then
				canvas.line(start+aim*1.8,ground-aim*1.85,.075,shade,.48)
				canvas.tip(ground-aim*2,aim,1,shade)
			end
		end
		cursor(cross,selected~=nil,message,marked)
		if active or locked then
			canvas.disc(start,if mobile then Melee.GuideReach(reach,target) else reach,shade,1,true)
		end
		if not mobile and aim then
			canvas.arc(start,aim,reach,math.rad(Rules.AssistAngle),.095,shade,.23)
			canvas.tip(start+aim*reach,aim,1,shade)
		end
		canvas.finish()
	end)
end
return Controller
