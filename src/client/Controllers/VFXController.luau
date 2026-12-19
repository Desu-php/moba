--!strict

local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.VFXConfig)
local Debug = require(Shared.Config.DebugConfig)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Rounds = require(script.Parent.RoundController)

type DamageTotal = { target: Model, label: TextLabel, amount: number, mergeUntil: number, side: number }
type Effect = { object: Instance, expiresAt: number, tweens: { Tween }, total: DamageTotal? }
local VFXController = {}
local effects: { Effect } = {}
local debugEffects: { Effect } = {}
local folder: Folder? = nil
local started = false
local shakeEnabled = Config.CameraShakeEnabled
local shakeUntil = 0
local shakeDuration = 0
local shakeAmplitude = 0
local shakeHumanoid: Humanoid? = nil
local cameraOffset = Vector3.zero
local lastHitSound = 0

local pools: {[string]: {Part}} = {MinionProjectile={},CriticalDamage={},NormalDamage={},Flash={},Spark={}}
local function recycle(p: Part)
	local list=pools[p.Name]
	if not list or #list>=32 then p:Destroy() return end
	p.Parent=nil
	p.Transparency=0
	p.CFrame=CFrame.identity
	table.insert(list,p)
end
local function dispose(effect: Effect)
	for _, tween in effect.tweens do tween:Cancel(); tween:Destroy() end
	local obj=effect.object
	if obj:IsA("Part") then recycle(obj) return end
	if obj.Name=="ConfirmedHit" then
		for _,child in obj:GetChildren() do if child:IsA("Part") then recycle(child) end end
	end
	obj:Destroy()
end
function VFXController.Clear()
	for _, effect in effects do dispose(effect) end; table.clear(effects)
	for _, effect in debugEffects do dispose(effect) end; table.clear(debugEffects)
	shakeUntil = 0; shakeAmplitude = 0
	if shakeHumanoid and shakeHumanoid.Parent then shakeHumanoid.CameraOffset = Vector3.zero end
	shakeHumanoid = nil; cameraOffset = Vector3.zero
end
Rounds.Watch(VFXController.Clear)

local function remember(object: Instance, lifetime: number, tweens: { Tween }, debugEffect: boolean?): Effect
	local list = if debugEffect then debugEffects else effects
	local limit = if debugEffect then Debug.MaxDebugHitboxes else Config.MaxEffects
	while #list >= limit do
		local oldest = table.remove(list, 1)
		if oldest then dispose(oldest) end
	end
	local effect: Effect = { object = object, expiresAt = os.clock() + lifetime, tweens = tweens }
	table.insert(list, effect)
	return effect
end

local function part(name: string, position: Vector3, size: Vector3, color: Color3): Part
	local list=pools[name]
	local object = (if list then table.remove(list) else nil) or Instance.new("Part")
	object.Name = name
	object.Anchored = true
	object.CanCollide = false
	object.CanQuery = false
	object.CanTouch = false
	object.CastShadow = false
	object.Material = Enum.Material.Neon
	object.Color = color
	object.Size = size
	object.Position = position
	return object
end

local function concealed(character: Model): boolean
	local viewer = Players.LocalPlayer.Character
	return Visibility.hidden(viewer, character) or character:GetAttribute("ZabuzaHidden") == true
		or (viewer ~= nil and viewer:GetAttribute("ObitoRealm") ~= character:GetAttribute("ObitoRealm"))
end

function VFXController.Swing(character: Model, step: number)
	if character ~= Players.LocalPlayer.Character and concealed(character) then return end
	if ((character:GetAttribute("MadaraForm") or 0) :: number)>=2 then return end
 local profile = character:GetAttribute("CombatProfileId")
 if profile=="Kurama" or profile=="ItachiSusanoo" then return end -- Avatar trails follow the animated limb.
	local kick = step == 3 and (profile == "RockLee" or profile == "MightGuy")
	local handName = if kick then "RightFoot" elseif step % 2 == 0 then "LeftHand" else "RightHand"
	local hand = character:FindFirstChild(handName) or character:FindFirstChild("Right Arm")
	if not hand then return end
	if profile ~= nil and profile ~= "SasukeSusanoo" then
		local whoosh = Instance.new("Sound")
		whoosh.SoundId = "rbxasset://sounds/action_falling.ogg"
		whoosh.Volume = if kick then .19 else .12
		whoosh.PlaybackSpeed = if kick then 1.45 else 1.9
		whoosh.RollOffMaxDistance = 30
		whoosh.Parent = hand
		whoosh:Play()
		game:GetService("Debris"):AddItem(whoosh, if kick then .21 else .13)
	end
	local glow = Instance.new("Highlight")
	glow.Name = "PredictedSwingCue"
	glow.Adornee = hand
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.FillColor = Config.NormalColor
	glow.FillTransparency = 0.45
	glow.OutlineTransparency = 1
	glow.Parent = folder
	remember(glow, Config.SwingLifetime, {})
