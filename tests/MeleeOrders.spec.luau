--!strict
local Orders = require("../src/shared/Combat/MeleeOrders")
local cases = 0
local function expect(g: Orders.Gesture, x: number, y: number, elapsed: number, release: boolean, expected: string)
	local action = Orders.gesture(g, x, y, elapsed, release)
	assert(action == expected, string.format("at %.3f, (%g, %g): expected %s, got %s",elapsed,x,y,expected,action))
	cases += 1
end
assert(Orders.dragThreshold(48) == 11 and Orders.dragThreshold(120) == 19)
assert(Orders.dragThreshold(80,.75) < Orders.dragThreshold(80))
assert(Orders.dragThreshold(80,1.25) > Orders.dragThreshold(80))
for _,width in {48,62,72,82,104} do
	for _,fps in {30,60,120} do
		local step = 1/fps
		for _,scale in {.75,1,1.25} do
			local limit = Orders.dragThreshold(width,scale)
			local tap = Orders.newGesture(width,scale)
			expect(tap,0,0,step,false,"Wait")
			expect(tap,limit-.1,0,.08,true,"Tap")
			expect(Orders.newGesture(width,scale),0,-limit,.06,true,"Lock")
			local hold = Orders.newGesture(width,scale)
			expect(hold,2,1,Orders.MainHoldDelay-step,false,"Wait")
			expect(hold,2,1,Orders.MainHoldDelay,false,"Hold")
			expect(hold,4,0,.5,false,"Repeat")
			expect(hold,4,0,.55,true,"Stop")
			-- A sustained slide must never start an order under the finger.
			local slide = Orders.newGesture(width,scale)
			for frame = 1,math.floor((limit-.01)/step/12) do
				local t = frame * step
				expect(slide,t*12,0,t,false,"Wait")
			end
			local arrival = limit/12
			expect(slide,limit,0,arrival,false,"Aim")
			expect(slide,0,0,arrival+step,false,"Aim")
			expect(slide,0,-limit,arrival+step*2,true,"Lock")
			-- Crossing the threshold and returning to centre clears the lock.
			local back = Orders.newGesture(width,scale)
			expect(back,limit,limit,.04,false,"Aim")
			expect(back,0,limit-.1,.25,true,"Clear")
			-- Small drift is distinct from motion at a constant radius.
			local drift = Orders.newGesture(width,scale)
			expect(drift,5,0,.12,false,"Wait")
			expect(drift,5,0,.30,false,"Wait")
			expect(drift,0,5,.33,false,"Wait")
			expect(drift,0,5,.46,false,"Hold")
			expect(drift,-limit,0,.51,false,"Aim")
			expect(drift,-limit,0,.64,true,"Retarget")
			-- Even a drag first observed on release cannot duplicate a hold.
			local late = Orders.newGesture(width,scale)
			expect(late,0,0,.22,false,"Hold")
			expect(late,limit,0,.3,true,"Retarget")
		end
	end
end
-- Separate unit buttons neither lock nor inherit the main swipe sensitivity.
local farm = Orders.newGesture(nil,.75)
expect(farm,42,0,Orders.HoldDelay,false,"Hold")
expect(farm,42,0,.4,true,"Stop")
expect(Orders.newGesture(nil,1.25),42,0,.08,true,"Tap")
assert(Orders.searchRadius(6)>=18 and Orders.searchRadius(18)<=Orders.LockRadius)
assert(Orders.motion(18,6,nil,false,0), "auto approach without stick input")
assert(not Orders.motion(5,6,nil,false,0))
for _,alignment in {-1,-.5,0} do
	local moving,retreat=Orders.motion(18,6,alignment,false,0)
	assert(not moving and retreat)
	assert(Orders.motion(18,6,alignment,true,.1), "force-follow may temporarily override the stick")
	assert(not Orders.motion(18,6,alignment,true,Orders.ForceWindow))
end
assert(not Orders.expired(.2,0,false,nil))
assert(Orders.expired(Orders.TapWindow,0,false,nil))
assert(not Orders.expired(120,0,true,nil))
assert(Orders.expired(3,0,true,2))
assert(Orders.stopDistance(6,5,0,true)==6)
assert(Orders.stopDistance(18,16,0,false)==16)
assert(Orders.stopDistance(6,5,7,false)==12)
assert(Orders.pursuitDistance(6,false,17)==6)
assert(Orders.pursuitDistance(6,true,0)==6)
assert(Orders.pursuitDistance(6,true,17)==2.5)
assert(Orders.motion(2.45,Orders.pursuitDistance(6,true,17),nil,false,1), "finish closing on a delayed runner")
assert(not Orders.motion(2,Orders.pursuitDistance(6,true,17),nil,false,1), "stop at body contact")
assert(Orders.pursuitDistance(18,true,8)==16.4)
assert(Orders.pursuitDistance(18,true,80)==14.75)
print("PASS",cases,"gesture checks, override, pursuit timeout, contact distances")
