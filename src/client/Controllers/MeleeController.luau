--!strict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
-- A single owner for both thumbs, the desktop pointer and explicit locks.
-- Long-range movement stays local. Towers also observe the initial target order.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Rules = require(Shared.Combat.BasicAttackRules)
local Orders = require(Shared.Combat.MeleeOrders)
local Query = require(Shared.Combat.MeleeQuery)
local Structures = require(Shared.Game.StructureRules)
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
	mode: string, target: Model?, targetLife: any, locked: boolean,
	checkAt: number, pursueUntil: number, blockedAt: number?, from: Vector3, motion: Vector3?,
	point: Vector3?, heading: Vector3?, retreat: boolean, approached: boolean?,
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

Targeting.OnEnemyCopy(function(owner,id)
	local order = active
	if order and Identity.belongsTo(order.target,owner,id) then
		generation += 1
		active = nil
	end
	if Identity.belongsTo(preview,owner,id) then preview, previewPoint = nil, nil end
end)

function Controller.TogglePin(candidate: Model?)
	local old = Targeting.MeleeLock()
	Controller.Cancel(true)
	if old and (not candidate or candidate == old) then return end
	local actor = player.Character
	local root = if actor then actor:FindFirstChild("HumanoidRootPart") else nil
	if not actor or not root or not root:IsA("BasePart") or not Camera.CanAim() or Abilities.ThrowEquipped(actor) then return end
	local target = candidate or Targeting.PickModel()
	if not target or Identity.targetKind(target) ~= "Hero" then return end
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

function Controller.Drag(delta: Vector2, release: boolean, lockOnly: boolean?)
	if release and delta.Magnitude == 0 then Controller.Cancel(true); return end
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
		local picked = preview
		Controller.Cancel(true)
		if picked then
			Targeting.SetMeleeLock(picked)
			if not lockOnly and Targeting.MeleeLock() == picked then Controller.Begin("Main",false) end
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

-- The stick still points at the target, within the strike's half-angle.
local toward = math.cos(math.rad(Rules.AssistAngle))
local function closing(heading: Vector3): boolean
	return stick.Magnitude <= .01 or stick.Unit:Dot(heading) >= toward
end

-- Bodies that a swing locks and follows. Structures, serpents, the wood
-- dragon and allies keep the physical hurtbox test on both sides.
local function trackable(model: Model): boolean
	local team = player:GetAttribute("TeamId")
	return not Structures.isStructure(model:GetAttribute("EntityKind")) and not model:GetAttribute("NativeAoda")
		and not model:HasTag("MadaraWoodDragon") and not (team ~= nil and team == model:GetAttribute("TeamId"))
end

local function approachEnabled(): boolean
	return not touch() or player:GetAttribute("MeleeAutoApproach") ~= false
end

-- The HUD and admission must agree even on a slope, at the edge of
-- the start tolerance and for physical targets such as buildings.
function Controller.InReach(origin: Vector3, point: Vector3, target: Model, reach: number): boolean
	local delta = point - origin
	local radius = (target:GetAttribute("CombatBodyRadius") or 0) :: number
	if not trackable(target) then return delta.Magnitude <= reach + radius end
	return Rules.withinReach(delta.X,delta.Y,delta.Z,reach,radius,Rules.StartTolerance)
end

function Controller.GuideReach(reach: number, target: Model?): number
	return if target and not trackable(target) then reach else Rules.startReach(reach)
end

-- Both preview and execution use the same button, eligibility, priority
-- and search radius. With pursuit disabled, rank only reachable enemies.
local function pickOrder(origin: Vector3, reach: number, mode: string, focus: Model?): (Model?, Vector3?)
	local function reachable(target: Model, point: Vector3): boolean
		return Controller.InReach(origin,point,target,reach)
	end
	return Targeting.PickMelee(origin,Orders.searchRadius(reach),mode,focus,nil,
		if approachEnabled() then nil else reachable)
end