end

function VFXController.Projectile(origin: Vector3, destination: Vector3, color: Color3, duration: number)
	local delta = destination - origin
	if delta.Magnitude < .01 then return end
	local shot = part("MinionProjectile", origin, Vector3.new(.22, .22, math.min(1.6, delta.Magnitude)), color:Lerp(Color3.new(1,1,1), .32))
	shot.Shape = Enum.PartType.Ball
	shot.CFrame = CFrame.lookAlong(origin, delta)
	shot.Parent = folder
	local tween = TweenService:Create(shot, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Position = destination })
	tween:Play(); remember(shot, duration, { tween })
end

function VFXController.Hit(character: Model, position: Vector3, heavy: boolean)
	if concealed(character) then return end
	local touch = Input.PreferredInput == Enum.PreferredInput.Touch
	local lifetime = (if heavy then Config.HeavyLifetime else Config.HitLifetime) * (if touch then .75 else 1)
	local color = if heavy then Config.HeavyColor else Config.NormalColor
	local group = Instance.new("Folder")
	group.Name = "ConfirmedHit"
	group.Parent = folder
	local tweens: { Tween } = {}
	local sphere = part("Flash", position, Vector3.one * Config.HitSize, color)
	sphere.Shape = Enum.PartType.Ball
	sphere.Parent = group
	local flashTween = TweenService:Create(sphere, TweenInfo.new(lifetime), {
		Size = Vector3.one * (if heavy then Config.HeavyExpansion else Config.HitExpansion) * (if touch then .7 else 1), Transparency = 1,
	})
	table.insert(tweens, flashTween)
	flashTween:Play()
	local reaction = Instance.new("Highlight")
	reaction.Adornee = require(script.Parent.NpcViews).get(character)
	reaction.DepthMode = Enum.HighlightDepthMode.Occluded
	reaction.FillColor = Config.ReactionColor
	reaction.FillTransparency = if touch then .84 else .65
	reaction.OutlineTransparency = 1
	reaction.Parent = group
	for index = 1, Config.SparkCount do
		local angle = (index / Config.SparkCount) * math.pi * 2
		local direction = Vector3.new(math.cos(angle), math.sin(angle), 0)
		local spark = part("Spark", position, Vector3.new(0.06, 0.06, Config.SparkLength), color)
		spark.CFrame = CFrame.lookAt(position, position + direction)
		spark.Parent = group
		local tween = TweenService:Create(spark, TweenInfo.new(lifetime), {
			Position = position + direction * Config.SparkTravel, Transparency = 1,
		})
		table.insert(tweens, tween)
		tween:Play()
	end
	remember(group, lifetime, tweens)
end

