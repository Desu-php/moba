--!strict
-- A single owner for both thumbs, the desktop pointer and explicit locks.
-- Long-range orders are local movement. The network only sees swings.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Rules = require(Shared.Combat.BasicAttackRules)
local Orders = require(Shared.Combat.MeleeOrders)
local Query = require(Shared.Combat.MeleeQuery)
local Visibility = require(script.Parent.KamuiVisibility)
local Camera = require(script.Parent.CameraController)
local Targeting = require(script.Parent.AbilityTargeting)
local Combat = require(script.Parent.CombatController)
local Abilities = require(script.Parent.AbilityController)
local Throw = require(script.Parent.ItemThrowInput)
local player = Players.LocalPlayer
local Controller = {}
local horizontal = Vector3.new(1,0,1)

type Order = {
	actor: Model, life: any, started: number, held: boolean, sent: boolean,
	mode: string, target: Model?, targetLife: any, locked: boolean, finishing: boolean?,
	checkAt: number, pursueUntil: number, blockedAt: number?, from: Vector3, motion: Vector3?,
	point: Vector3?, heading: Vector3?, retreat: boolean,
}
local active: Order? = nil
local generation = 0
local drag: Vector2? = nil
local preview: Model? = nil
local previewPoint: Vector3? = nil
local throwDelta: Vector2? = nil
local stick = Vector3.zero
local nextPreview = 0
local nextValidation = 0

local function touch(): boolean
	return Input.PreferredInput == Enum.PreferredInput.Touch
end

local function heroesOnly(): boolean
	return Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift)
end

local function eligible(model: Model): boolean
	local team = player:GetAttribute("TeamId")
	if team and team == model:GetAttribute("TeamId") then
		return ((model:GetAttribute("SleepUntil") or 0) :: number) > workspace:GetServerTimeNow()
	end
	return Targeting.MeleeEligible(model)
end

local function guarded(model: Model, snake: Model, now: number): boolean
	local untilAt = model:GetAttribute("AodaGuardUntil")
	return typeof(untilAt) == "number" and untilAt > now and untilAt == snake:GetAttribute("AodaGuardUntil")
end

local function attach(o: Order, target: Model?, point: Vector3?)
	o.target, o.point = target, point
	o.targetLife = if target then target:GetAttribute("LifeId") else nil
end

function Controller.SetThrowDrag(delta: Vector2?)
	throwDelta = delta
	Camera.SetTouchDirection(if delta then Camera.MoveDirection(delta.X,delta.Y) else nil)
end

function Controller.Cancel(clearLock: boolean?)
	generation += 1
	active, drag, preview, previewPoint = nil, nil, nil, nil
	Controller.SetThrowDrag(nil)
	if clearLock then Targeting.SetMeleeLock(nil) end
end

function Controller.TogglePin(candidate: Model?)
	local old = Targeting.MeleeLock()
	Controller.Cancel(true)
	if old and (not candidate or candidate == old) then return end
	local actor = player.Character
	local root = if actor then actor:FindFirstChild("HumanoidRootPart") else nil
	if not actor or not root or not root:IsA("BasePart") or not Camera.CanAim() or Abilities.ThrowEquipped(actor) then return end
	local target = candidate or Targeting.PickModel()
	if not target or target:GetAttribute("EntityKind") ~= "Hero" then return end
	local picked = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",target,nil)
	if picked then Targeting.SetMeleeLock(picked) end
end

-- Project from the caster, not from the location of the HUD button. The
-- same screen point drives the crosshair, preview, and final release.
local function crosshair(root: BasePart, delta: Vector2): Vector2?
	local camera = workspace.CurrentCamera
	if not camera then return nil end
	local origin = camera:WorldToScreenPoint(root.Position)
	return Vector2.new(origin.X,origin.Y) + delta * math.clamp(camera.ViewportSize.Y / 145, 2.3, 4)
end

function Controller.Drag(delta: Vector2, release: boolean)
	if not drag then generation += 1 end
	active = nil
	drag = delta
	local actor = player.Character
	local root = if actor then actor:FindFirstChild("HumanoidRootPart") else nil
	local point = if root and root:IsA("BasePart") then crosshair(root,delta) else nil
	if not root or not root:IsA("BasePart") or not point then Controller.Cancel(); return end
	if release or os.clock() >= nextPreview then
		nextPreview = os.clock()+Orders.Poll
		preview, previewPoint = Targeting.PickMelee(root.Position,Orders.LockRadius,"Manual",nil,point)
	end
	if release then
		local picked = if delta.Magnitude>=10 then preview else nil
		Controller.Cancel(true)
		if picked then
			Targeting.SetMeleeLock(picked)
			Controller.Begin("Main",false)
		end
	end
