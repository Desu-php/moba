--!strict
-- One pending swing per attacker. MatchService advances all contacts on its
-- existing clock, independently of the staggered navigation updates.
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Targets = require(script.Parent.AbilityTargetService)
local Visibility = require(game.ReplicatedStorage.Shared.Combat.EnemyVisibility)
local Strike = {}

type Hit = (Model, Model, number) -> ()
type Swing = {
	target: Model, body: BasePart, hp: Humanoid, root: BasePart,
	sourceLife: any, targetLife: any, round: any,
	at: number, reach: number, damage: number, onHit: Hit?,
}
local pending: {[Model]: Swing} = {}
local nextContact = math.huge
local count = 0

local function ready(model: Model): boolean
	local fighter = Fighters.Get(model)
	return fighter ~= nil and fighter.logic.mode ~= "Stunned" and fighter.logic.mode ~= "Dead"
		and not (fighter.sleep and fighter.sleep.active)
		and model:GetAttribute("CombatState") ~= "Stunned"
		and Damage.CanUseBasicAttack(model)
end

local function reachable(source: Model, target: Model, a: BasePart, b: BasePart, reach: number): boolean
	local from, to = a.Position, b.Position
	return (from-to).Magnitude <= reach
		and not target:FindFirstChildOfClass("ForceField")
		and not Visibility.hidden(source, target)
		and Targets.Visible(source, target, from, to)
end

function Strike.begin(source: Model, target: Model, now: number, windup: number,
	reach: number, damage: number, onHit: Hit?): boolean
	if pending[source] or source == target or windup <= 0 or source:GetAttribute("EntityKind") ~= "Minion"
		or not ready(source) or not Damage.CanDamage(source, target) then return false end
	local root = source:FindFirstChild("HumanoidRootPart")
	local body = target:FindFirstChild("HumanoidRootPart")
	local hp = target:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not body or not body:IsA("BasePart") or not hp
		or not reachable(source, target, root, body, reach) then return false end
	local at = now + windup
	pending[source] = {
		target=target, root=root, body=body, hp=hp, at=at, reach=reach, damage=damage, onHit=onHit,
		sourceLife=source:GetAttribute("LifeId"), targetLife=target:GetAttribute("LifeId"),
		round=source:GetAttribute("RoundId"),
	}
	nextContact = math.min(nextContact, at)
	count += 1
	return true
end

function Strike.cancel(source: Model)
	if pending[source] then
		pending[source] = nil
		count -= 1
	end
end

function Strike.busy(source: Model): boolean
	return pending[source] ~= nil
end

function Strike.count(): number
	return count
end

function Strike.reset()
	table.clear(pending)
	nextContact = math.huge
	count = 0
end

local function resolve(source: Model, swing: Swing, now: number)
	local target = swing.target
	if swing.root.Parent ~= source or swing.body.Parent ~= target or swing.hp.Parent ~= target
		or swing.hp.Health <= 0 or source:GetAttribute("RoundId") ~= swing.round
		or target:GetAttribute("RoundId") ~= swing.round
		or source:GetAttribute("LifeId") ~= swing.sourceLife or target:GetAttribute("LifeId") ~= swing.targetLife
		or not ready(source) or not reachable(source, target, swing.root, swing.body, swing.reach) then return end
	-- ApplyAttack also rechecks teams, immunities, match state and structure protection.
	-- Never transfer a missed swing to another enemy who walked into range.
	if Damage.ApplyAttack(source, swing.hp, swing.damage) > 0 and swing.onHit then
		swing.onHit(source, target, now)
	end
end

function Strike.update(now: number)
	if now < nextContact then return end
	debug.profilebegin("NPC.Contact")
	nextContact = math.huge
	for source, swing in pending do
		if now < swing.at then
			nextContact = math.min(nextContact, swing.at)
		else
			-- Damage can kill an NPC or end a match synchronously.
			Strike.cancel(source)
			resolve(source, swing, now)
		end
	end
	debug.profileend()
end

return table.freeze(Strike)