-- Anchor to the impact, not the moving target. Keep the number above the HP bar
-- at any camera zoom and separate consecutive hits on the same unit.
local lastCritical: {[Model]: {at: number, side: number}} = setmetatable({}, {__mode="k"}) :: any
local function damageNumber(target: Model, position: Vector3, amount: number, critical: boolean)
	local touch = Input.PreferredInput == Enum.PreferredInput.Touch
	local now, side = os.clock(), if critical then 1 else -1
	if critical then
		local previous = lastCritical[target]
		if previous and now-previous.at < .88 then side = -previous.side end
		lastCritical[target] = {at=now, side=side}
	else
		-- Only live effects own a total, so eviction or pool reuse cannot update a stale label.
		local count = 0
		for _, effect in effects do
			local total = effect.total
			if not total then continue end
			count += 1
			if total.target ~= target then continue end
			if now < total.mergeUntil then
				total.amount += amount
				total.label.Text = tostring(math.max(1, math.round(total.amount)))
				return
			end
			side = -total.side
		end
		if count >= (if touch then 5 else 8) then return end
	end
	local root = target:FindFirstChild("HumanoidRootPart")
	local plate = root and (root:FindFirstChild("EnemyVitals") or root:FindFirstChild("SelfVitals") or root:FindFirstChild("AllyVitals"))
	local top = if root and root:IsA("BasePart") and plate and plate:IsA("BillboardGui")
		then root.Position + plate.StudsOffsetWorldSpace else position + Vector3.yAxis*4
	local anchor = part(if critical then "CriticalDamage" else "NormalDamage",top,Vector3.one,Color3.new(1,1,1))
	anchor.Transparency = 1
	anchor.Parent = folder
	local board = anchor:FindFirstChildOfClass("BillboardGui") or Instance.new("BillboardGui")
	local destination: Vector2
	if touch then
		local clearance = if plate and plate:IsA("BillboardGui") then (plate.SizeOffset.Y+.5)*plate.Size.Y.Offset else 12
		local height = if critical then 28 else 20
		board.Size = UDim2.fromOffset(if critical then 84 else 60,height)
		board.SizeOffset = Vector2.new(side*.35, .5+(clearance+2)/height)
		destination = board.SizeOffset + Vector2.new(side*.12, 16/height)
	else
		board.Size = if critical then UDim2.fromOffset(208,64) else UDim2.fromOffset(112,36)
		board.SizeOffset = if critical then Vector2.new(if side < 0 then -.34 else .14, .62) else Vector2.new(side*.40, .82)
		destination = if critical then Vector2.new(if side < 0 then -.44 else .25, 1.35) else Vector2.new(side*.52, 1.65)
	end
	board.AlwaysOnTop = critical
	board.Parent = anchor
	local label = board:FindFirstChildOfClass("TextLabel") or Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1,1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = tostring(math.max(1,math.round(amount))) .. (if critical then "ϟ" else "")
	label.TextSize = if touch then (if critical then 21 else 15) elseif critical then 44 else 26
	label.Rotation = if critical then -6 else 0
	label.TextColor3 = if critical then Color3.fromRGB(255,66,54) else Color3.fromRGB(255,232,153)
	label.TextTransparency = 0
	label.TextStrokeColor3 = if critical then Color3.fromRGB(56,3,8) else Color3.fromRGB(53,24,9)
	label.TextStrokeTransparency = 0
	label.Parent = board
	local pop = TweenService:Create(label,TweenInfo.new(.16,Enum.EasingStyle.Quad),{
		TextSize=if touch then (if critical then 17 else 13) elseif critical then 32 else 20, Rotation=if critical then -2 else 0,
		TextColor3=if critical then Color3.fromRGB(255,38,32) else Color3.fromRGB(255,172,65),
	})
	local duration = if touch then (if critical then .65 else .48) elseif critical then .88 else .64
	local rise = TweenService:Create(board,TweenInfo.new(duration,Enum.EasingStyle.Quad),{
		SizeOffset=destination,
	})
	local fade = TweenService:Create(label,TweenInfo.new(.28,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,duration-.28),
		{TextTransparency=1,TextStrokeTransparency=1})
	pop:Play()
	rise:Play()
	fade:Play()
	local effect = remember(anchor,duration+.02,{pop,rise,fade})
	if not critical then
		effect.total = {target=target, label=label, amount=amount, mergeUntil=now+.18, side=side}
	end
end

