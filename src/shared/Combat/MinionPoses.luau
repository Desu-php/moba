--!strict
-- All clocks are derived from the same contact timestamp as NpcStrike.
local Poses = { AttackDuration = .38, DeathDuration = .65 }

function Poses.interval(distance: number, visible: boolean, fighting: boolean): number
	if not visible then return .25 end
	-- Near the camera sample every frame. Do not quantize to a second 30 Hz clock.
	return if fighting or distance <= 85 then 0 else 1/30
end

function Poses.state(dead: boolean, stunned: boolean, disabled: boolean, speed: number,
	now: number, contact: number?, windup: number, delay: number, flightTime: number): (string, number, number, number)
	if dead then return "Dead", 0, 0, 0 end
	if stunned then return "Stun", 0, 0, 0 end
	if disabled then return "Idle", 0, 0, 0 end
	if contact then
		local elapsed = now - contact + windup
		local duration = math.min(delay, windup + Poses.AttackDuration)
		if elapsed >= 0 and elapsed < duration then
			local flight = math.min(windup * .5, flightTime)
			return "Attack", elapsed/duration, (windup-flight)/duration, flight
		end
	end
	return if speed > 1.2 then "Run" else "Idle", 0, 0, 0
end

function Poses.blend(dt: number, phase: number, strike: number): number
	local eased = 1 - math.exp(-18 * dt)
	if strike <= 0 then return eased end
	-- Blend out of the previous stride, then track the authored arc exactly.
	return math.max(eased, math.clamp(phase/(strike*.45), 0, 1))
end

function Poses.fall(phase: number): {[string]: {number}}
	local t = math.clamp(phase,0,1)
	local weight = t*t*(3-2*t)
	return {
		Root = {.15*weight,0,1.48*weight,-1.95*weight},
		Waist = {-.17,0,0}, Neck = {.18,0,0},
		LeftShoulder = {.34,0,-.38*weight}, RightShoulder = {.13,0,.5*weight},
		LeftKnee = {-.41,0,0}, RightKnee = {-.12,0,0},
	}
end

return table.freeze(Poses)
