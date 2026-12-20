--!strict
local Map = require("../src/client/Controllers/TacticalMapRules")
local Layout = require("../src/client/Controllers/HUDLayout")
local Stick = require("../src/client/Controllers/TouchMovement")
local Config = require("../src/shared/Config/CameraConfig")
local Plan = require("../src/shared/Game/MapSceneryPlan")

local n = 0
local function near(a: number, b: number)
	assert(math.abs(a-b)<1e-6)
	n += 1
end
for _, depth in {Plan.Depth,174} do
	for _, red in {false,true} do
		local plot = Map.plot(Plan.Width,depth,Config.Yaw,red)
		local u,v = Map.project(plot, if red then 345 else -345, 0)
		assert(u < .5 and v > .5)
		for _, x in {-Plan.Width/2,Plan.Width/2} do
			for _, z in {-depth/2,depth/2} do
				local a,b = Map.project(plot,x,z)
				assert(a>=-1e-6 and b>=-1e-6 and a<=1+1e-6 and b<=1+1e-6)
			end
		end
		for _,lane in if depth == Plan.Depth then {"Top","Mid","Bottom"} else {"Mid"} do
			for _,p in Plan.Routes[lane] do
				local a,b = Map.project(plot,p[1],p[2])
				local x,z = Map.unproject(plot,a,b)
				near(x,p[1])
				near(z,p[2])
			end
		end
		local x,z = Map.unproject(plot,-10,40)
		local a,b = Map.project(plot,x,z)
		near(a,0)
		near(b,1)
	end
end
for _, screen in {{520,250},{568,320},{812,375},{1024,768},{1920,1080}} do
	local w,h = screen[1],screen[2]
	local strip = Layout.matchStrip(w,h,true,5)
	local top = math.max(58,strip.y+strip.height+5)
	local size = Map.size(w,h,true)
	assert(size >= 60 and size + top < h-1.15*Stick.diameter(w,h))
end
print("PASS TacticalMap",n,"projection checks, two sides, two arenas and five touch layouts")