end

local function canOrder(actor: Model): boolean
	local action = actor:GetAttribute("AbilityId")
	return not actor:GetAttribute("CombatDisabled") and actor:GetAttribute("CombatState") ~= "Stunned"
		and not player:GetAttribute("Spectating") and not player:GetAttribute("TouchSkillHeld")
		and not player:GetAttribute("SelectingCloneTarget") and not Abilities.SelectedAbility()
		and not Throw.selected() and not Abilities.ThrowEquipped(actor) and (not action or action == "")
end

-- Don't auto-walk off an edge. Solid obstacles farther ahead already block
-- the line of sight in PickMelee. A short foot probe catches low walls.
local function pathClear(o: Order, root: BasePart, hp: Humanoid, direction: Vector3): boolean
	if root.Anchored or hp.WalkSpeed <= 0 or hp.Sit or hp.PlatformStand or hp.FloorMaterial == Enum.Material.Air then return false end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = if o.target then {o.actor,o.target} else {o.actor}
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	local ahead = direction * math.clamp(hp.WalkSpeed * .1, 1, 4)
	if workspace:Blockcast(root.CFrame, root.Size * .85, ahead, params) then return false end
	local height = (if hp.RigType == Enum.HumanoidRigType.R6 then 2 else hp.HipHeight) + root.Size.Y*.5
	return workspace:Raycast(root.Position+ahead,-Vector3.yAxis*(height+1.7),params) ~= nil
end

local function swing(o: Order, heading: Vector3, mode: string, target: Model?)
	-- A tap may reach the server before the final movement update. Only
	-- an explicit rejection can resume it, once, for this exact order.
	local onShort: (() -> ())? = nil
	if not o.sent and target and mode=="Auto" and (not o.held or not touch()) then
		local token = generation
		onShort = function()
			if o.held or generation ~= token or (active and active ~= o) then return end
			if stick.Magnitude > .01 and not Rules.canApproach(stick.Unit:Dot(heading)) then return end
			o.checkAt, o.motion, o.finishing = 0, nil, nil
			active = o
		end
	end
	local sent = Combat.TryAttack({heading=heading,mode=mode,target=target},o.sent,onShort)
	if sent then o.sent = true end
	if not o.held then
		-- Continue only the last step of this one tap. A held order is
		-- the only input allowed to launch another swing after contact.
		if sent and o.motion and mode=="Auto" then o.finishing = true else active = nil end
	end
end

local function freeSwing(o: Order)
	local heading = Camera.GetAimDirection()
	if not heading then active=nil; return end
	o.heading = heading
	local onlyHeroes = heroesOnly()
	local mode = if onlyHeroes then (if o.sent then "HoldHeroes" else "Heroes") else (if o.sent then "Hold" else "Press")
	swing(o,heading,mode,nil)
end

