--!strict
-- Autonomous orders use the same swing clock and target lock as a player.
-- Only scheduling differs: MatchService drives one queue for the whole map.
local State = require(game:GetService("ReplicatedStorage").Shared.Combat.CombatState)
local Melee = require(script.Parent.MeleeStrike)
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Strike = {}

type Hit = (Model, Model, number) -> ()
export type Options = {
	read duration: number, read horizontal: boolean?, read maxRise: number?,
	read valid: (() -> boolean)?, read beforeHit: ((Model, Model, number) -> boolean)?,
}
type Swing = {
	root: BasePart, hp: Humanoid, sourceLife: any, round: any, realm: any,
	attack: State.Attack, strike: Melee.Strike, reach: number, damage: number,
	options: Options, onHit: Hit?,
}
local onSummonSwing: ((Model, Model) -> ())? = nil
function Strike.observeSummons(callback: (Model, Model) -> ())
	onSummonSwing = callback
end

local pending: {[Model]: Swing} = {}
local nextEvent = math.huge
local count = 0

local function ready(model: Model, now: number): boolean
	-- Some summons use the lightweight navigation model until first damage.
	local fighter = Fighters.Get(model)
	if fighter and (fighter.logic.mode == "Stunned" or fighter.logic.mode == "Dead"
		or (fighter.sleep and fighter.sleep.active)) then return false end
	return model:GetAttribute("CombatState") ~= "Stunned"
		and ((model:GetAttribute("CombatStunUntil") or 0) :: number) <= now
		and ((model:GetAttribute("SleepUntil") or 0) :: number) <= now
		and Damage.CanUseBasicAttack(model)
end

function Strike.begin(source: Model, target: Model, now: number, windup: number,
	reach: number, damage: number, onHit: Hit?, options: Options): boolean
	local kind = source:GetAttribute("EntityKind")
	if pending[source] or source == target or (kind ~= "Minion" and kind ~= "Summon")
		or not (windup > 0 and options.duration > windup and options.duration < math.huge)
		or not ready(source,now) then return false end
	local root = source:FindFirstChild("HumanoidRootPart")
	local hp = source:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hp or hp.Health <= 0 then return false end
	local strike = Melee.selectUnit(source,root,target,now,reach,options.horizontal == true,options.maxRise or reach)
	if not strike then return false end
	local attack = State.BeginSwing(now,windup,options.duration,0,0,1)
	pending[source] = {
		root=root, hp=hp, sourceLife=source:GetAttribute("LifeId"), round=source:GetAttribute("RoundId"),
		realm=source:GetAttribute("ObitoRealm"), strike=strike, attack=attack,
		reach=reach, damage=damage, options=options, onHit=onHit,
	}
	nextEvent = math.min(nextEvent, attack.hitAt)
	count += 1

	if not root.Anchored then
		hp:Move(Vector3.zero)
		root.AssemblyLinearVelocity = Vector3.new(0,root.AssemblyLinearVelocity.Y,0)
	end
	if root.CFrame.LookVector:Dot(strike.origin.LookVector) < .999999 then
		if root.Anchored then
			source:PivotTo(strike.origin * root.CFrame:ToObjectSpace(source:GetPivot()))
		else
			root.CFrame = strike.origin
		end
	end
	if kind == "Summon" then
		if onSummonSwing then onSummonSwing(source,target) end
		-- Only the start event changes on repeat attacks at the same speed.
		if source:GetAttribute("SummonSwingWindup") ~= windup then source:SetAttribute("SummonSwingWindup",windup) end
		if source:GetAttribute("SummonSwingDuration") ~= options.duration then source:SetAttribute("SummonSwingDuration",options.duration) end
	end
	return true
end

-- A caller may refund an interrupted windup, never a spent contact.
function Strike.cancel(source: Model): boolean
	local swing = pending[source]
	if not swing then return false end
	pending[source] = nil
	count -= 1
	return not swing.attack.hitClaimed
end

function Strike.target(source: Model): Model?
	local swing = pending[source]
	local lock = if swing then swing.strike.locked else nil
	return if lock then lock.model else nil
end

function Strike.busy(source: Model): boolean
	return pending[source] ~= nil
end

function Strike.count(): number
	return count
end

function Strike.reset()
	table.clear(pending)
	nextEvent = math.huge
	count = 0
end

local function resolve(source: Model, swing: Swing, now: number)
	local options = swing.options
	if swing.root.Parent ~= source or swing.hp.Parent ~= source or swing.hp.Health <= 0
		or source:GetAttribute("RoundId") ~= swing.round or source:GetAttribute("LifeId") ~= swing.sourceLife
		or source:GetAttribute("ObitoRealm") ~= swing.realm or not ready(source,now)
		or (options.valid and not options.valid()) then return end
	local hp = Melee.unitContact(source,swing.root,swing.strike,now,swing.reach,
		options.horizontal == true,options.maxRise or swing.reach)
	if not hp then return end
	local target = hp.Parent :: Model
	if options.beforeHit and options.beforeHit(source,target,now) then return end
	if pending[source] == swing and Damage.ApplyAttack(source,hp,swing.damage) > 0 and swing.onHit then
		swing.onHit(source,target,now)
	end
end

function Strike.update(now: number)
	if now < nextEvent then return end
	debug.profilebegin("NPC.Contact")
	nextEvent = math.huge
	for source, swing in pending do
		local attack = swing.attack
		if now >= attack.endsAt then
			Strike.cancel(source)
		elseif now < attack.hitAt then
			nextEvent = math.min(nextEvent,attack.hitAt)
		else
			-- Spend the contact before callbacks can kill a unit, cancel or
			-- reset the match. Recovery still owns movement after a miss.
			nextEvent = math.min(nextEvent,attack.endsAt)
			if State.ClaimImpact(attack,now) then resolve(source,swing,now) end
		end
	end
	debug.profileend()
end

return table.freeze(Strike)
