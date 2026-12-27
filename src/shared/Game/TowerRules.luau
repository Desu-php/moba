--!strict
local Config = require("../Config/TowerConfig")
export type Target = {kind: string}
export type State = {
	target: Target?, shot: Target?, readyAt: number, contactAt: number,
	deaggroAt: number, destroyed: boolean, rewarded: boolean,
}
local Rules = {}
function Rules.new(): State
	return {target=nil, shot=nil, readyAt=0, contactAt=0, deaggroAt=0, destroyed=false, rewarded=false}
end

function Rules.cancel(state: State)
	state.target, state.shot = nil, nil
	state.readyAt, state.contactAt, state.deaggroAt = 0, 0, 0
end

-- All current combat units are in one class. Evaluate threats only at acquisition.
function Rules.rank(kind: string, attackingTower: boolean, attackingAlly: boolean): number?
	if not Config.Targets[kind] then return nil end
	return if attackingTower then 1 elseif attackingAlly then 2 else 3
end

function Rules.protects(distance: number, radius: number): boolean
	return distance <= radius * Config.ProtectionRatio
end

function Rules.better(rank: number, distance: number, order: number,
	bestRank: number, bestDistance: number, bestOrder: number): boolean
	if rank ~= bestRank then return rank < bestRank end
	if math.abs(distance-bestDistance) > .001 then return distance < bestDistance end
	return order < bestOrder
end

function Rules.release(state: State)
	state.target, state.shot = nil, nil
	state.contactAt = 0
end

function Rules.focus(state: State, target: Target, defending: boolean): boolean
	if state.destroyed or not Config.Targets[target.kind] or state.target == target then return false end
	if state.target and not defending then return false end
	-- Simultaneous divers cannot keep resetting the same windup forever.
	if state.shot then state.shot = target end
	state.target = target
	return true
end

function Rules.redirect(state: State, target: Target, now: number, distance: number, original: number): boolean
	if not state.target or now < state.deaggroAt or distance >= original then return false end
	if not Rules.focus(state,target,true) then return false end
	state.deaggroAt = now + Config.DeaggroCooldown
	return true
end

function Rules.begin(state: State, now: number): boolean
	if state.destroyed or not state.target or state.shot or now < state.readyAt then return false end
	state.shot = state.target
	state.contactAt = now + Config.Windup
	return true
end

-- Only a released attack consumes recovery. Flights are independent of the next windup.
function Rules.launch(state: State, now: number): Target?
	if state.destroyed or not state.shot or now < state.contactAt then return nil end
	local target = state.shot
	state.shot = nil
	state.readyAt = now + Config.AttackInterval - Config.Windup
	return target
end

function Rules.step(position: Vector3, destination: Vector3, speed: number, dt: number): (Vector3, boolean)
	local offset = destination - position
	local travel = speed * math.max(dt,0)
	if offset.Magnitude <= travel then return destination,true end
	return position + offset.Unit * travel,false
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