local function evaluate(o: Order, root: BasePart, hp: Humanoid, profile: Config.AttackProfile, now: number)
	o.checkAt = now + Orders.Poll
	o.motion, o.heading, o.retreat = nil, nil, false
	if o.mode == "Pointer" then freeSwing(o); return end
	local target = o.target
	if o.locked and (not target or Targeting.MeleeLock() ~= target) then active=nil; return end
	if o.mode=="Cursor" and heroesOnly() and target and target:GetAttribute("EntityKind")~="Hero" then active=nil; return end
	local reach = profile.MaxTargetDistance
	local range = Orders.LockRadius
	local previous = target
	local point: Vector3? = nil
	if target and target:GetAttribute("LifeId") == o.targetLife then
		if o.mode=="Main" and o.held and not o.locked and target:GetAttribute("EntityKind")~="Hero" then
			target,point=Targeting.PickMelee(root.Position,Orders.searchRadius(reach),"Main",target,nil)
		else
			target,point=Targeting.PickMelee(root.Position,range,"Exact",target,nil)
		end
	else
		target = nil
	end
	if not target and previous and (o.locked or o.mode=="Cursor" or not o.held) then
		Controller.Cancel(o.locked)
		return
	end
	if not target then
		target, point = Targeting.PickMelee(root.Position,Orders.searchRadius(reach),o.mode,nil,nil)
		if not target and o.mode=="Main" and Combat.Ready(o.sent) then
			-- A sleeping ally or an exposed segment of a long summon may
			-- be in contact even when no enemy navigation root is nearby.
			local facing = Camera.GetAimDirection() or root.CFrame.LookVector
			local hits,_,_,points = Query.GetTargets(o.actor,root,profile,eligible,guarded,CFrame.lookAlong(root.Position,facing))
			if hits[1] then
				target = hits[1].Parent :: Model
				local body = target:FindFirstChild("HumanoidRootPart")
				point = points[hits[1]] or (if body and body:IsA("BasePart") then body.Position else nil)
			end
		end
	end
	local lastPoint = o.point
	attach(o,target,point)
	if not target or not point then
		if not o.held then active=nil end
		return
	end
	local offset = point-root.Position
	local flat = offset*horizontal
	local gap = flat.Magnitude
	if gap < .01 then return end
	local heading = flat.Unit
	o.heading = heading
	local radius = (target:GetAttribute("CombatBodyRadius") or 0) :: number
	local kind = target:GetAttribute("EntityKind")
	local physical = radius>0 or kind=="Tower" or kind=="Base" or target:GetAttribute("NativeAoda") or target:HasTag("MadaraWoodDragon")
		or (player:GetAttribute("TeamId")~=nil and player:GetAttribute("TeamId")==target:GetAttribute("TeamId"))
	local hand = profile.MeleeStyle ~= "" and reach <= 6
	local front = profile.HitboxSize.Z/2 - profile.HitboxOffset.Z
	local stopAt = Orders.stopDistance(reach,front,radius,hand and not physical)
	local fleeing = lastPoint and target == previous and (point-lastPoint):Dot(heading)>.08
	if hand and not physical then
		-- Allow time for the first replicated position when the victim
		-- reacts to our approach. Renew only when it is running away.
		if target~=previous then
			o.pursueUntil = if gap>reach then now+.3 else 0
		elseif gap>Rules.assistReach(reach) or fleeing then
			o.pursueUntil=now+.3
		end
		stopAt = Orders.pursuitDistance(stopAt,now<o.pursueUntil,hp.WalkSpeed)
	end
	local alignment = if stick.Magnitude > .01 then stick.Unit:Dot(heading) else nil
	local forced = touch() and player:GetAttribute("MeleeForceFollow")==true
	local auto, retreat = Orders.motion(gap,stopAt,alignment,forced,now-o.started)
	o.retreat = retreat
	if auto and pathClear(o,root,hp,heading) then
		o.motion = heading
		if (root.Position-o.from).Magnitude > .35 then
			o.from, o.blockedAt = root.Position, nil
		else
			o.blockedAt = o.blockedAt or now
		end
	elseif auto then
		o.blockedAt = o.blockedAt or now
	else
		o.blockedAt = nil
	end
	local direct = offset.Magnitude <= reach + radius
	if o.finishing then return end
	local assist = not physical and profile.MeleeStyle~="" and Rules.inAssistCone(0,gap,offset.Y,reach)
	local closing = o.motion ~= nil or (alignment and Rules.canApproach(alignment))
	if not direct and (not assist or not closing) then
		if retreat and not o.held then active=nil end
		return
	end
	-- Issue a tap as soon as the target enters reach, even while moving.
	-- Spend a final step outside reach only when needed to catch a runner.
	if not direct and not fleeing and (hand or not o.held) then return end
	-- A broad-phase radius is insufficient for obstacles, structures,
	-- elongated bodies and weapons with a shorter box. Confirm the contact.
	if not Combat.Ready(o.sent) then
		-- Do not bank a tap for a later swing after the player has moved away.
		if not o.held and not o.sent and direct and now-o.started>=profile.InputBufferWindow then active=nil end
		return
	end
	local victim, contact, inReach = Query.Acquire(o.actor,root,profile,function(candidate)
		return candidate == target and eligible(candidate)
	end,guarded,nil,CFrame.lookAlong(root.Position,heading),target,target)
	if not victim or (not inReach and not closing) then return end
	if contact then o.point=contact end
	swing(o,heading,if profile.MaxTargets==1 then "Auto" else "Press",target)
end

