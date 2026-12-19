--!strict
local Touch = require("../src/client/Controllers/TouchMovement")
local Camera = require("../src/shared/Combat/CombatCameraRules")

for _, viewport in {{568,320},{667,375},{760,360},{812,354},{932,430},{1024,768},{1366,1024}} do
	local width, height = viewport[1], viewport[2]
	local diameter = Touch.diameter(width,height)
	assert(diameter*1.15 < width*.23, "stick obscures the item belt")
	assert(diameter*1.68 < height*.55, "stick obscures the battlefield")
	local radius = diameter*.32
	local dx, dy = Touch.axes(radius*.08, radius*.075, radius)
	assert(dx == 0 and dy == 0)
	dx, dy = Touch.axes(radius*.5,0,radius)
	assert(dx > 0 and dx < .5 and dy == 0)
	dx, dy = Touch.axes(2*radius,-2*radius,radius)
	assert(math.abs(dx*dx+dy*dy-1) < 1e-6 and dx == -dy)
	local x,z = Camera.worldMove(dx, dy, math.rad(-45))
	local rx,rz = Camera.worldMove(dx, dy, math.rad(-45)+math.pi)
	assert(math.abs(x+rx) < 1e-6 and math.abs(z+rz) < 1e-6)
	assert(math.abs(z) < 1e-6 and x > .999)
end
print("Touch movement: 7 viewports, dead zone, partial tilt, diagonal clamp and both teams passed")
