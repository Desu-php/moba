--!strict
-- Server-side selection, movement allowance and contact for one swing. The
-- client may name an actor, never an impact point, cooldown, or chase range.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.Combat.BasicAttackRules)
local Query = require(Shared.Combat.MeleeQuery)
local Protocol = require(Shared.Combat.CombatProtocol)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Structures = require(Shared.Game.StructureRules)
local Fighters = require(script.Parent.FighterStateService)
local Damage = require(script.Parent.DamageService)
local Sleep = require(script.Parent.NarutoSleepService)
local History = require(script.Parent.MeleeHistory)

type Lock = {model: Model, hp: Humanoid, body: BasePart, life: any, round: any}
export type Intent = {
	mode: string, heading: Vector3?, hint: Model?, exact: Lock?,
	life: any, round: any, profile: string,
}
export type Strike = {
	origin: CFrame, targets: {Humanoid}, locked: Lock?, follow: boolean,
	heroesOnly: boolean, point: Vector3?, direct: boolean, ping: number,
	committed: Vector3?, windup: number?, contactOrigin: CFrame?,
}
local Strike = {}
local flat = Vector3.new(1, 0, 1)

local function snapshot(model: Model): Lock?
	local hp = model:FindFirstChildOfClass("Humanoid")
	local body = model:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not body or not body:IsA("BasePart") then return nil end
	return {model=model, hp=hp, body=body, life=model:GetAttribute("LifeId"), round=model:GetAttribute("RoundId")}
end

local function sameLife(lock: Lock): boolean
	local model = lock.model
	return lock.hp.Parent == model and lock.hp.Health > 0 and lock.body.Parent == model
		and model:GetAttribute("LifeId") == lock.life and model:GetAttribute("RoundId") == lock.round
		and not model:FindFirstChildOfClass("ForceField")
end

local function attackable(attacker: Model, model: Model): boolean
	return not Visibility.hidden(attacker, model) and Damage.CanDamage(attacker, model)
end

local function selectable(attacker: Model, model: Model, heroesOnly: boolean): boolean
	if heroesOnly then return model:GetAttribute("EntityKind") == "Hero" and attackable(attacker, model) end
	return attackable(attacker, model) or Sleep.CanWakeAlly(attacker, model)
end

-- Capture identities when the input arrives. A buffered attack must still
-- refer to these same lives even if a model is reused before the next frame.
function Strike.capture(fighter: Fighters.Fighter, aim: Protocol.Aim?): Intent?
	local mode = if aim then aim.mode else "Press"
	local target = if aim then aim.target else nil
	local exact: Lock? = nil
	if mode == "Auto" or mode == "Pin" then
		if not target or fighter.profile.MaxTargets ~= 1 or target == fighter.character then return nil end
		exact = snapshot(target)
		if not exact or not sameLife(exact) or not selectable(fighter.character, target, mode == "Pin") then return nil end
	end
	return {
		mode=mode, heading=if aim then aim.heading else nil, hint=target, exact=exact,
		life=fighter.character:GetAttribute("LifeId"), round=fighter.character:GetAttribute("RoundId"), profile=fighter.profileId,
	}
end

local function historyPing(fighter: Fighters.Fighter, lock: Lock?, point: Vector3?): number
	local profile = fighter.profile
	if not fighter.player or not lock or point or profile.MeleeStyle == "" or profile.MaxTargetDistance > 6
		or lock.model:GetAttribute("EntityKind") ~= "Hero" or lock.model:GetAttribute("CombatBodyRadius")
		or lock.model:GetAttribute("NativeAoda") or lock.model:HasTag("MadaraWoodDragon") then return 0 end
	return fighter.player:GetNetworkPing()
end

