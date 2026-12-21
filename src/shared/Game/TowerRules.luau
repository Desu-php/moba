--!strict
local Config = require("../Config/TowerConfig")
local ramp = Config.HeroRamp
type Tier = typeof(Config.Tiers[1])
-- The service extends this immutable identity with model, root, health and life.
export type Target = {kind: string}
export type State = {
	target: Target?, readyAt: number,
	shot: Target?, contactAt: number,
	flight: Target?, impactAt: number,
	destroyed: boolean, rewarded: boolean,
	stacks: number, expiresAt: number,
}
local Rules = {}
function Rules.new(): State
	return {target=nil, readyAt=0, shot=nil, contactAt=0, flight=nil, impactAt=0,
		destroyed=false, rewarded=false, stacks=0, expiresAt=0}
end

function Rules.cancel(state: State)
	state.target, state.shot, state.flight = nil, nil, nil
	state.readyAt, state.contactAt, state.impactAt = 0, 0, 0
	state.stacks, state.expiresAt = 0, 0
end

function Rules.rank(kind: string, role: string?): number?
	if kind == "Minion" and role == "Ranged" then return 2 end
	return Config.TargetPriority[kind]
end

-- Wave aggro and siege support share the original lane radius in both modes.
function Rules.targetRange(range: number, kind: string): number
	return if kind == "Minion" then Config.Range else range
end

function Rules.better(rank: number, distance: number, order: number,
	bestRank: number, bestDistance: number, bestOrder: number): boolean
	if rank ~= bestRank then return rank < bestRank end
	if math.abs(distance-bestDistance) > .001 then return distance < bestDistance end
	return order < bestOrder
end

-- Explicit release handles death, disappearance, range and immunity. A
-- cancelled windup did not spend the attack. A launched projectile did.
function Rules.release(state: State)
	state.target = nil
	if state.shot then
		state.shot = nil
		state.readyAt = 0
	end
end

function Rules.focus(state: State, target: Target, defending: boolean): boolean
	if state.destroyed or not Config.TargetPriority[target.kind] then return false end
	local current = state.target
	if current then
		if not defending or current.kind == "Hero" then return false end
		if target.kind ~= "Hero" and not (target.kind == "Summon" and current.kind == "Minion") then return false end
		Rules.release(state)
	end
	state.target = target
	return true
end

function Rules.begin(state: State, now: number, profile: Tier): boolean
	local target = state.target
	if state.destroyed or not target or state.shot or state.flight or now < state.readyAt then return false end
	state.shot = target
	state.contactAt = now + Config.Windup
	state.readyAt = now + (if target.kind == "Hero" then ramp.Interval else Config.AttackInterval*profile.IntervalMultiplier)
	return true
end

function Rules.launch(state: State, now: number): Target?
	if state.destroyed or not state.shot or now < state.contactAt then return nil end
	state.flight, state.shot = state.shot, nil
	state.impactAt = now + Config.Flight
	return state.flight
end

function Rules.impact(state: State, now: number): Target?
	if state.destroyed or not state.flight or now < state.impactAt then return nil end
	local target = state.flight
	state.flight = nil
	return target
end

-- Heat belongs to this turret. Only hits that damage champions add heat.
-- Other targets take their own fixed damage and cannot carry or refresh it.
function Rules.stacks(state: State, now: number): number
	return if now < state.expiresAt then state.stacks else 0
end
function Rules.heroDamage(base: number, count: number): number
	return math.round(base * ramp.Multipliers[math.clamp(count+1, 1, #ramp.Multipliers)])
end
function Rules.damage(state: State, kind: string, now: number, profile: Tier): number
	if kind == "Minion" then return profile.MinionDamage end
	if kind == "Hero" then return Rules.heroDamage(profile.HeroDamage, Rules.stacks(state,now)) end
	return profile.HeroDamage
end
function Rules.recordHit(state: State, kind: string, now: number)
	if state.destroyed or kind ~= "Hero" then return end
	state.stacks = math.min(Rules.stacks(state,now)+1, #ramp.Multipliers-1)
	state.expiresAt = now + ramp.Timeout
end
function Rules.destroy(state: State): boolean
	if state.destroyed then return false end
	state.destroyed = true; Rules.cancel(state); return true
end
function Rules.claimReward(state: State, enemyTeam: boolean): boolean
	if not state.destroyed or state.rewarded or not enemyTeam then return false end
	state.rewarded = true; return true
end
function Rules.recipient(attackingTeam: string, team: string, connected: boolean, active: boolean, eliminated: boolean): boolean
	return attackingTeam == team and connected and active and not eliminated
end
return Rules
