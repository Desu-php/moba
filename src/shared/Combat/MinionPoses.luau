--!strict
-- Pure choreography, radians. Server hit timestamps are the only attack trigger.
export type Pose = { [string]: { number } }
local Poses = { BowTurn = 1.36, HandReach = 1.57, AttackDuration = .38, DeathDuration = .65, NearDistance = 85, FarDistance = 220 }
function Poses.State(dead: boolean, stunned: boolean, disabled: boolean, speed: number, now: number, attackAt: number?): (string, number)
	if dead then return "Dead", 0 end
	if stunned then return "Stun", 0 end
	if disabled then return "Idle", 0 end
	if attackAt and now >= attackAt and now - attackAt < Poses.AttackDuration then return "Attack", (now - attackAt) / Poses.AttackDuration end
	return if speed > 1.2 then "Run" else "Idle", 0
end
function Poses.Interval(distance: number, visible: boolean): number
	if not visible or distance > Poses.FarDistance then return .25 end
	return if distance > Poses.NearDistance then .1 else 1 / 30
end
-- The custom six-joint rig uses Y for yaw and local -Y along each arm.
-- Keep the forward hand and server launch point on the same shoulder arc.
function Poses.AimPitch(height: number, distance: number): number
	return math.clamp(math.atan2(height - .75, math.max(.1, distance - 1.5 * math.sin(Poses.BowTurn))), -.72, .72)
end
function Poses.LaunchOffset(pitch: number): (number, number, number)
	return -1.5 * math.cos(Poses.BowTurn), .75 + Poses.HandReach * math.sin(pitch),
		-1.5 * math.sin(Poses.BowTurn) - Poses.HandReach * math.cos(pitch)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x*x*(3-2*x)
end
function Poses.Windup(ranged: boolean, remaining: number): number
	if ranged then return smooth(1 - remaining / .58) end
	return smooth(1 - (remaining - .12) / .26)
end

function Poses.Sample(state: string, time: number, phase: number, ranged: boolean, zetsu: boolean,
	windup: number?, pitch: number?, step: number?, alternate: boolean?, swing: number?): (Pose, number, number)
	local breath = math.sin(time * 2.6) * .025
	local aim = pitch or 0
	local lift, advance = 0, 0
	local pose: Pose = {
		RootJoint = { -.08 + breath, if ranged then -.38 else -.21, 0 },
		Neck = { .08 - breath + aim, if ranged then .38 else .21, 0 },
		["Left Shoulder"] = { if ranged then 1.02 else .74, if ranged then .27 else -.24, -.13 },
		["Right Shoulder"] = { if ranged then .52 else .38, .35, .12 },
		["Left Hip"] = { .24, .13, -.13 }, ["Right Hip"] = { -.06, -.13, .13 },
	}
	if state == "Dead" then
		local fall = smooth(phase)
		pose.RootJoint = { .15 * fall, 0, 1.45 * fall }
		pose.Neck = { .3 * fall, 0, 0 }
		pose["Left Shoulder"] = { .2, 0, -.45 * fall }
		pose["Right Shoulder"] = { .2, 0, .45 * fall }
		lift = -1.7 * fall
	elseif state == "Stun" then
		pose.RootJoint = { -.28, 0, .06 }
		pose.Neck = { -.23, 0, -.1 }
		pose["Left Shoulder"] = { .24, 0, -.18 }
		pose["Right Shoulder"] = { .24, 0, .18 }
	elseif state == "Run" then
		local cycle = step or time * 12
		local stride, passing = math.sin(cycle), math.cos(cycle)
		local lean = if zetsu then .33 else .24
		lift = .13 * passing * passing - .045
		pose.RootJoint = { -lean, -.16 * stride, .045 * passing }
		pose.Neck = { lean - .04, .16 * stride, -.03 * passing }
		pose["Left Hip"] = { lean + stride * .71, .04, -.05 }
		pose["Right Hip"] = { lean - stride * .71, -.04, .05 }
		pose["Left Shoulder"] = if ranged then { 1.23 - stride * .13, .1, -.42 }
			else { -.27 - stride * .62, -.18, -.21 }
		pose["Right Shoulder"] = { -.23 + stride * .62, .18, .21 }
	elseif state == "Attack" or (windup or 0) > 0 then
		-- The hit is immediate. Hold contact for network latency, then follow through.
		-- Prepare the next stroke only while the server is still engaging a target.
		local hit = state == "Attack"
		local intoStrike = if ranged then 0 else smooth(swing or 0)
		local load = if hit then 0 else (windup or 0) * (1 - intoStrike)
		local contact = if hit then 1 - smooth((phase - .22) / .78) else intoStrike
		local follow = if hit then smooth((phase - .09) / .36) * (1 - smooth((phase - .45) / .55)) else 0
		local weight = contact + load
		if ranged then
			local turn = .38 + (Poses.BowTurn - .38) * weight
			local lean = -.08 * (1-weight) + .08 * follow
			pose.RootJoint = { lean, -turn, 0 }
			pose.Neck = { aim - lean, turn, 0 }
			pose["Left Shoulder"] = { 1.02 + (math.pi/2 + aim - 1.02) * weight + .09 * follow,
				.27 + (Poses.BowTurn - .27) * weight, -.13 * (1-weight) }
			pose["Right Shoulder"] = { .52 + (1.19 - aim*.38)*weight, .35 + .64*weight - .45*follow, .12 * (1-weight) + .32*follow }
			pose["Left Hip"] = { .24 - .18*weight, .13 + .44*weight, -.13 - .15*weight }
			pose["Right Hip"] = { -.06, -.13, .13 + .15*weight }
		else
			local side = if zetsu and alternate then -1 else 1
			local sweep = if alternate and not zetsu then -1 else 1
			local yaw = -.21 + side * (-.52*load + (if side == 1 then .89 else .47)*contact + .16*follow)
			local lean = -.08 + .16*load - .25*contact - .08*follow
			pose.RootJoint = { lean, yaw, side * (.11*load - .12*follow) }
			pose.Neck = { aim - lean, -yaw, 0 }
			lift = -.11 * load - .16 * contact
			advance = .17 * load - .52 * contact
			local strike = if side == 1 then "Right Shoulder" else "Left Shoulder"
			local guard = if side == 1 then "Left Shoulder" else "Right Shoulder"
			local base = pose[strike]
			pose[strike] = { base[1] * (1-weight) + (1.92 + aim)*contact + (2.38 + .46*sweep)*load - .86*follow,
				base[2]*(1-weight) + side * (.23*contact - .48*sweep*load + .51*sweep*follow),
				base[3]*(1-weight) + side * (.76*load + .18*contact) }
			pose[guard][1] += .47*load - .82*contact
			pose["Left Hip"] = { .24 + .47*contact - .12*load, .13 - .25*contact, -.13 }
			pose["Right Hip"] = { -.06 - .24*contact + .26*load, -.13, .13 }
		end
	end
	return pose, lift, advance
end
return table.freeze(Poses)
