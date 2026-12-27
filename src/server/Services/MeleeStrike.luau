--!strict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
-- Server-side selection and impact for one swing. The client may name an
-- actor, never an impact point, cooldown, timestamp or reach.
--
-- A single-target swing locks its target when it starts, as a MOBA basic
-- attack does. The start requires weapon reach plus a small tolerance,
-- checked against the present position or one the attacker's delayed view
-- could show. A runner can leave the weapon volume after admission. We
-- still require an uninterrupted lock and clear sight at impact. Bodies with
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
local Targets = require(script.Parent.AbilityTargetService)
local Life = require(script.Parent.CombatLifeService)

type Lock = {model: Model, hp: Humanoid, body: BasePart, life: any, round: any, realm: any}
export type Intent = {
	mode: string, heading: Vector3?, hint: Model?, exact: Lock?,
	life: any, round: any, profile: string,
}
export type Strike = {
	origin: CFrame, targets: {Humanoid}, locked: Lock?, tracked: boolean,
	heroesOnly: boolean, point: Vector3?, startedAt: number, targetStart: Vector3?, targetSpeed: number,
}
local Strike = {}
local flat = Vector3.new(1, 0, 1)

local function snapshot(model: Model): Lock?
	local hp = model:FindFirstChildOfClass("Humanoid")
	local body = model:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not body or not body:IsA("BasePart") then return nil end
	return {model=model, hp=hp, body=body, life=model:GetAttribute("LifeId"), round=model:GetAttribute("RoundId"),
		realm=model:GetAttribute("ObitoRealm")}
end

local function sameLife(lock: Lock): boolean
	local model = lock.model
	return lock.hp.Parent == model and lock.hp.Health > 0 and lock.body.Parent == model
		and model:GetAttribute("LifeId") == lock.life and model:GetAttribute("RoundId") == lock.round
		and model:GetAttribute("ObitoRealm") == lock.realm
		and not model:FindFirstChildOfClass("ForceField")
end

local function attackable(attacker: Model, model: Model): boolean
	return not Visibility.hidden(attacker, model) and Damage.CanDamage(attacker, model)
end

local function selectable(attacker: Model, model: Model, heroesOnly: boolean): boolean
	if heroesOnly then return Identity.targetKind(model) == "Hero" and attackable(attacker, model) end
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

-- Other fighters in a crowded lane do not block the ray to the target.
local clearSight = Targets.Visible

-- The present position, else the newest recent one the attacker could have
-- seen, that lies within the original start tolerance and in clear sight.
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

local function startPoint(fighter: Fighters.Fighter, lock: Lock, now: number, castRange: number?): Vector3?
	local from = fighter.root.Position
	local ahead = lead(fighter)
	local reach = castRange or fighter.profile.MaxTargetDistance
	local radius = if castRange then 0 else bodyRadius(lock.model)
	local tolerance = if castRange then 0 else Rules.StartTolerance
	local function within(origin: Vector3, position: Vector3): boolean
		local offset = position - origin
		return Rules.withinReach(offset.X, offset.Y, offset.Z, reach, radius, tolerance)
	end
	local function close(position: Vector3): boolean
		return within(from, position) or (ahead ~= nil and within(ahead, position))
	end
	local present = lock.body.Position
	if close(present) then
		return if clearSight(fighter.character, lock.model, from, present) then present else nil
	end
	local rewind = Strike.rewind(fighter)
	local point = History.recent(lock.model, now, rewind, function(position)
		return close(position) and clearSight(fighter.character, lock.model, from, position)
	end)
	if not point or not clearSight(fighter.character, lock.model, from, present) then return nil end
	local speed = math.max(lock.hp.WalkSpeed, Fighters.GetWalkSpeed(lock.model))
	return if ((point - present) * flat).Magnitude <= Rules.runAllowance(speed, rewind) then point else nil
end

-- Targeted melee techniques share the server's view-delay correction, but
-- have an explicit cast radius and must not inherit the basic attack bonus.
function Strike.inCastRange(fighter: Fighters.Fighter, target: Model, now: number, reach: number): boolean
	local lock = snapshot(target)
	if not lock or not attackable(fighter.character, target) then return false end
	local delta = lock.body.Position - fighter.root.Position
	if not Rules.withinReach(delta.X, delta.Y, delta.Z, reach, 0, Rules.Leash) then return false end
	if not Rules.withinReach(delta.X, delta.Y, delta.Z, reach, 0, 0)
		and History.jumped(target, now - Strike.rewind(fighter), now, lock.body.Position) then return false end
	return startPoint(fighter, lock, now, reach) ~= nil
end

-- A reliable attack input can reach the server before the last physics
-- sample of a closing player. Allow ONE recheck of the same target. This
-- extra distance is never used for admission or to calculate a hit.
function Strike.awaitApproach(fighter: Fighters.Fighter, intent: Intent): boolean
	local lock = intent.exact
	if not lock or not sameLife(lock) or not trackable(fighter.character, lock.model) then return false end
	local velocity = fighter.root.AssemblyLinearVelocity
	if typeof(velocity) ~= "Vector3" then return false end
	local motion = velocity * flat
	local speed = motion.Magnitude
	if speed < .5 or speed > fighter.humanoid.WalkSpeed + .5 then return false end
	local from, point = fighter.root.Position, lock.body.Position
	local offset = point - from
	local gap = (offset * flat).Magnitude
	local edge = Rules.startReach(fighter.profile.MaxTargetDistance) + bodyRadius(lock.model)
	return math.abs(offset.Y) <= Rules.MaxRise and gap > edge and gap <= edge + speed * Config.ViewDelay * 2
		and motion:Dot(offset) > 0 and clearSight(fighter.character, lock.model, from, point)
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

