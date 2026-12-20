--!strict
-- Server-side selection and impact for one swing. The client may name an
-- actor, never an impact point, cooldown, timestamp or reach.
--
-- A single-target swing locks its target when it starts, as a MOBA basic
-- attack does. The start requires weapon reach plus a small tolerance,
-- checked against the present position or one the attacker's delayed view
-- could show. The impact lands while the same life stays attackable, in
-- sight and inside the leash. Structures, serpents and other bodies with
-- their own hurtbox geometry keep the physical contact test.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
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
	origin: CFrame, targets: {Humanoid}, locked: Lock?, tracked: boolean,
	heroesOnly: boolean, point: Vector3?, rewind: number,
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

-- Ordinary bodies follow the lock. Structures, serpents, the wood dragon and
-- a sleeping ally keep their physical hurtbox and wake interaction.
local function trackable(attacker: Model, model: Model): boolean
	return not Structures.isStructure(model:GetAttribute("EntityKind")) and not model:GetAttribute("NativeAoda")
		and not model:HasTag("MadaraWoodDragon") and not Sleep.CanWakeAlly(attacker, model)
end

local function bodyRadius(model: Model): number
	local radius = model:GetAttribute("CombatBodyRadius")
	return if typeof(radius) == "number" and radius == radius and radius > 0 and radius < math.huge then radius else 0
end

-- How far back the attacker's view of other players can lag: the reported
-- latency plus the replication interpolation buffer. Bounded by the history.
function Strike.rewind(fighter: Fighters.Fighter): number
	local player = fighter.player
	if not player then return 0 end
	local ping = player:GetNetworkPing()
	if ping ~= ping or ping < 0 then ping = 0 end
	return math.min(ping + Config.ViewDelay, History.MaxAge)
end

