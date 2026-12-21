--!nonstrict
-- Standalone Luau CLI. Compare every projected scanline to an independent
-- per-pixel ray/plane intersection, including on the non-EditableImage path.
local Fog = require("../src/client/Controllers/FogOfWar")
local Config = require("../src/shared/Config/CameraConfig")
local Rules = require("../src/shared/Combat/CombatCameraRules")
local Valley = require("../src/shared/Game/ValleyPlan")
local V = vector.create
local floorY = 33
local function view(side, preset, center, distance, aspect, lift)
	local pitch = math.rad(preset.Depression)
	local yaw = math.rad(Config.Yaw)
	local right = V(math.cos(yaw),0,-math.sin(yaw))*side
	local forward = V(-math.sin(yaw),0,-math.cos(yaw))*side
	local look = forward*math.cos(pitch)-V(0,math.sin(pitch),0)
	local up = forward*math.sin(pitch)+V(0,math.cos(pitch),0)
	local y = math.tan(math.rad(Config.FieldOfView)/2)
	return {x=y*aspect,y=y,frame={Position=center-look*distance-up*(lift or 0),RightVector=right,LookVector=look,UpVector=up}}
end

local function check(camera,sources,width,height)
	local pixels = buffer.create(width*height*4)
	local shaded = Fog.raster(pixels,width,height,camera,floorY,sources)
	local frame = camera.frame
	local matched = 0
	for y=0,height-1 do
		for x=0,width-1 do
			local dir = frame.LookVector + frame.RightVector*((2*x+1)/width-1)*camera.x
				+ frame.UpVector*(1-(2*y+1)/height)*camera.y
			local point = frame.Position + dir*((floorY-frame.Position.Y)/dir.Y)
			local expected = 255
			for _,source in sources do
				local d = (point-source.position)*V(1,0,1)
				local r = source.radius
				local edge = math.min(8,r*.35)
				local t = math.clamp((vector.dot(d,d)-(r-edge)^2)/(4*r*edge),0,1)
				expected = math.min(expected,math.floor(t*t*(3-2*t)*255))
			end
			local alpha = if shaded then buffer.readu8(pixels,(y*width+x)*4+3) else 0
			assert(math.abs(alpha-expected)<=1,string.format("x=%d y=%d expected=%d got=%d",x,y,expected,alpha))
			matched+=1
		end
	end
	return matched
end

local origin = V(0,floorY,0)
local sources = {
	{position=V(0,36,0),radius=85},
	{position=V(66,40,-98),radius=63},
	{position=V(-84,60,90),radius=18},
	{position=V(435,37,-208),radius=85},
}
local matched = 0
for _,side in {1,-1} do
	-- Keep the source fixed as the view crosses the river. An inspection
	-- of the enemy tower must not grant vision around that tower.
	local own = if side==1 then Valley.Towers.Blue else Valley.Towers.Red
	local tower = V(own[1],floorY+3,own[3])
	local sight = {{position=tower,radius=85}}
	local travel = {Depression=Config.TravelDepression}
	for _,preset in {Config.Touch,Config} do
		local lift = Rules.lift(preset.Distance,Config.FieldOfView,preset.HeroScreenY)
		local aspect = if preset==Config.Touch then 812/375 else 16/9
		for _,pair in {{19,32},{80,44}} do
			local w,h = pair[1],pair[2]
			matched += check(view(side,preset,tower,preset.Distance,aspect,lift),sight,w,h)
			matched += check(view(side,travel,V(0,tower.Y,0),preset.TravelDistance,aspect),sight,w,h)
			matched += check(view(side,preset,V(-tower.X,tower.Y,-tower.Z),preset.Distance,aspect,lift),sight,w,h)
			matched += check(view(side,preset,origin,50,1.7),sources,w,h)
			matched += check(view(side,preset,origin,190,2.2),sources,w,h)
			matched += check(view(side,preset,V(-45,36,80),118,16/9),sources,w,h)
			matched += check(view(side,preset,V(310,37,-202),165,4/3),sources,w,h)
			matched += check(view(side,preset,origin,79,16/9),{},w,h)
		end
	end
end

-- The same camera-right coordinate, a duplicate location, and a wave
-- sandwiched between two closer allies stress the nearest-source boundaries.
local pack = {}
for _,p in {{-40,40},{-40,40},{-28,28},{16,-16},{0,3},{5,-28},{6,-25},{28,-43},{65,-25}} do
	table.insert(pack,{position=V(p[1],36,p[2]),radius=62})
end
for _,side in {1,-1} do
	matched += check(view(side,Config.Touch,V(0,36,0),185,2.1),pack,80,44)
end

local function sample(dense)
	local crowd = {}
	for i=1,150 do
		table.insert(crowd,{position=if dense then V(i%10,36,i%15) else V(i%15*52-360,36,math.floor(i/15)*55-245),radius=85})
	end
	local pixels = buffer.create(80*44*4)
	local frames = 90
	local start = os.clock()
	local checksum = 0
	for i=1,frames do
		local c = view(1,Config.Touch,V(i-45,36,0),185,2.1)
		if Fog.raster(pixels,80,44,c,floorY,crowd) then checksum+=buffer.readu8(pixels,i*4+3) end
	end
	print(string.format("FogOfWar 150 sources, %s, %.3f ms/mask, checksum %d",
		if dense then "clustered" else "spread",(os.clock()-start)*1000/frames,checksum))
end
sample(false)
sample(true)
print("PASS FogOfWar",matched,"pixels, mirrored cameras, mixed radii, overlaps, pan, zoom and fallback")