local function swing(o: Order, heading: Vector3, mode: string, target: Model?)
	-- A tap may reach the server before the final movement update. Only
	-- an explicit rejection can resume it, once, for this exact order.
	local onShort: (() -> ())? = nil
	if not o.sent and target and mode=="Auto" and (not o.held or not touch()) then
		local token = generation
		-- A very short approach can stop before the server sees any velocity.
		-- Give its interpolated position time to settle on the one allowed
		-- retry. Count the round trip towards the wait. Never delay a first tap.
		local retryAt = 0
		if touch() and o.approached then
			local sentAt = os.clock()
			local shortStep = sentAt - o.started < 2*Config.ViewDelay
			retryAt = sentAt + (if shortStep then 4 else 2)*Config.ViewDelay
		end
		onShort = function()
			if o.held or generation ~= token or (active and active ~= o) then return end
			if not closing(heading) then return end
			o.checkAt, o.motion = retryAt, nil
			active = o
		end
	end
	local sent = Combat.TryAttack({heading=heading,mode=mode,target=target},o.sent,onShort)
	if sent then o.sent = true end
	if not o.held then active = nil end
end

-- A click with no hovered unit swings along the aim. Lock what this view
-- shows inside the strike sector so the server follows that body.
local function freeSwing(o: Order, root: BasePart, profile: Config.AttackProfile)
	local heading = Camera.GetAimDirection()
	if not heading then active=nil; return end
	o.heading = heading
	local onlyHeroes = heroesOnly()
	if profile.MaxTargets == 1 then
		local hp = Query.Acquire(o.actor,root,profile,function(m)
			return (not onlyHeroes or Identity.targetKind(m)=="Hero") and eligible(m)
		end,guarded,nil,CFrame.lookAlong(root.Position,heading),Targeting.PickModel())
		local model = if hp then hp.Parent :: Model else nil
		if not model then
			-- A runner this view shows just past the weapon, still in the aimed
			-- sector and within the start tolerance the server grants a lock.
			local reach = profile.MaxTargetDistance
			model = Targeting.PickMelee(root.Position,Rules.startReach(reach),"Main",nil,nil,function(m,at)
				local offset = at-root.Position
				local flat = offset*horizontal
				return trackable(m) and eligible(m) and (not onlyHeroes or Identity.targetKind(m)=="Hero")
					and flat.Magnitude > .01 and flat.Unit:Dot(heading) >= toward
					and Rules.withinReach(offset.X,offset.Y,offset.Z,reach,(m:GetAttribute("CombatBodyRadius") or 0) :: number,Rules.StartTolerance)
			end)
		end
		if model and trackable(model) then swing(o,heading,"Auto",model); return end
	end
	local mode = if onlyHeroes then (if o.sent then "HoldHeroes" else "Heroes") else (if o.sent then "Hold" else "Press")
	swing(o,heading,mode,nil)
end

local function towerOrder(target: Model)
	local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
	local event = if state then state:FindFirstChild("TowerEvent") else nil
	if event and event:IsA("RemoteEvent") then event:FireServer(target) end
end

function Controller.Redirect(point: Vector2?): boolean
	local actor = player.Character
	if not actor or not Camera.CanAim() or not canOrder(actor) then return false end
	local map = workspace:FindFirstChild("Map")
	local towers = if map then map:FindFirstChild("Towers") else nil
	if not towers then return false end
	for _,tower in towers:GetChildren() do
		if tower:GetAttribute("TowerFocus") ~= player.UserId then continue end
		local ally = Targeting.PickModel(point)
		if ally and ally ~= actor and ally:GetAttribute("TeamId") == player:GetAttribute("TeamId")
			and not eligible(ally) and not Structures.isStructure(ally:GetAttribute("EntityKind")) then
			Controller.Cancel(true)
			towerOrder(ally)
			return true
		end
		break
	end
	return false
end

