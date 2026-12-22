--!strict
local Plan = require("../src/shared/Game/ValleyPlan")
local Classic = require("../src/shared/Game/MapSceneryPlan")
local Minions = require("../src/shared/Config/MinionConfig")
local Towers = require("../src/shared/Config/TowerConfig")
local TowerRules = require("../src/shared/Game/TowerRules")
local Stats = require("../src/shared/Config/ProgressionConfig")

assert(Plan.Width == 640 and Plan.Depth == 184)
assert(Plan.Route ~= Classic.Routes.Mid and Plan.Towers.Blue ~= Towers.Positions.Blue.Mid[1])
assert(#Plan.Covers == 16 and Plan.CoverHeight >= 5)
assert(Plan.Route[1][1] == -249 and Plan.Route[1][2] == 0)
assert(Plan.Route[2][1] == -192 and Plan.Route[2][2] == 0,"straight village street")
assert(Plan.VillageRoadWidth > Plan.LaneWidth and Plan.VillageRoadWidth >= 44)
assert(Plan.VillageStartX < Plan.CourtyardX and Plan.VillageRoadEndX < Plan.FortressX)
for x=Plan.VillageStartX,Plan.VillageRoadEndX do
	assert(Plan.halfWidth(x) >= Plan.VillageRoadWidth/2+4,"village frontage")
end
assert(not Plan.contains(0/0,0) and not Plan.contains(0,math.huge))

local function near(a: number, b: number)
	assert(math.abs(a-b)<1e-6, tostring(a).." ~= "..tostring(b))
end

for i,p in Plan.Edge do
	assert(i == 1 or p[1] > Plan.Edge[i-1][1])
	near(Plan.halfWidth(p[1]),p[2])
	near(Plan.halfWidth(-p[1]),p[2])
end
for x=-Plan.Width/2,Plan.Width/2 do
	near(Plan.centerZ(x),-Plan.centerZ(-x))
	local w = Plan.halfWidth(x)
	assert(Plan.contains(x,w) and not Plan.contains(x,w+.01))
	for _,margin in {2,4,6} do
		local cx,cz = Plan.clamp(x,100,margin)
		assert(Plan.contains(cx,cz,margin))
		for i=-margin,margin do
			assert(Plan.contains(cx+i,cz+margin-.0001),"clearance on sloping bank")
		end
	end
end

local length, samples = 0,0
for i,p in Plan.Route do
	local mirror = Plan.Route[#Plan.Route+1-i]
	near(p[1],-mirror[1])
	near(p[2],-mirror[2])
	if i == 1 then continue end
	local a = Plan.Route[i-1]
	local dx,dz = p[1]-a[1],p[2]-a[2]
	assert(dx > 0)
	local span = math.sqrt(dx*dx+dz*dz)
	length += span
	for j=0,math.ceil(span) do
		local t = j/math.ceil(span)
		assert(not Plan.inCover(a[1]+dx*t,a[2]+dz*t,Plan.LaneWidth/2),"rock protrudes into lane")
		-- All three front-line slots, and the centre for a wide summon.
		for _,side in {-1,0,1} do
			local offset = side*Minions.SpawnSpacing
			local radius = if side == 0 then 4 else Minions.BodyDiameter/2
			local x = a[1]+dx*t-dz/span*offset
			local z = a[2]+dz*t+dx/span*offset
			assert(Plan.contains(x,z,radius) and not Plan.inCover(x,z,radius))
			for _,tower in Plan.Towers do
				assert(math.max(math.abs(x-tower[1]),math.abs(z-tower[3])) > 2.5+radius,"blocked wave")
			end
			samples += 1
		end
	end
end
near(Plan.Towers.Red[1]-Plan.Towers.Blue[1],284)
assert(Plan.Route[6][1]==0 and Plan.Route[6][2]==0,"wave midpoint at ford")
assert(length/(2*Minions.Types.Melee.WalkSpeed) < 21,"first wave delayed")
local reach = TowerRules.targetRange(Towers.SingleLaneRange,"Hero")
assert(TowerRules.targetRange(Towers.SingleLaneRange,"Minion")==Towers.Range,"wave support radius")
for _,tower in Plan.Towers do
	assert(math.abs(tower[1])==142,"center-to-tower run")
	assert(math.abs(tower[1])/Stats.BaseStats.WalkSpeed < 9,"long approach")
	local width = Plan.halfWidth(tower[1])
	assert(Plan.halfWidth(0) > width and width >= Plan.LaneWidth)
	local offset = math.abs(tower[3]-Plan.centerZ(tower[1]))
	local farSlot = offset+Minions.SpawnSpacing
	assert(farSlot < Towers.Range and farSlot < Minions.StructureDetectionRange)
	assert(tower[3]==0,"unequal flanks")
	assert(Plan.contains(tower[1],tower[3],12),"no space to circle tower")
	assert(not Plan.inCover(tower[1],tower[3],reach),"tower sight blocked by cover")
	-- Even a runner hugging the boundary must stay exposed for a full shot.
	-- Allow a tick for acquisition plus one tick of rounding per phase.
	local duration = Towers.Windup+Towers.Flight+3*Towers.UpdateInterval
	local halfRun = math.ceil(Stats.BaseStats.WalkSpeed*duration/2)
	for _,bank in {-1,1} do
		for dx=-halfRun,halfRun do
			local z = bank*Plan.halfWidth(tower[1]+dx)
			assert(dx^2+(z-tower[3])^2 < reach^2,"safe route around tower")
		end
	end
end
for _,stone in Plan.Covers do
	local x,z,r = stone[1],stone[2],stone[3]
	assert(Plan.inCover(-x,-z,0))
	-- Test an 8-stud-wide body moving behind the cover and rejoining
	-- the road on both ends. A disconnected pocket is not a flank.
	local outside = z+math.sign(z)*(r+4.25)
	for j=-10,10 do
		assert(Plan.contains(x+j,outside,4) and not Plan.inCover(x+j,outside,4))
	end
	for _,side in {-1,1} do
		for j=0,math.floor(math.abs(outside)) do
			local sx,sz = x+side*10,j*math.sign(z)
			assert(Plan.contains(sx,sz,4) and not Plan.inCover(sx,sz,4))
		end
	end
end
assert(#Plan.Trails==4 and #Plan.Camps==5 and #Plan.Brush==8)
for _,trail in Plan.Trails do
	for i=2,#trail do
		local a,b = trail[i-1],trail[i]
		for k=0,32 do
			local x,z = a[1]+(b[1]-a[1])*k/32,a[2]+(b[2]-a[2])*k/32
			local radius = Plan.TrailWidth/2
			assert(Plan.contains(x,z,radius) and not Plan.inCover(x,z,radius),"blocked side trail")
			for _,tree in Plan.Trees do
				assert((x-tree[1])^2+(z-tree[2])^2 > (radius+3)^2)
			end
		end
	end
end
for _,group in {Plan.Camps,Plan.Brush} do
	for _,p in group do
		assert(Plan.contains(p[1],p[2],10) and not Plan.inCover(p[1],p[2],10))
		for _,tower in Plan.Towers do
			assert((p[1]-tower[1])^2+p[2]^2 > (reach+10)^2)
		end
	end
end
for z=-Plan.RiverReach+4,Plan.RiverReach-4 do
	local center, half = Plan.riverCenter(z), Plan.riverHalfWidth(z)
	near(center,-Plan.riverCenter(-z))
	near(half,Plan.riverHalfWidth(-z))
	for _,side in {-1,1} do
		local x = center+half*side
		assert(Plan.contains(x,z,4) and not Plan.inCover(x,z,4))
	end
end
print(string.format("PASS ValleyPlan %d formation probes, %.2f studs. Half route at constant speed: hero %.2fs / melee %.2fs",
	samples,length,length/(2*Stats.BaseStats.WalkSpeed),length/(2*Minions.Types.Melee.WalkSpeed)))
