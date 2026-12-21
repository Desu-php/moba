--!strict

-- Pure state machine. No timers, Instances, network calls or client authority.
local Rules = require("./BasicAttackRules")
export type Mode = "Idle" | "Attacking" | "Stunned" | "Dead"
export type Profile = {
	read MeleeStyle: string?, read AttackCooldown: number, read InputBufferWindow: number, read HitDelay: number, read AttackDuration: number,
}
export type Attack = {
	id: number, requestId: number, step: number, startedAt: number,
	hitAt: number, endsAt: number, hitClaimed: boolean,
}
export type Buffer = { requestId: number, dueAt: number, expiresAt: number }
export type Fighter = {
	step: number, mode: Mode, lastAttackAt: number, nextAttackAt: number,
	holdUntil: number?, stunUntil: number, attackSerial: number, active: Attack?, buffered: Buffer?,
}

local CombatState = {}

function CombatState.new(): Fighter
	return {
		step = 0, mode = "Idle", lastAttackAt = 0, nextAttackAt = 0,
		stunUntil = 0, attackSerial = 0, active = nil, buffered = nil,
	}
end

function CombatState.Update(state: Fighter, now: number): boolean
	if state.mode == "Stunned" and not state.holdUntil and now >= state.stunUntil then
		state.mode = "Idle"
		state.stunUntil = 0
		return true
	end
	local attack = state.active
	if state.mode == "Attacking" and attack and now >= attack.endsAt then
		state.mode = "Idle"
		state.active = nil
		return true
	end
	return false
end

-- A ready action can still fail its target check. Inspect the gate before
-- running spatial queries or reserving cooldown, including on buffer expiry.
function CombatState.Gate(state: Fighter, profile: Profile, now: number): (string, string?)
	if state.mode == "Dead" or state.mode == "Stunned" then
		return "Rejected", state.mode
	end
	if state.buffered then
		return "Rejected", "BufferFull"
	end
	if now < state.nextAttackAt or state.mode == "Attacking" then
		local remaining = state.nextAttackAt - now
		if remaining > 0 and remaining <= profile.InputBufferWindow then
			return "Buffered", nil
		end
		return "Rejected", "Cooldown"
	end
	return "Ready", nil
end

-- Player commands and autonomous orders both own one contact and the entire
-- follow-through. The cooldown for the next order is a separate deadline.
function CombatState.BeginSwing(now: number, windup: number, duration: number, id: number, requestId: number, step: number): Attack
	return {
		id = id, requestId = requestId, step = step, startedAt = now,
		hitAt = now + windup, endsAt = now + duration, hitClaimed = false,
	}
end

function CombatState.Request(state: Fighter, profile: Profile, now: number, requestId: number, speedMultiplier: number?): (string, string?)
	CombatState.Update(state, now)
	local gate, reason = CombatState.Gate(state, profile, now)
	if gate == "Rejected" then return gate, reason end
	local speed = speedMultiplier or 1
	if speed ~= speed or speed <= 0 or speed == math.huge then return "Rejected", "InvalidSpeed" end
	if gate == "Buffered" then
		state.buffered = { requestId = requestId, dueAt = state.nextAttackAt, expiresAt = state.nextAttackAt + profile.InputBufferWindow }
		return gate, nil
	end
	local step = Rules.nextStep(profile.MeleeStyle, state.step, state.nextAttackAt, now)
	local interval, duration, windup = Rules.timing(profile, Rules.strike(profile.MeleeStyle, step), speed)
	state.step = step
	state.attackSerial += 1
	state.lastAttackAt = now
	state.nextAttackAt = now + interval
	state.mode = "Attacking"
	state.active = CombatState.BeginSwing(now, windup, duration, state.attackSerial, requestId, step)
	return "Started", nil
end

function CombatState.ClaimImpact(attack: Attack, now: number): Attack?
	if attack.hitClaimed or now < attack.hitAt or now >= attack.endsAt then
		return nil
	end
	attack.hitClaimed = true
	return attack
end

function CombatState.ClaimHit(state: Fighter, now: number): Attack?
	local attack = state.active
	if state.mode ~= "Attacking" or not attack then return nil end
	return CombatState.ClaimImpact(attack, now)
end

-- Sample once per server step from impact through follow-through. A contact (including
-- a dodge or a replacement technique) spends the swing before any damage callback.
function CombatState.ContactSample(state: Fighter, now: number, window: number): Attack?
	local attack = state.active
	if state.mode ~= "Attacking" or not attack or attack.hitClaimed then return nil end
	if now < attack.hitAt or now >= attack.endsAt or now > attack.hitAt + window then return nil end
	return attack
end

function CombatState.TakeBuffer(state: Fighter, now: number): (number?, boolean)
	local buffer = state.buffered
	if not buffer or now < buffer.dueAt then
		return nil, false
	end
	state.buffered = nil
	return buffer.requestId, now <= buffer.expiresAt and state.mode == "Idle"
end

function CombatState.Stun(state: Fighter, now: number, duration: number, _interrupt: boolean)
	if state.mode == "Dead" then
		return
	end
	state.step = 0
	state.mode = "Stunned"
	state.active = nil
	state.buffered = nil
	-- Overlap replaces the deadline, rather than stacking durations or old timers.
	state.stunUntil = math.max(state.stunUntil, now + duration)
	state.nextAttackAt = math.max(state.nextAttackAt, state.stunUntil)
end

function CombatState.Kill(state: Fighter)
	state.step = 0
	state.mode = "Dead"
	state.lastAttackAt = 0
	state.nextAttackAt = 0
	state.stunUntil = 0
	state.active = nil
	state.buffered = nil
end

return CombatState
