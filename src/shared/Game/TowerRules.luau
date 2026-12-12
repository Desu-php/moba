--!strict
export type Candidate = { id: number, kind: string, distance: number, valid: boolean }
local Config = require("../Config/TowerConfig")
local ramp = Config.HeroRamp
type Threat = { rank: number, expires: number }
export type State = {
	target: number?, aggro: number?, threats: { [number]: Threat }, readyAt: number,
	shot: number?, contactAt: number, destroyed: boolean, rewarded: boolean,
	lastHero: number?, stacks: number, expiresAt: number,
}
local Rules = {}
function Rules.new(): State
	return { target = nil, aggro = nil, threats = {}, readyAt = 0, shot = nil, contactAt = 0,
		destroyed = false, rewarded = false, lastHero = nil, stacks = 0, expiresAt = 0 }
end
local function clearRamp(state: State)
	state.lastHero = nil
	state.stacks = 0
	state.expiresAt = 0
end
function Rules.cancel(state: State)
	state.target = nil; state.shot = nil; state.aggro = nil
	table.clear(state.threats)
	clearRamp(state)
end

-- Only successful damage advances the next shot. Never carry a bonus across victims.
local function stacks(state: State, target: number, now: number): number
	return if target == state.lastHero and now < state.expiresAt then state.stacks else 0
end
function Rules.heroDamage(base: number, count: number): number
	return math.round(base * (1 + math.min(count, ramp.MaxStacks) * ramp.PerHit))
end
function Rules.damage(state: State, target: number, kind: string, now: number, profile: typeof(Config.Tiers[1]), neutral: boolean?): number
	if kind == "Minion" then return if neutral then profile.NeutralDamage else profile.MinionDamage end
	if kind == "Hero" then return Rules.heroDamage(profile.HeroDamage, stacks(state, target, now)) end
	return profile.HeroDamage
end
function Rules.recordHit(state: State, target: number, kind: string, now: number)
	if kind ~= "Hero" then clearRamp(state); return end
	state.stacks = math.min(stacks(state, target, now) + 1, ramp.MaxStacks)
	state.lastHero = target
	state.expiresAt = now + ramp.Timeout
end

-- Keep all recent attackers, but never let two heroes cancel each other's windups.
function Rules.aggress(state: State, attacker: number, kind: string, now: number)
	local rank = Config.DefensePriority[kind]
	if state.destroyed or not rank then return end
	local locked = state.aggro and state.threats[state.aggro]
	state.threats[attacker] = { rank = rank, expires = now + Config.AggroDuration }
	if locked and now < locked.expires and locked.rank <= rank then return end
	state.aggro = attacker
	if state.shot and state.shot ~= attacker then
		state.shot = nil
		state.readyAt = math.min(state.readyAt, now)
	end
end

function Rules.choose(state: State, candidates: { Candidate }, now: number, priority: { [string]: number }, allowSummons: boolean): number?
	if state.destroyed then return nil end
	for id, threat in state.threats do
		-- A fighter outside the range query is no longer an eligible threat.
		local present = false
		if now < threat.expires then
			for _, candidate in candidates do
				if candidate.id == id then present = true; break end
			end
		end
		if not present then state.threats[id] = nil end
	end
	local best: Candidate? = nil
	local threatTarget: Candidate? = nil
	local defenseRank = math.huge
	for _, candidate in candidates do
		local rank = priority[candidate.kind]
		if not candidate.valid or not rank or (candidate.kind == "Summon" and not allowSummons) then
			state.threats[candidate.id] = nil
			continue
		end
		local threat = state.threats[candidate.id]
		if threat and (threat.rank < defenseRank or (threat.rank == defenseRank and candidate.id == state.aggro)) then
			threatTarget = candidate
			defenseRank = threat.rank
		end
		local previous = best
		if not previous or rank < priority[previous.kind]
			or (rank == priority[previous.kind] and (candidate.distance < previous.distance - 0.001
				or (math.abs(candidate.distance - previous.distance) <= 0.001 and
					(candidate.id == state.target or (previous.id ~= state.target and candidate.id < previous.id))))) then best = candidate end
	end
	state.aggro = if threatTarget then threatTarget.id else nil
	return state.aggro or (if best then best.id else nil)
end
function Rules.begin(state: State, target: number, now: number, windup: number, interval: number): boolean
	if state.destroyed or state.shot or now < state.readyAt then return false end
	state.target = target; state.shot = target; state.contactAt = now + windup; state.readyAt = now + interval; return true
end
function Rules.contact(state: State, now: number, targetValid: boolean, inProgress: boolean): number?
	if state.destroyed or not inProgress or not targetValid then
		if state.shot then state.threats[state.shot] = nil end
		if state.shot == state.aggro then state.aggro = nil end
		state.shot = nil
		return nil
	end
	if not state.shot or now < state.contactAt then return nil end
	local target = state.shot; state.shot = nil; return target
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