-- Only the server's Damage.Applied path sends these messages. Predicted swings
-- never create numbers, hit markers, impact sound or camera feedback.
function VFXController.DamageFeedback(message: any)
	if typeof(message.position) ~= "Vector3" then return end
	local target = message.target
	if typeof(target) ~= "Instance" or not target:IsA("Model") or concealed(target) then return end
	local camera = workspace.CurrentCamera
	if camera and (camera.Focus.Position-message.position).Magnitude > 240 then return end
	if typeof(message.criticalAmount) == "number" and message.criticalAmount > 0 then
		damageNumber(target,message.position,message.criticalAmount,true)
	elseif camera and message.source and message.source == Players.LocalPlayer.Character
		and typeof(message.amount) == "number" and message.amount > 0 then
		local _, onScreen = camera:WorldToViewportPoint(message.position)
		if onScreen then damageNumber(target,message.position,message.amount,false) end
	end
	if typeof(message.amount) ~= "number" or message.amount <= 0 then return end
	-- Melee also has a confirmed combat event with the contact point and strike weight.
	if message.melee ~= true then VFXController.Hit(target,message.position,false) end
	if os.clock()-lastHitSound >= .09 then
		lastHitSound=os.clock()
		if message.melee ~= true then VFXController.Shake(false) end
		Players.LocalPlayer:SetAttribute("CombatHitUntil",workspace:GetServerTimeNow()+.13)
		local sound=Instance.new("Sound"); sound.SoundId="rbxasset://sounds/impact_water.mp3"; sound.Volume=.22; sound.PlaybackSpeed=1.8; sound.Parent=target:FindFirstChild("HumanoidRootPart") or target; sound:Play()
		game:GetService("Debris"):AddItem(sound, 1)
	end
end

local function stopShake()
	if shakeHumanoid and shakeHumanoid.Parent then shakeHumanoid.CameraOffset = cameraOffset end
	shakeHumanoid = nil
	shakeUntil = 0
	shakeAmplitude = 0
end

function VFXController.Shake(heavy: boolean)
	if not shakeEnabled or Input.PreferredInput == Enum.PreferredInput.Touch then return end
	local character = Players.LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or humanoid.Health <= 0 then return end
	if shakeHumanoid ~= humanoid then
		stopShake()
		shakeHumanoid = humanoid
		cameraOffset = humanoid.CameraOffset
	end
	shakeDuration = if heavy then Config.HeavyShakeDuration else Config.ShakeDuration
	shakeUntil = os.clock() + shakeDuration
	shakeAmplitude = math.max(shakeAmplitude, if heavy then Config.HeavyShakeAmplitude else Config.ShakeAmplitude)
end

function VFXController.SetCameraShakeEnabled(enabled: boolean)
	shakeEnabled = enabled
	if not enabled then stopShake() end
end

function VFXController.DebugBox(frame: CFrame, size: Vector3)
	if not Debug.DebugHitboxes then return end
	local box = part("DebugHitbox", frame.Position, size, Color3.fromRGB(85, 215, 255))
	box.CFrame = frame
	box.Transparency = 0.8
	box.Parent = folder
	remember(box, Debug.HitboxLifetime, {}, true)
end

function VFXController.GetActiveCount(): number
	return #effects
end

function VFXController.Start()
	if started then return end
	started = true
	local container = Instance.new("Folder")
	container.Name = "LocalCombatVFX"
	local existing = workspace:FindFirstChild("Effects")
	local effectsRoot = if existing and existing:IsA("Folder") then existing else Instance.new("Folder")
	effectsRoot.Name = "Effects"; effectsRoot.Parent = workspace
	container.Parent = effectsRoot
	folder = container
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		stopShake()
		for _, list in { effects, debugEffects } do
			for _, effect in list do dispose(effect) end
			table.clear(list)
		end
	end)
	RunService:BindToRenderStep("CombatCameraFeedback", Enum.RenderPriority.Camera.Value - 1, function()
		local humanoid = shakeHumanoid
		if not humanoid then return end
		local now = os.clock()
		if now >= shakeUntil or not humanoid.Parent or humanoid.Health <= 0 then stopShake(); return end
		local amplitude = shakeAmplitude * math.clamp((shakeUntil - now) / shakeDuration, 0, 1)
		humanoid.CameraOffset = cameraOffset + Vector3.new(math.sin(now * Config.ShakeFrequency), math.cos(now * Config.ShakeFrequency * 1.3), 0) * amplitude
	end)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, list in { effects, debugEffects } do
			for index = #list, 1, -1 do
				if now >= list[index].expiresAt then
					local expired = table.remove(list, index)
					if expired then dispose(expired) end
				end
			end
		end
	end)
end

return VFXController