local function clearSight(attacker: Model, target: Model, from: Vector3, to: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {attacker, target}
	params.RespectCanCollide = true
	return Workspace:Raycast(from, to - from, params) == nil
end

-- The present position, else the newest recent one the attacker could have
-- seen, that lies within `extra` of weapon reach and in clear sight.
-- The server still interpolates the attacker's own client-owned body, so it
-- trails where the attacker stood when it saw the target. Also accept the
-- point it was moving on to, at most its walk speed over the view delay.
local function lead(fighter: Fighters.Fighter): Vector3?
	local velocity = fighter.root.AssemblyLinearVelocity
	if typeof(velocity) ~= "Vector3" then return nil end
	local motion = velocity * flat
	local speed = math.min(motion.Magnitude, fighter.humanoid.WalkSpeed)
	if not (speed > .5) or speed == math.huge then return nil end
	return fighter.root.Position + motion.Unit * speed * Config.ViewDelay
end

local function reachable(fighter: Fighters.Fighter, lock: Lock, extra: number, rewind: number, now: number): Vector3?
	local from = fighter.root.Position
	local ahead = lead(fighter)
	local reach, radius = fighter.profile.MaxTargetDistance, bodyRadius(lock.model)
	local function within(origin: Vector3, position: Vector3): boolean
		local offset = position - origin
		return Rules.withinReach(offset.X, offset.Y, offset.Z, reach, radius, extra)
	end
	local function fits(position: Vector3): boolean
		return (within(from, position) or (ahead ~= nil and within(ahead, position)))
			and clearSight(fighter.character, lock.model, from, position)
	end
	local present = lock.body.Position
	if fits(present) then return present end
	return History.recent(lock.model, now, rewind, fits)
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

-- Resolve immediately before committing the cooldown. A free swing may
-- miss. An explicit target must pass the server's reach test first.
function Strike.select(fighter: Fighters.Fighter, intent: Intent, step: number): Strike?
	local attacker, root, profile = fighter.character, fighter.root, fighter.profile
	if attacker:GetAttribute("LifeId") ~= intent.life or attacker:GetAttribute("RoundId") ~= intent.round
		or fighter.profileId ~= intent.profile then return nil end
	local exact = intent.exact
	if exact and not sameLife(exact) then return nil end
	local heroesOnly = intent.mode == "Pin" or intent.mode == "Heroes" or intent.mode == "HoldHeroes"
	local origin = if intent.heading then CFrame.lookAlong(root.Position, intent.heading) else root.CFrame
	local rewind = Strike.rewind(fighter)
	if exact and trackable(attacker, exact.model) then
		if not selectable(attacker, exact.model, heroesOnly) then return nil end
		local point = reachable(fighter, exact, Rules.StartTolerance, rewind, Workspace:GetServerTimeNow())
		if not point then return nil end
		local delta = (point - root.Position) * flat
		if delta.Magnitude > .001 then origin = CFrame.lookAlong(root.Position, delta.Unit) end
		return {origin=origin, targets={exact.hp}, locked=exact, tracked=true, heroesOnly=heroesOnly, rewind=rewind}
	end
	local function admit(model: Model): boolean
		return (not exact or exact.model == model) and selectable(attacker, model, heroesOnly)
	end
	local targets: {Humanoid}
	local point: Vector3? = nil
	if profile.MeleeStyle ~= "" or exact then
		local continuing = if profile.MaxTargetDistance <= 6
			then intent.mode == "Hold" or intent.mode == "HoldHeroes" else step > 1
		local preferred = if continuing then fighter.swingTarget else nil
		local hp, at = Query.Acquire(attacker, root, profile, admit, Damage.IsGuardedBy, preferred,
			origin, intent.hint, if exact then exact.model else nil)
		if exact and hp ~= exact.hp then return nil end
		targets = if hp then {hp} else {}
		point = at
	else
		targets = Query.GetTargets(attacker, root, profile, admit, Damage.IsGuardedBy, origin, nil, intent.hint)
	end
	local first = targets[1]
	local model = if first then first.Parent :: Model else nil
	local locked = exact
	if not locked and model and profile.MaxTargets == 1 and (profile.MeleeStyle ~= "" or intent.hint == model) then
		locked = snapshot(model)
		if not locked or locked.hp ~= first then return nil end
	end
	local tracked = locked ~= nil and point == nil and trackable(attacker, locked.model)
	return {origin=origin, targets=targets, locked=locked, tracked=tracked, heroesOnly=heroesOnly, point=point, rewind=rewind}
end

-- Face the lock. A free swing keeps the chosen arc.
function Strike.direction(_fighter: Fighters.Fighter, strike: Strike): Vector3?
	local origin, lock = strike.origin, strike.locked
	local facing = origin.LookVector * flat
	if lock and strike.tracked then
		local delta = (lock.body.Position - origin.Position) * flat
		if delta.Magnitude > .001 then facing = delta end
	end
	return if facing.Magnitude > .001 then facing.Unit else nil
end

-- A tracked lock lands inside its leash. Other swings test the physical
-- volume at impact. Animated bodies use the real contact point.
function Strike.contact(fighter: Fighters.Fighter, strike: Strike, now: number): ({Humanoid}, CFrame, Vector3, {[Humanoid]: Vector3})
	local attacker, root, profile = fighter.character, fighter.root, fighter.profile
	local lock = strike.locked
	local direction = fighter.swingDirection
	if lock then
		if not sameLife(lock) or not attackable(attacker, lock.model) or not Query.IsFiniteCFrame(lock.body.CFrame) then
			return {}, root.CFrame, Vector3.zero, {}
		end
		if strike.tracked then
			local point = reachable(fighter, lock, Rules.Leash, strike.rewind, now)
			if not point then return {}, root.CFrame, Vector3.zero, {} end
			local delta = (point - root.Position) * flat
			if delta.Magnitude > .001 and delta.Unit ~= fighter.swingDirection then
				fighter.swingDirection = delta.Unit
				attacker:SetAttribute("CombatSwingDirection", delta.Unit)
			end
			return {lock.hp}, root.CFrame, Vector3.zero, {}
		end
	end
	local origin = if direction then CFrame.lookAlong(root.Position, direction) else root.CFrame
	local function admit(model: Model): boolean
		if lock then return model == lock.model end
		return (not strike.heroesOnly or model:GetAttribute("EntityKind") == "Hero") and attackable(attacker, model)
	end
	local hits, box, size, points = Query.GetTargets(attacker, root, profile, admit, Damage.IsGuardedBy,
		origin, nil, nil, if lock then lock.model else nil)
	if lock and hits[1] ~= lock.hp then return {}, box, size, {} end
	return hits, box, size, points
end

return table.freeze(Strike)
