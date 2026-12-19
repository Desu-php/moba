--!strict
local Plan=require("../src/shared/Game/MapSceneryPlan")
local Towers=require("../src/shared/Config/TowerConfig")
local first,second=Plan.Build(),Plan.Build()
assert(#first==#second and #first<=Plan.PartBudget)
local names: {[string]:boolean}={}
local solid,bridges=0,0
local trees, border = 0, 0
local footprints: {[string]: boolean} = {}
for index,piece in first do
	assert(not names[piece.name],"Duplicate scenery name: "..piece.name);names[piece.name]=true
	for key,value in piece :: any do assert((second[index] :: any)[key]==value,"Non-deterministic scenery") end
	assert(piece.sx>0 and piece.sy>0 and piece.sz>0)
	if piece.treeStyle then
		assert(piece.sy>=10 and piece.sy<=14 and math.abs(piece.y-piece.sy/2-1)<.001, "Tree height or ground contact: "..piece.name)
		if piece.solid then
			trees+=1
			assert(piece.sx==3.8 and piece.sz==3.8, "Changed tree collision width")
			footprints[piece.x..","..piece.z]=true
			for _,route in Plan.Routes do assert(Plan.Distance(piece.x,piece.z,route)>Plan.LaneWidth/2+Plan.TreeRadius) end
			for _,path in Plan.Paths do assert(Plan.Distance(piece.x,piece.z,path)>9+Plan.TreeRadius) end
		else
			border+=1
		end
	end
	if piece.name:match("^Divine") then
		assert(not piece.solid and piece.x>Plan.Width/2 and piece.y+piece.sy/2<=15,"Giant backdrop: "..piece.name)
	end
	if piece.solid then
		solid+=1
		local radius=math.sqrt(piece.sx^2+piece.sz^2)/2
		for _,route in Plan.Routes do assert(Plan.Distance(piece.x,piece.z,route)>Plan.LaneWidth/2+radius+3,"Blocked lane: "..piece.name) end
		for _,route in Plan.Paths do assert(Plan.Distance(piece.x,piece.z,route)>9+radius+3,"Blocked jungle path: "..piece.name) end
		for _,camp in Plan.Camps do assert((piece.x-camp[1])^2+(piece.z-camp[2])^2>(30+radius)^2,"Blocked camp leash") end
	end
	if string.sub(piece.name,1,10)=="BridgeDeck" then bridges+=1 end
end
assert(trees==210 and border==54 and Plan.TreeRadius<=7)
for _,piece in first do
	if piece.solid and piece.treeStyle then
		assert(footprints[(-piece.x)..","..(-piece.z)],"Unpaired tree: "..piece.name)
	end
end
assert(solid>20 and bridges==3)
assert(not names.AllianceGateLintel and not names.EnemyGateRib and names.DivineTreeTrunk and names.CraterFloor0)
assert(Plan.Width*Plan.Depth/(340*250)>5,"Map must have meaningful room for rotations")
for _,route in Plan.Routes do
	local length=0
	for i=1,#route-1 do length+=math.sqrt((route[i+1][1]-route[i][1])^2+(route[i+1][2]-route[i][2])^2) end
	assert(length>660 and #route>=11,"Expanded winding route missing")
end
local positions=Towers.Positions :: {[string]:{[string]:{{number}}}}
local opposite: {[string]:string} = {Top="Bottom",Mid="Mid",Bottom="Top"}
for lane,other in opposite do
	local blue,red=Plan.Routes[lane],Plan.Routes[other]
	assert(#blue==#red)
	for i,p in blue do
		local q=red[#red+1-i]
		assert(p[1]==-q[1] and p[2]==-q[2],"Asymmetric lane: "..lane)
	end
	local a,b=positions.Blue[lane][3],positions.Red[other][3]
	assert(a[1]==-b[1] and a[2]==b[2] and a[3]==-b[3],"Asymmetric T3: "..lane)
end
for team,lanes in positions do for lane,chain in lanes do
	for tier,p in chain do
		assert(Plan.Distance(p[1],p[3],Plan.Routes[lane])<=24,"Tower cannot acquire lane wave")
		assert(Plan.Distance(p[1],p[3],Plan.Routes[lane])>10,"Tower blocks formation")
		if tier>1 then
			local previous=chain[tier-1];local d=math.sqrt((p[1]-previous[1])^2+(p[3]-previous[3])^2)
			assert(d>=74 and d-2*Towers.Range>=18,"Overlapping tower zones: "..team..lane)
		end
		for _,piece in first do if piece.solid then
			assert(math.sqrt((p[1]-piece.x)^2+(p[3]-piece.z)^2)>9,"Jungle blocks tower combat slots")
		end end
	end
end end
first[1].x=9999;assert(Plan.Build()[1].x==second[1].x)
print("[MapScenery] ALL PASS: winding lanes, tower spacing, camp/path clearance, landmarks, determinism; "..#second.." parts")
