--!strict
local Orders = require("../src/shared/Combat/MeleeOrders")
local cases = 0
for _,width in {48,62,72,82,104} do
	for _,fps in {30,60,120} do
		local step = 1/fps
		assert(Orders.gesture(0,width,step,false,false,false)=="Wait")
		assert(Orders.gesture(3,width,.08,false,false,true)=="Tap")
		assert(Orders.gesture(2,width,Orders.HoldDelay+step,false,false,false)=="Hold")
		assert(Orders.gesture(4,width,1,false,true,false)=="Repeat")
		assert(Orders.gesture(4,width,1,false,true,true)=="Stop")
		assert(Orders.gesture(8,width,.17,false,false,false)=="Wait")
		assert(Orders.gesture(32,width,.04,false,false,false)=="Aim")
		assert(Orders.gesture(32,width,1,false,true,false)=="Aim")
		assert(Orders.gesture(3,width,1,true,false,true)=="Lock")
		assert(Orders.gesture(34,width,1,true,true,true)=="Lock")
		cases+=10
	end
end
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