local function evaluate(o: Order, root: BasePart, hp: Humanoid, profile: Config.AttackProfile, now: number)
	o.checkAt = now + Orders.Poll
	o.motion, o.heading, o.retreat = nil, nil, false
	if o.mode == "Pointer" then freeSwing(o,root,profile); return end
	local target = o.target
	if o.locked and (not target or Targeting.MeleeLock() ~= target) then active=nil; return end
	if o.mode=="Cursor" and heroesOnly() and target and Identity.targetKind(target)~="Hero" then active=nil; return end
	local reach = profile.MaxTargetDistance
	local range = Orders.LockRadius
	local previous = target
	local point: Vector3? = nil
	if target and target:GetAttribute("LifeId") == o.targetLife then
		if o.mode=="Main" and o.held and not o.locked and Identity.targetKind(target)~="Hero" then
			target,point=pickOrder(root.Position,reach,"Main",target)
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
		target, point = pickOrder(root.Position,reach,o.mode,nil)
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
		if not o.held then
			if touch() then
				local distant = Targeting.PickMelee(root.Position,Orders.LockRadius,o.mode,nil,nil)
				Combat.NotifyMelee(if distant then "Вне дальности" else "Нет цели")
			end
			active=nil
		end
		return
	end
	if now == o.started and target:GetAttribute("TeamId") ~= player:GetAttribute("TeamId")
		and (target:GetAttribute("EntityKind")=="Hero" or target:GetAttribute("HeroClone")
			or target:GetAttribute("NativeNarutoClone") or target:GetAttribute("NativeMeditationClone")) then
		towerOrder(target)
	end
	local offset = point-root.Position
	local flat = offset*horizontal
	local gap = flat.Magnitude
	-- Overlapping bodies: keep the current facing rather than dividing by zero.
	local heading = if gap >= .01 then flat.Unit else (root.CFrame.LookVector*horizontal).Unit
	o.heading = heading
	local radius = (target:GetAttribute("CombatBodyRadius") or 0) :: number
	local tracked = trackable(target)
	local hand = profile.MeleeStyle ~= "" and reach <= 6
	local front = profile.HitboxSize.Z/2 - profile.HitboxOffset.Z
	local stopAt = Orders.stopDistance(reach,front,radius,hand and tracked and radius<=0)
	local fleeing = lastPoint and target == previous and (point-lastPoint):Dot(heading)>.08
	if hand and tracked and radius<=0 then
		-- Allow time for the first replicated position when the victim
		-- reacts to our approach. Renew only when it is running away.
		if target~=previous then
			o.pursueUntil = if gap>reach then now+.3 else 0
		elseif gap>Rules.startReach(reach) or fleeing then
			o.pursueUntil=now+.3
		end
		stopAt = Orders.pursuitDistance(stopAt,now<o.pursueUntil,hp.WalkSpeed)
	end
	local alignment = if stick.Magnitude > .01 then stick.Unit:Dot(heading) else nil
	local follow = approachEnabled()
	local forced = follow and touch() and player:GetAttribute("MeleeForceFollow")==true
	local auto, retreat = Orders.motion(gap,stopAt,alignment,forced,now-o.started)
	-- Use the same reach for the first hit and for a held series. Once in
	-- range, auto-approach must not inch closer between stationary swings.
	local inReach = Controller.InReach(root.Position,point,target,reach)
	if not follow or (tracked and inReach and o.sent and not fleeing) then auto = false end
	o.retreat = retreat
	if auto and pathClear(o,root,hp,heading) then
		o.motion = heading
		if not inReach then o.approached = true end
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
	if not inReach then
		if not o.held and (retreat or not follow) then
			if not follow then Combat.NotifyMelee("Вне дальности") end
			active=nil
		end
		return
	end
	if not Combat.Ready(o.sent) then
		-- Do not bank a tap for a later swing after the player has moved away.
		if not o.held and not o.sent and now-o.started>=profile.InputBufferWindow then active=nil end
		return
	end
	if not tracked then
		local victim, contact = Query.Acquire(o.actor,root,profile,function(candidate)
			return candidate == target and eligible(candidate)
		end,guarded,nil,CFrame.lookAlong(root.Position,heading),target,target)
		if not victim then return end
		if contact then o.point=contact end
	end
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
		if hover and eligible(hover) and (not heroesOnly() or Identity.targetKind(hover)=="Hero") then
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
		o.held = false
		if o.sent then active = nil end
	end
end

