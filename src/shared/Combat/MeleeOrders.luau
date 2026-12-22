--!strict
-- An order can move the player into range. Only a separate combat request
-- can start an attack. No client decision extends a weapon's actual reach.
local Orders = {
	LockRadius = 36,
	HoldDelay = .14,
	MainHoldDelay = .18,
	Poll = .05,
	TapWindow = 1.35,
	ForceWindow = .45,
	StallWindow = .65,
}

function Orders.searchRadius(reach: number): number
	return math.min(Orders.LockRadius, math.max(22, reach + 14))
end

function Orders.dragThreshold(buttonWidth: number, scale: number?): number
	return math.clamp(buttonWidth * .18, 11, 19) * math.clamp(scale or 1, .75, 1.25)
end

-- Freeze the threshold for this finger. Farm and Siege have no swipe gesture.
export type Gesture = {
	threshold: number?, repeating: boolean, dragging: boolean,
	movedAt: number?, x: number, y: number,
}

function Orders.newGesture(buttonWidth: number?, scale: number?): Gesture
	return {
		threshold = if buttonWidth then Orders.dragThreshold(buttonWidth,scale) else nil,
		repeating = false, dragging = false, movedAt = nil, x = 0, y = 0,
	}
end

function Orders.gesture(g: Gesture, x: number, y: number, elapsed: number, release: boolean): string
	local threshold = g.threshold
	local distance2 = x*x + y*y
	if threshold and (g.dragging or distance2 >= threshold*threshold) then
		g.dragging = true
		if not release then return "Aim" end
		if distance2 < threshold*threshold then return "Clear" end
		-- A hold already issued an attack order. Its swipe only changes focus.
		return if g.repeating then "Retarget" else "Lock"
	end
	if g.repeating then return if release then "Stop" else "Repeat" end
	if release then return "Tap" end
	-- A moving finger may still be aiming even after the usual hold delay.
	-- A small shift followed by a stationary thumb must still start a hold.
	if threshold then
		local dx,dy = x-g.x,y-g.y
		if dx*dx + dy*dy >= 1 - 1e-5 then -- one pixel, including diagonal rounding
			-- Two successive steps outwards can reveal a slow swipe even
			-- within the four-pixel allowance for initial thumb placement.
			local outward = g.x*dx + g.y*dy > 0
			if g.movedAt or distance2 > 16 or outward then g.movedAt = elapsed end
			g.x,g.y = x,y
		end
		if g.movedAt and (elapsed < .32 or elapsed-g.movedAt < .12) then return "Wait" end
	end
	if elapsed < (if threshold then Orders.MainHoldDelay else Orders.HoldDelay) then return "Wait" end
	g.repeating = true
	return "Hold"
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