-- A server AI order and a targeted player order commit the same body and
-- start sample. Only a player needs rewind or an allowance for input lag.
local function commit(root: BasePart, lock: Lock, point: Vector3, now: number, tracked: boolean, heroesOnly: boolean): Strike
	-- A fresh creep may receive its first LifeId from a different attack
	-- during our windup. Establish that identity after admission, once.
	if lock.life == nil and lock.model:GetAttribute("EntityKind") == "Minion" then
		Life.Register(lock.model)
		lock.life = lock.model:GetAttribute("LifeId")
	end
	local delta = (point-root.Position)*flat
	local origin = if delta.Magnitude > .001 then CFrame.lookAlong(root.Position,delta.Unit) else root.CFrame
	return {origin=origin, targets={lock.hp}, locked=lock, tracked=tracked, heroesOnly=heroesOnly,
		startedAt=now, targetStart=lock.body.Position, targetSpeed=lock.hp.WalkSpeed}
end

local function inRange(offset: Vector3, reach: number, horizontal: boolean, rise: number): boolean
	return math.abs(offset.Y) <= rise and (if horizontal then offset*flat else offset).Magnitude <= reach
end

function Strike.selectUnit(source: Model, root: BasePart, target: Model, now: number,
	reach: number, horizontal: boolean, rise: number): Strike?
	local lock = snapshot(target)
	if not lock or not inRange(lock.body.Position-root.Position,reach,horizontal,rise)
		or not Query.IsFiniteCFrame(lock.body.CFrame) or not sameLife(lock) or not attackable(source,target)
		or not clearSight(source,target,root.Position,lock.body.Position) then return nil end
	return commit(root, lock, lock.body.Position, now, trackable(source,target), false)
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
	local now = Workspace:GetServerTimeNow()
	if exact and trackable(attacker, exact.model) then
		if not selectable(attacker, exact.model, heroesOnly) then return nil end
		local point = startPoint(fighter, exact, now)
		if not point then return nil end
		return commit(root, exact, point, now, true, heroesOnly)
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
	if not locked and model and profile.MaxTargets == 1 then
		locked = snapshot(model)
		if not locked or locked.hp ~= first then return nil end
	end
	local tracked = locked ~= nil and point == nil and trackable(attacker, locked.model)
	return {origin=origin, targets=targets, locked=locked, tracked=tracked, heroesOnly=heroesOnly, point=point,
		startedAt=now, targetStart=if locked then locked.body.Position else nil, targetSpeed=if locked then locked.hp.WalkSpeed else 0}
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

-- Test the actual two bodies at impact. The original server position
-- includes any latency already validated at admission. Beyond the base
-- leash only the target's ordinary movement can account for the extra gap.
local function validLock(attacker: Model, lock: Lock): boolean
	return sameLife(lock) and attackable(attacker, lock.model) and Query.IsFiniteCFrame(lock.body.CFrame)
end

local function stillTracked(attacker: Model, root: BasePart, strike: Strike, lock: Lock, now: number,
	reach: number, horizontal: boolean, rise: number): boolean
	local from, point = root.Position, lock.body.Position
	local delta = point - from
	if math.abs(delta.Y) > rise or History.jumped(lock.model, strike.startedAt, now, point) then return false end
	if not inRange(delta,reach+Rules.Leash,horizontal,rise) then
		local start = strike.targetStart
		if not start then return false end
		local speed = math.max(strike.targetSpeed, lock.hp.WalkSpeed, Fighters.GetWalkSpeed(lock.model))
		local allowance = Rules.runAllowance(speed, now - strike.startedAt)
		local travel = ((point - start) * flat).Magnitude
		local initialGap = ((start - strike.origin.Position) * flat).Magnitude
		if travel > allowance or (delta * flat).Magnitude > initialGap + math.min(allowance, travel + Rules.StartTolerance) then
			return false
		end
	end
	return clearSight(attacker, lock.model, from, point)
end

function Strike.unitContact(source: Model, root: BasePart, strike: Strike, now: number,
	reach: number, horizontal: boolean, rise: number): Humanoid?
	local lock = strike.locked
	if not lock or not validLock(source,lock) then return nil end
	if strike.tracked then
		if not stillTracked(source,root,strike,lock,now,reach,horizontal,rise) then return nil end
	elseif not inRange(lock.body.Position-root.Position,reach,horizontal,rise)
		or not clearSight(source,lock.model,root.Position,lock.body.Position) then return nil end
	return lock.hp
end

-- Other swings test the physical volume. Animated bodies use the real contact point.
function Strike.contact(fighter: Fighters.Fighter, strike: Strike, now: number): ({Humanoid}, CFrame, Vector3, {[Humanoid]: Vector3})
	local attacker, root, profile = fighter.character, fighter.root, fighter.profile
	local lock = strike.locked
	local direction = fighter.swingDirection
	if lock then
		if not validLock(attacker,lock) then
			return {}, root.CFrame, Vector3.zero, {}
		end
		if strike.tracked then
			if not stillTracked(attacker, root, strike, lock, now, profile.MaxTargetDistance + bodyRadius(lock.model), true, Rules.MaxRise) then
				return {}, root.CFrame, Vector3.zero, {}
			end
			local delta = (lock.body.Position - root.Position) * flat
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
		return (not strike.heroesOnly or Identity.targetKind(model) == "Hero") and attackable(attacker, model)
	end
	local hits, box, size, points = Query.GetTargets(attacker, root, profile, admit, Damage.IsGuardedBy,
		origin, nil, nil, if lock then lock.model else nil)
	if lock and hits[1] ~= lock.hp then return {}, box, size, {} end
	return hits, box, size, points
end

return table.freeze(Strike)