function Controller.Motion(manual: Vector3): (Vector3, Vector3?)
	stick = manual
	local o = active
	local actor = player.Character
	local swing = if actor then Combat.SwingFacing(actor) else nil
	if swing then
		-- A planted attack isn't a pathfinding stall. Recheck the current
		-- target and the latest stick sample on the first free frame.
		if o then o.blockedAt, o.checkAt, o.motion = nil, 0, nil end
		return Vector3.zero, swing
	end
	if not o then return manual, nil end
	-- A one-shot order stays active after sending only for an explicit
	-- out-of-range retry. A new stick direction cancels it even while waiting.
	if o.sent and not o.held and o.heading and not closing(o.heading) then
		Controller.Cancel()
		return manual, nil
	end
	local now = os.clock()
	local root,hp,profile = controlled(o.actor)
	if not root or not hp or not profile or player.Character ~= o.actor or o.actor:GetAttribute("LifeId")~=o.life
		or (o.mode=="Pointer" and not Camera.CanAim()) then
		Controller.Cancel()
		return manual, nil
	end
	if Orders.expired(now,o.started,o.held,o.blockedAt) then
		if touch() and o.target then
			Combat.NotifyMelee(if o.blockedAt then "Путь перекрыт" else "Вне дальности")
		end
		Controller.Cancel()
		return manual, nil
	end
	if now>=o.checkAt then
		evaluate(o,root,hp,profile,now)
		-- evaluate can start the local windup synchronously on this frame.
		swing = Combat.SwingFacing(o.actor)
		if swing then return Vector3.zero, swing end
	end
	if active~=o then return manual, nil end
	local motion = o.motion
	local target = o.target
	if motion and approachEnabled() and target and target.Parent and not Visibility.hidden(target) then
		if manual.Magnitude>.01 and not (touch() and player:GetAttribute("MeleeForceFollow")==true
			and now-o.started<Orders.ForceWindow) then return manual, nil end
		return motion, nil
	end
	return manual, nil
end

function Controller.Guide(root: BasePart, profile: Config.AttackProfile): (Model?, Vector3?, Vector3?, Vector2?, boolean, boolean)
	if drag then return preview,previewPoint,nil,crosshair(root,drag),true,true end
	local o = active
	local target = Targeting.MeleeLock()
	local mobile = touch()
	local swing = if mobile then Combat.SwingTarget() else nil
	if swing then
		-- Losing a victim during windup must never light up a bystander.
		if not swing.Parent or Visibility.hidden(swing) then return nil,nil,nil,nil,false,true end
		local point = if o and o.target == swing then o.point else nil
		return swing,point,nil,nil,target==swing,true
	end
	if target and os.clock() >= nextValidation then
		nextValidation = os.clock()+.1
		local found = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",target,nil)
		if not found then Controller.Cancel(true); return nil,nil,nil,nil,false,false end
	end
	if o and o.target then return o.target,o.point,o.heading,nil,o.locked,true end
	local button = if mobile then player:GetAttribute("MeleeButton") else nil
	if mobile and (button=="Farm" or button=="Siege") then
		local model,point = pickOrder(root.Position,profile.MaxTargetDistance,button,nil)
		return model,point,nil,nil,false,true
	end
	if target then
		local found,point = Targeting.PickMelee(root.Position,Orders.LockRadius,"Exact",target,nil)
		return found,point,nil,nil,true,false
	end
	if mobile then
		local model,point = pickOrder(root.Position,profile.MaxTargetDistance,if o then o.mode else "Main",nil)
		return model,point,nil,nil,false,o~=nil or button~=nil
	end
	local direction=Camera.GetAimDirection()
	if not direction then return nil,nil,nil,nil,false,false end
	local only = heroesOnly()
	local hover = Targeting.PickModel()
	local actor = player.Character
	if not actor then return nil,nil,nil,nil,false,false end
	local hp,point = Query.Acquire(actor,root,profile,function(m)
		return (not only or Identity.targetKind(m)=="Hero") and eligible(m)
	end,guarded,nil,CFrame.lookAlong(root.Position,direction),hover)
	return if hp then hp.Parent :: Model else nil,point,direction,nil,false,o~=nil
end

function Controller.ThrowDelta(): Vector2?
	return throwDelta
end
return Controller