-- Resolve immediately before committing the cooldown. A directional swing
-- may miss. An explicit target must pass the actual server query first.
function Strike.select(fighter: Fighters.Fighter, intent: Intent, step: number): Strike?
	local attacker, root, profile = fighter.character, fighter.root, fighter.profile
	if attacker:GetAttribute("LifeId") ~= intent.life or attacker:GetAttribute("RoundId") ~= intent.round
		or fighter.profileId ~= intent.profile then return nil end
	local exact = intent.exact
	if exact and not sameLife(exact) then return nil end
	local origin = if intent.heading then CFrame.lookAlong(root.Position, intent.heading) else root.CFrame
	-- A target can move sideways while the packet travels or a tap waits
	-- for recovery. Correct a stale heading within the normal facing cone
	-- before testing reach. Never aim at a serpent's navigation root.
	if exact and not exact.model:GetAttribute("NativeAoda") and not exact.model:HasTag("MadaraWoodDragon") then
		local delta = (exact.body.Position - root.Position) * flat
		if delta.Magnitude > .001 and Rules.canApproach(delta.Unit:Dot(origin.LookVector)) then
			origin = CFrame.lookAlong(root.Position, delta.Unit)
		end
	end
	local heroesOnly = intent.mode == "Pin" or intent.mode == "Heroes" or intent.mode == "HoldHeroes"
	local function admit(model: Model): boolean
		return (not exact or exact.model == model) and selectable(attacker, model, heroesOnly)
	end
	local direct, point = false, nil :: Vector3?
	local ping = historyPing(fighter, exact, nil)
	local targets: {Humanoid}
	if profile.MeleeStyle ~= "" or exact then
		local continuing = if profile.MaxTargetDistance <= 6
			then intent.mode == "Hold" or intent.mode == "HoldHeroes" else step > 1
		local preferred = if continuing then fighter.swingTarget else nil
		local hp, at, inReach = Query.Acquire(attacker, root, profile, admit, Damage.IsGuardedBy, preferred,
			origin, intent.hint, if exact then exact.model else nil)
		-- Equal-speed runners can stay outside the server's approach box
		-- while already touching on the attacker's screen. Use the same
		-- bounded history for admission and contact. Never add a lunge.
		if exact and not inReach and ping > 0 and admit(exact.model)
			and History.contact(attacker, exact.model, origin, profile, origin.LookVector, Workspace:GetServerTimeNow(), ping) == exact.hp then
			hp, at, inReach = exact.hp, nil, true
		end
		if exact and (hp ~= exact.hp or (not inReach and
			(fighter.humanoid.WalkSpeed <= 0 or fighter.humanoid.FloorMaterial == Enum.Material.Air))) then return nil end
		targets = if hp then {hp} else {}
		direct, point = inReach, at
	else
		targets = Query.GetTargets(attacker, root, profile, admit, Damage.IsGuardedBy, origin, false, nil, intent.hint)
		direct = targets[1] ~= nil
	end
	local first = targets[1]
	local model = if first then first.Parent :: Model else nil
	local locked = exact
	if not locked and model and profile.MaxTargets == 1 and (profile.MeleeStyle ~= "" or intent.hint == model) then
		locked = snapshot(model)
		if not locked or locked.hp ~= first then return nil end
	end
	if not exact then ping = historyPing(fighter, locked, point) end
	return {
		origin=origin, targets=targets, locked=locked, follow=exact ~= nil and point == nil,
		heroesOnly=heroesOnly, direct=direct, point=point,
		ping=ping,
	}
end

-- The client walks into reach normally. Only the last fraction of a step
-- can be assisted. Never spend the allowance twice or turn it into hit range.
local function safeStep(fighter: Fighters.Fighter, facing: Vector3, distance: number): Vector3?
	local root, hp = fighter.root, fighter.humanoid
	if distance <= .01 or root.Anchored or hp.WalkSpeed <= 0 or hp.FloorMaterial == Enum.Material.Air then return nil end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {fighter.character}
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	local wall = Workspace:Blockcast(root.CFrame, root.Size, facing * distance, params)
	if wall then distance = math.clamp(wall.Distance - .12, 0, distance) end
	local step = facing * distance
	if distance <= .01 or not Workspace:Raycast(root.Position + step, -Vector3.yAxis * (hp.HipHeight + root.Size.Y/2 + .65), params) then return nil end
	return step
end

