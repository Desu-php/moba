--!strict
local Map = require("../src/client/Controllers/TacticalMapRules")
local Layout = require("../src/client/Controllers/HUDLayout")
local Stick = require("../src/client/Controllers/TouchMovement")
local Config = require("../src/shared/Config/CameraConfig")
local Plan = require("../src/shared/Game/MapSceneryPlan")
local Valley = require("../src/shared/Game/ValleyPlan")

local n = 0
local function near(a: number, b: number)
	assert(math.abs(a-b)<1e-6)
	n += 1
end
for _, classic in {true,false} do
	local width = if classic then Plan.Width else Valley.Width
	local depth = if classic then Plan.Depth else Valley.Depth
	for _, red in {false,true} do
		local plot = Map.plot(width,depth,Config.Yaw,red)
		local core = if classic then 345 else Valley.FortressX - 11.2
		local u,v = Map.project(plot, if red then core else -core, 0)
		assert(u >= 0 and u < .5 and v > .5 and v <= 1)
		local function roundTrip(px: number,pz: number)
			local a,b = Map.project(plot,px,pz)
			assert(a>=-1e-6 and b>=-1e-6 and a<=1+1e-6 and b<=1+1e-6)
			local x,z = Map.unproject(plot,a,b)
			near(x,px)
			near(z,pz)
		end
		for _, x in {-width/2,width/2} do
			for _, z in {-depth/2,depth/2} do roundTrip(x,z) end
		end
		if classic then
			for _,route in Plan.Routes do
				for _,p in route do roundTrip(p[1],p[2]) end
			end
		else
			for _,p in Valley.Route do roundTrip(p[1],p[2]) end
			for _,p in Valley.Covers do roundTrip(p[1],p[2]) end
			for _,p in Valley.Towers do roundTrip(p[1],p[3]) end
			for _,p in Valley.Edge do
				roundTrip(p[1],p[2])
				roundTrip(p[1],-p[2])
			end
			-- Dragging through blank corners must keep Kamui and scouting
			-- in the playable corridor, including the wide courtyards.
			for i=0,20 do
				for j=0,20 do
					local rawX,rawZ = Map.unproject(plot,i/20,j/20)
					local x,z = Valley.clamp(rawX,rawZ,2)
					assert(math.abs(x)<=Valley.Width/2-2 and math.abs(z)<=Valley.halfWidth(x)-2+1e-6)
					roundTrip(x,z)
				end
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
