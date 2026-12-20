--!strict
-- An order can move the player into range. Only a separate combat request
-- can start an attack. No client decision extends a weapon's actual reach.
local Orders = {
	LockRadius = 36,
	HoldDelay = .14,
	Poll = .05,
	TapWindow = 1.35,
	ForceWindow = .45,
	StallWindow = .65,
}

function Orders.searchRadius(reach: number): number
	return math.min(Orders.LockRadius, math.max(22, reach + 14))
end

function Orders.gesture(distance: number, buttonWidth: number, elapsed: number, dragging: boolean, repeating: boolean, release: boolean): string
	if dragging or distance >= math.clamp(buttonWidth * .18, 11, 19) then
		return if release then "Lock" else "Aim"
	end
	if repeating then return if release then "Stop" else "Repeat" end
	if release then return "Tap" end
	-- Slow drags begin with a few pixels of motion before entering aim.
	-- Do not start a chase underneath the finger during that transition.
	if distance>4 and elapsed<.32 then return "Wait" end
	return if elapsed >= Orders.HoldDelay then "Hold" else "Wait"
end

-- Manual motion is in world space. A short forced follow is optional and
-- must not be renewed by each poll or by each swing of the same hold.
function Orders.motion(gap: number, reach: number, alignment: number?, force: boolean, elapsed: number): (boolean, boolean)
	if gap <= reach - .45 then return false, false end
	if alignment == nil then return true, false end
	if force and elapsed < Orders.ForceWindow then return true, false end
	return false, alignment < .3
end

function Orders.expired(now: number, started: number, held: boolean, stalledAt: number?): boolean
	return (not held and now - started >= Orders.TapWindow)
		or (stalledAt ~= nil and now - stalledAt >= Orders.StallWindow)
end

-- Stop at actual contact instead of running through a target with a large
-- root or a weapon whose physical box ends before MaxTargetDistance.
function Orders.stopDistance(reach: number, boxFront: number, radius: number, hand: boolean): number
	return (if hand then reach else math.min(reach, boxFront)) + math.max(0, radius)
end

-- Keep running through the final step while the opponent is moving
-- away. At equal speed, braking against a delayed position permanently
-- loses contact. This only changes the stopping point for ordinary walking.
function Orders.pursuitDistance(contact: number, running: boolean, speed: number): number
	if not running then return contact end
	-- Close to one body width when pursuing a running melee target.
	-- Leave room for one more movement sample before the next order poll.
	if contact <= 6 then return math.max(2.5, contact - speed * (.2 + Orders.Poll)) end
	return math.max(3, contact - math.min(3.25, speed * .2))
end

return table.freeze(Orders)
