--!strict
local Rules = require("../src/shared/Combat/CombatCameraRules")
local Config = require("../src/shared/Config/CameraConfig")
local count = 0
local function check(value: boolean) assert(value); count += 1 end
check(Rules.alpha(0, 1 / 60) == 1)
check(Rules.alpha(25, 0) == 0)
-- Follow response is frame-rate independent for a fixed endpoint.
local remaining30 = (1 - Rules.alpha(Config.Smoothing, 1 / 30)) ^ 30
local remaining144 = (1 - Rules.alpha(Config.Smoothing, 1 / 144)) ^ 144
check(math.abs(remaining30 - remaining144) < 1e-10)
for _, input in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
	local x, z = Rules.move(input[1], input[2])
	check(math.abs(x * x + z * z - 1) < 1e-10)
end
local x, z = Rules.move(0, 0); check(x == 0 and z == 0)
x, z = Rules.move(0, -1); check(x == 0 and z == -1)
check(Rules.canControl(true, false, false, false))
check(not Rules.canControl(false, false, false, false))
for blocked = 1, 3 do
	check(not Rules.canControl(true, blocked == 1, blocked == 2, blocked == 3))
end

local function near(a: number, b: number) check(math.abs(a-b) < 1e-6) end
-- The travel view can pan continuously beyond the normal Alt preview.
local function edge(px: number, py: number, expectedX: number, expectedZ: number)
	local right, back = Rules.edgePan(px,py,1280,720,Config.TravelEdge)
	near(right,expectedX)
	near(back,expectedZ)
end
edge(640,360,0,0)
edge(-1,0,0,0)
edge(1280,719,0,0)
edge(1279,-1,0,0)
edge(0,720,0,0)
edge(0,360,-1,0)
edge(1279,360,1,0)
edge(640,0,0,-1)
edge(640,719,0,1)
edge(Config.TravelEdge/2,360,-.5,0)
edge(1279,0,math.sqrt(.5),-math.sqrt(.5))
for _, fps in {30,60,144} do
	local step = Rules.travelStep(Config.TravelSpeed, Config.Distance, Config.Distance, 1/fps)
	near(step * fps, Config.TravelSpeed)
	check(step * fps > Config.ScoutRange)
end
near(Rules.travelStep(100,120,60,.05),10)
near(Rules.travelStep(100,60,60,2),10)
near(Rules.travelStep(100,60,60,-1),0)
for _, side in {1,-1} do
	local yaw = math.rad(Config.Yaw) + (if side < 0 then math.pi else 0)
	local wx, wz = Rules.worldMove(0, -1, yaw)
	local dx, dz = Rules.worldMove(1, 0, yaw)
	near(wx*dx + wz*dz, 0)
	near(wx*wx + wz*wz, 1)
	near(dx*dx + dz*dz, 1)
	for _, input in {{1,0}, {-1,0}, {0,-1}, {0,1}, {1,-1}, {-1,1}, {0,0}} do
		local mx, mz = Rules.worldMove(input[1], input[2], yaw)
		local right, back = Rules.move(input[1],input[2])
		near(mx*dx + mz*dz, right)
		near(mx*wx + mz*wz, -back)
	end
	local along, across = Rules.worldMove(1,-1,yaw)
	near(along,side)
	near(across,0)
end
check(Config.Depression > Config.FieldOfView/2)
check(Config.MinimumDistance < Config.Distance and Config.Distance < Config.MaximumDistance)
local phone = Config.Touch
check(phone.Distance == 50 and phone.Distance < Config.MinimumDistance)
check(phone.Depression < Config.Depression and phone.Depression > Config.FieldOfView/2)
for _, d in {phone.Distance, phone.Distance * Config.LargeFormScale, phone.Distance * Config.KuramaScale} do
	local h = Rules.lift(d, Config.FieldOfView, phone.HeroScreenY)
	near(.5 - h/(2*d*math.tan(math.rad(Config.FieldOfView)/2)), phone.HeroScreenY)
end
for _, d in {Config.MinimumDistance, Config.Distance, Config.MaximumDistance * Config.KuramaScale} do
	local h = Rules.lift(d,Config.FieldOfView,Config.HeroScreenY)
	near(.5 - h/(2*d*math.tan(math.rad(Config.FieldOfView)/2)), Config.HeroScreenY)
	check(Config.HeroScreenY > .35 and Config.HeroScreenY < .5)
end
near(assert(Rules.planeDistance(64, -.8, 4)), 75)
check(Rules.planeDistance(64,0,4)==nil)
check(Rules.planeDistance(64,.2,4)==nil)
check(Rules.planeDistance(4,-.8,64)==nil)
check(phone.TravelDistance > phone.Distance * 2)
check(Config.TravelDistance > Config.MaximumDistance)
check(Config.TravelMin < Config.TravelDistance and Config.TravelDistance < Config.TravelMax)
for _,threshold in {phone.DragThreshold, Config.DragThreshold} do
	check(not Rules.dragging(false,threshold-1,0,threshold))
	check(Rules.dragging(false,0,-threshold,threshold))
	check(Rules.dragging(false,threshold*.8,threshold*.8,threshold))
	check(Rules.dragging(true,0,0,threshold))
end
for _,height in {360, 390, 768, 1080} do
	for _,zoom in {phone.Distance,phone.TravelDistance,Config.TravelDistance} do
		local pitch = Config.TravelDepression
		local xPan, zPan = Rules.panDelta(height/2,-height/2,height,zoom,Config.FieldOfView,pitch,1)
		near(-xPan,zoom * math.tan(math.rad(Config.FieldOfView/2)))
		near(-xPan,zPan * math.sin(math.rad(pitch)))
		local dx, dz = Rules.panDelta(-height/2,height/2,height,zoom,Config.FieldOfView,pitch,1)
		near(dx+xPan,0)
		near(dz+zPan,0)
	end
end
print("PASS CombatCamera: " .. count .. " checks for both teams, travel, movement, cursor, framing and modal UI")