function Strike.direction(fighter: Fighters.Fighter, strike: Strike, windup: number): (Vector3?, Vector3?)
	local origin, lock = strike.origin, strike.locked
	local facing = origin.LookVector * flat
	if facing.Magnitude < .001 then return nil, nil end
	facing = facing.Unit
	if not lock or fighter.profile.MeleeStyle == "" or Structures.isStructure(lock.model:GetAttribute("EntityKind"))
		or lock.model:GetAttribute("NativeAoda") or Sleep.CanWakeAlly(fighter.character, lock.model) then return facing, nil end
	local reach = fighter.profile.MaxTargetDistance
	local position = strike.point or lock.body.Position
	local delta = (position - origin.Position) * flat
	local point = origin:PointToObjectSpace(position)
	if strike.follow and delta.Magnitude > .001 then facing = delta.Unit end
	if strike.direct and not strike.point and lock.model:GetAttribute("EntityKind") == "Hero"
		and not lock.model:GetAttribute("CombatBodyRadius") then
		strike.committed, strike.windup = position, windup
	end
	if not Rules.inAssistCone(point.X, -point.Z, point.Y, reach) then return facing, nil end
	if reach > 6 and not strike.follow then
		-- Preserve leading with a manually aimed long weapon.
		local speed = origin:VectorToObjectSpace(lock.body.AssemblyLinearVelocity)
		local edge = -point.Z * math.tan(math.rad(30))
		local lateral = math.clamp(point.X + math.clamp(speed.X * windup, -1.25, 1.25), -edge, edge)
		local aim = origin:VectorToWorldSpace(Vector3.new(lateral, 0, point.Z)) * flat
		if aim.Magnitude > .001 then facing = aim.Unit end
	elseif not strike.direct and delta.Magnitude > .001 then
		facing = delta.Unit
	end
	local distance = Rules.approachStep(delta.Magnitude, point.Y, reach, strike.direct)
	if distance > 0 and strike.follow and reach <= 6 and lock.model:GetAttribute("EntityKind") == "Hero" then
		local lead = History.stride(lock.model, position, facing, Workspace:GetServerTimeNow(), lock.hp.WalkSpeed)
		distance = math.min(Rules.MaxStep, distance + lead)
	end
	return facing, safeStep(fighter, facing, distance)
end

-- A legal step can complete before the damage frame. Remember the
-- first real contact, without rewarding an untravelled step. The cheap
-- distance check keeps overlap queries out of the approach loop.
function Strike.observe(fighter: Fighters.Fighter, strike: Strike, remaining: number)
	local lock = strike.locked
	if not lock or not strike.follow or strike.direct or strike.committed or lock.model:GetAttribute("EntityKind") ~= "Hero"
		or lock.model:GetAttribute("CombatBodyRadius") or not sameLife(lock) then return end
	local root = fighter.root
	local delta = lock.body.Position - root.Position
	local heading = delta * flat
	if delta.Magnitude > fighter.profile.MaxTargetDistance or heading.Magnitude <= .001
		or not attackable(fighter.character, lock.model) then return end
	local frame = CFrame.lookAlong(root.Position, heading.Unit)
	local hits = Query.GetTargets(fighter.character, root, fighter.profile, function(m)
		return m == lock.model
	end, Damage.IsGuardedBy, frame, false, nil, nil, lock.model)
	if hits[1] == lock.hp then
		strike.committed, strike.windup, strike.contactOrigin = lock.body.Position, remaining, frame
	end
end

-- Recompute the bearing only for targeted attacks. A manually directed
-- sweep stays on its chosen arc. Animated bodies use the real contact point.
function Strike.contact(fighter: Fighters.Fighter, strike: Strike, now: number): ({Humanoid}, CFrame, Vector3, {[Humanoid]: Vector3})
	local attacker, root, profile = fighter.character, fighter.root, fighter.profile
	local lock = strike.locked
	local direction = fighter.swingDirection
	if lock then
		if not sameLife(lock) or not attackable(attacker, lock.model) or not Query.IsFiniteCFrame(lock.body.CFrame) then
			return {}, root.CFrame, Vector3.zero, {}
		end
		if strike.follow then
			local delta = (lock.body.Position - root.Position) * flat
			if delta.Magnitude > .001 then direction = delta.Unit end
		end
	end
	local origin = if direction then CFrame.lookAlong(root.Position, direction) else root.CFrame
	local function admit(model: Model): boolean
		if lock then return model == lock.model end
		return (not strike.heroesOnly or model:GetAttribute("EntityKind") == "Hero") and attackable(attacker, model)
	end
	local hits, box, size, points = Query.GetTargets(attacker, root, profile, admit, Damage.IsGuardedBy,
		origin, false, nil, nil, if lock then lock.model else nil)
	if lock then
		local committed = strike.committed
		strike.committed = nil -- only the first contact sample can use the windup allowance
		if not hits[1] and committed and strike.windup
			and History.finish(attacker, lock.model, strike.contactOrigin or strike.origin, committed, root.Position, lock.body, lock.hp, strike.windup) then
			hits[1] = lock.hp
		end
		if not hits[1] and strike.ping > 0 then
			local past = History.contact(attacker, lock.model, origin, profile, strike.origin.LookVector, now, strike.ping)
			if past == lock.hp then hits[1] = past end
		end
		if hits[1] ~= lock.hp then return {}, box, size, {} end
		if strike.follow and direction and direction ~= fighter.swingDirection then
			fighter.swingDirection = direction
			attacker:SetAttribute("CombatSwingDirection", direction)
		end
	end
	return hits, box, size, points
end

return table.freeze(Strike)
