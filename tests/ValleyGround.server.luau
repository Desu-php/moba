--!strict
-- Run from the Studio server after BattlefieldReady in a fresh round.
-- Read-only: all measurements use the live map and its physical parts.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer())
local Shared = game:GetService("ReplicatedStorage").Shared
local Valley = require(Shared.Game.ValleyPlan)
local Classic = require(Shared.Game.MapSceneryPlan)
local Towers = require(Shared.Config.TowerConfig)
local Minions = require(Shared.Config.MinionConfig)
local function child(parent: Instance, name: string): Instance
	local item=parent:FindFirstChild(name)
	assert(item,parent:GetFullName().."."..name.." missing")
	return item
end
local function part(parent: Instance, name: string): BasePart
	local node = child(parent,name)
	assert(node:IsA("BasePart"),node:GetFullName())
	return node
end
local map = child(workspace,"Map")
assert(map:GetAttribute("BattlefieldReady"))
local mode = map:GetAttribute("BattlefieldMode")
assert(mode == "SingleLane" or mode == "Classic")
local single = mode == "SingleLane"
local ground = child(map,"Ground")
local arena = part(ground,"Arena")
local towers = child(map,"Towers")
local waypoints = child(map,"Waypoints")
local spawns = child(map,"SpawnPoints")
local origin = arena.Position
local routes: {[string]: {{number}}} = if single then {Mid=Valley.Route} else Classic.Routes
assert(arena.Size == Vector3.new(if single then Valley.Width else Classic.Width,2,if single then Valley.Depth else Classic.Depth))
assert(arena.CanCollide and arena.CanQuery and arena.Anchored)
assert(#child(map,"Bases"):GetChildren()==2 and #towers:GetChildren()==(if single then 2 else 18))
assert(#waypoints:GetChildren()==(if single then 1 else 3))
assert((map:FindFirstChild("JunglePaths")==nil)==single)
local scenery=child(map,"ShinobiScenery")
if single then
	for i,p in Valley.Trees do
		local trunk=part(child(scenery,"BankTree"..i),"Trunk")
		local offset=trunk.Position-origin
		assert(trunk.CanCollide and math.abs(offset.X-p[1])<.01 and math.abs(offset.Z-p[2])<.01)
	end
	assert(not scenery:FindFirstChild("Scroll1"))
end
local positions = Towers.Positions :: {[string]: {[string]: {{number}}}}
for lane, route in routes do
	local markers = child(waypoints,lane)
	assert(#markers:GetChildren()==#route)
	for index,p in route do
		assert((part(markers,tostring(index)).Position-origin-Vector3.new(p[1],4,p[2])).Magnitude<.01,lane)
	end
	for _,team in {"Blue","Red"} do
		local first = if team=="Blue" then 1 else #route
		assert(part(child(spawns,team),lane).Position==part(markers,tostring(first)).Position)
		local chain = if single then {Valley.Towers[team]} else positions[team][lane]
		for tier,p in chain do
			local tower = child(towers,team.."_"..lane..(if tier==1 then "" else "_T"..tier))
			local hp = assert(tower:FindFirstChildOfClass("Humanoid"))
			local position = part(tower,"HumanoidRootPart").Position
			assert((position-origin-Vector3.new(p[1],p[2],p[3])).Magnitude<.01)
			if single then
				local base = part(child(child(map,"Bases"),team.."Base"),"HumanoidRootPart")
				assert(math.abs(math.abs(position.X-origin.X)-142)<.01,team.." center to tower")
				local gap = (position-base.Position)*Vector3.new(1,0,1)
				assert(math.abs(gap.Magnitude-112.8)<.01,team.." tower-to-base distance")
			end
			assert(hp.MaxHealth==Towers.Health*Towers.Tiers[tier].HealthMultiplier)
			assert(tower:GetAttribute("AttackRange")==(if single then Towers.SingleLaneRange else Towers.Range))
		end
	end
end
local decorations = child(map,"Decorations")
for _,blue in {true,false} do
	local fort = child(decorations,if blue then "AllianceFortress" else "AkatsukiFortress")
	local walls=child(fort,"Grounds"):FindFirstChild(if blue then "Perimeter and gates" else "Floodgates")
	local houses=decorations:FindFirstChild(if blue then "CedarVillage" else "RainVillage")
	assert((walls==nil)==single and (houses~=nil)==single,"incorrect village for "..mode)
	if houses then
		assert(#houses:GetChildren()==18,"incomplete village")
		for _,home in houses:GetChildren() do
			assert(part(home,"House").CanCollide,"missing house collision")
		end
	end
end
local rays, sweeps = 0,0
if single then
	local guards = child(ground,"BaseBoundaries")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = {guards}
	for x=-Valley.Width/2+1,Valley.Width/2-1,2 do
		for _,side in {-1,1} do
			local hit = workspace:Raycast(origin+Vector3.new(x,4,0),Vector3.zAxis*(side*100),params)
			assert(hit and math.abs(hit.Distance-Valley.halfWidth(x))<.1,"wall at "..x)
			rays += 1
		end
	end
	for _,side in {-1,1} do
		local hit = workspace:Raycast(origin+Vector3.yAxis*4,Vector3.xAxis*(side*(Valley.Width/2+10)),params)
		assert(hit and math.abs(hit.Distance-Valley.Width/2)<.01)
		rays += 1
	end
	params.FilterDescendantsInstances = {ground,towers,decorations,child(map,"Bases")}
	for _,side in {-1,1} do
		local fort=child(decorations,if side<0 then "AllianceFortress" else "AkatsukiFortress")
		local court=child(child(fort,"Grounds"),if side<0 then "Courtyard" else "Canal court")
		local roadCount=0
		for _,p in court:GetChildren() do
			assert(p.Name~="Side street" and p.Name~="Inlaid border"
				and p.Name~="Spring path" and p.Name~="Path trim","old side road")
			if p:IsA("BasePart") and (p.Name=="Approach" or p.Name=="Main street") then
				assert(math.abs((p.Position-origin).Z)<.01 and math.abs(p.CFrame.LookVector.X)>.999)
				assert(math.abs(p.Size.X-Valley.VillageRoadWidth)<.01,"narrow court")
				roadCount+=1
			end
		end
		assert(roadCount==1,"expected one paved approach")
		local start=origin+Vector3.new(side*Valley.VillageStartX,4.9,0)
		local delta=Vector3.xAxis*side*(Valley.VillageRoadEndX-Valley.VillageStartX-2)
		local hit=workspace:Blockcast(CFrame.new(start),Vector3.new(2,4,Valley.VillageRoadWidth),delta,params)
		assert(not hit,if hit then hit.Instance:GetFullName() else "blocked main street")
		sweeps+=1
		for _,bank in {-1,1} do
			-- Sweep a body out from the road, including every joint between
			-- houses and the original round homes. A missing house opens a gap.
			for offset=7,Valley.VillageRoadEndX-Valley.VillageStartX do
				local at=start+Vector3.new(side*offset,0,0)
				local frontage=workspace:Blockcast(CFrame.new(at),Vector3.new(2,3,2),Vector3.zAxis*bank*40,params)
				assert(frontage and frontage.Instance:IsDescendantOf(decorations)
					and frontage.Distance>Valley.VillageRoadWidth/2,"gap or encroachment at "..tostring(at))
				sweeps+=1
			end
		end
	end
	params.FilterDescendantsInstances = {ground,towers,decorations,scenery}
	for _,trail in Valley.Trails do
		for i=2,#trail do
			local a,b=trail[i-1],trail[i]
			local p=origin+Vector3.new(a[1],4,a[2])
			local delta=Vector3.new(b[1]-a[1],0,b[2]-a[2])
			local hit=workspace:Blockcast(CFrame.new(p),Vector3.new(8,4,8),delta,params)
			assert(not hit,if hit then hit.Instance:GetFullName() else "blocked flank")
			sweeps+=1
		end
	end
	for i,p in Valley.Covers do
		local center = origin+Vector3.new(p[1],5.5,p[2])
		local hit = workspace:Raycast(center-Vector3.xAxis*8,Vector3.xAxis*16,params)
		assert(hit and hit.Instance==part(ground,"ValleyCover"..i),"cover sight "..i)
		rays += 1
		local flank = center+Vector3.zAxis*(math.sign(p[2])*(p[3]+4.25))
		assert(not workspace:Blockcast(CFrame.new(flank-Vector3.xAxis*10),Vector3.new(8,4,8),Vector3.xAxis*20,params),"flank "..i)
		sweeps += 1
	end
	for i=2,#Valley.Route do
		local a,b = Valley.Route[i-1],Valley.Route[i]
		local delta = Vector3.new(b[1]-a[1],0,b[2]-a[2])
		local right = delta.Unit:Cross(Vector3.yAxis)
		for _,offset in {-Minions.SpawnSpacing,0,Minions.SpawnSpacing} do
			local start = origin+Vector3.new(a[1],4.25,a[2])+right*offset
			local w = if offset==0 then 7 else Minions.BodyDiameter
			local hit = workspace:Blockcast(CFrame.new(start),Vector3.new(w,3.8,w),delta,params)
			assert(not hit,if hit then hit.Instance:GetFullName() else "")
			sweeps += 1
		end
	end
	for x=-25,25,5 do
		for z=-48,48,4 do
			local hit = workspace:Raycast(origin+Vector3.new(x,9,z),-Vector3.yAxis*12,params)
			assert(hit and hit.Instance==arena and math.abs(hit.Distance-8)<.01,"river floor")
			rays += 1
		end
	end
end
print("PASS ValleyGround",mode,#towers:GetChildren(),"towers",rays,"rays",sweeps,"sweeps")