local function controlled(actor: Model?): (BasePart?, Humanoid?, Config.AttackProfile?)
	if not actor or not Camera.CanMove() or not canOrder(actor) then return nil,nil,nil end
	local hp = actor:FindFirstChildOfClass("Humanoid")
	local root = actor:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health<=0 or not root or not root:IsA("BasePart") then return nil,nil,nil end
	return root,hp,Config.Profiles[tostring(actor:GetAttribute("CombatProfileId"))]
end

function Controller.Begin(mode: string, held: boolean)
	Controller.Cancel(mode=="Farm" or mode=="Siege")
	local actor = player.Character
	local root,hp,profile = controlled(actor)
	if not actor or not root or not hp or not profile or not Camera.CanAim() then return end
	local target = Targeting.MeleeLock()
	local locked = target ~= nil
	if not touch() and not locked then
		local hover = Targeting.PickModel()
		if hover and eligible(hover) and (not heroesOnly() or hover:GetAttribute("EntityKind")=="Hero") then
			target = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",hover,nil)
		end
		mode = if target then "Cursor" else "Pointer"
	end
	local now = os.clock()
	local o: Order = {
		actor=actor,life=actor:GetAttribute("LifeId"),mode=mode,locked=locked,held=held,
		started=now,checkAt=now,pursueUntil=0,sent=false,from=root.Position,retreat=false,
	}
	attach(o,target,nil)
	active = o
	evaluate(o,root,hp,profile,now)
end

function Controller.Release()
	local o = active
	if not o then return end
	if not o.target or o.retreat or os.clock()-o.started >= Orders.HoldDelay then
		Controller.Cancel()
	else
		-- A short click may still be moving or awaiting its server reply.
		o.held, o.finishing = false, o.sent
	end
end

function Controller.Motion(manual: Vector3): Vector3
	stick = manual
	local o = active
	if o and o.finishing and not Combat.Approaching() then active, o = nil, nil end
	-- Sample the stick even while planted. The first frame after contact
	-- uses the latest direction, including a turn or a retreat.
	if Combat.WindingUp() then return Vector3.zero end
	if not o then return manual end
	local now = os.clock()
	local root,hp,profile = controlled(o.actor)
	if not root or not hp or not profile or player.Character ~= o.actor or o.actor:GetAttribute("LifeId")~=o.life
		or Orders.expired(now,o.started,o.held,o.blockedAt) or (o.mode=="Pointer" and not Camera.CanAim()) then
		Controller.Cancel()
		return manual
	end
	if now>=o.checkAt then evaluate(o,root,hp,profile,now) end
	if active~=o then return manual end
	local motion = o.motion
	local target = o.target
	if motion and target and target.Parent and not Visibility.hidden(target) then
		if manual.Magnitude>.01 and not (touch() and player:GetAttribute("MeleeForceFollow")==true
			and now-o.started<Orders.ForceWindow) then return manual end
		return motion
	end
	return manual
end

function Controller.Guide(root: BasePart, profile: Config.AttackProfile): (Model?, Vector3?, Vector3?, Vector2?, boolean, boolean)
	if drag then return preview,previewPoint,nil,crosshair(root,drag),true,true end
	local o = active
	local target = Targeting.MeleeLock()
	if target and os.clock() >= nextValidation then
		nextValidation = os.clock()+.1
		local found = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",target,nil)
		if not found then Controller.Cancel(true); return nil,nil,nil,nil,false,false end
	end
	if o and o.target then return o.target,o.point,o.heading,nil,o.locked,true end
	if target then
		local found,point = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",target,nil)
		return found,point,nil,nil,true,false
	end
	if touch() then
		local model,point = Targeting.PickMelee(root.Position,Rules.assistReach(profile.MaxTargetDistance),"Main",nil,nil)
		return model,point,nil,nil,false,o~=nil
	end
	local direction=Camera.GetAimDirection()
	if not direction then return nil,nil,nil,nil,false,false end
	local only = heroesOnly()
	local hover = Targeting.PickModel()
	local actor = player.Character
	if not actor then return nil,nil,nil,nil,false,false end
	local hp,point = Query.Acquire(actor,root,profile,function(m)
		return (not only or m:GetAttribute("EntityKind")=="Hero") and eligible(m)
	end,guarded,nil,CFrame.lookAlong(root.Position,direction),hover)
	return if hp then hp.Parent :: Model else nil,point,direction,nil,false,o~=nil
end

function Controller.ThrowDelta(): Vector2?
	return throwDelta
end
return Controller
