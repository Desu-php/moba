--!strict
local Select = require("../src/shared/Combat/MeleeSelection")
local group = Select.group
local metric = Select.metric

for _, kind in {"Minion","Jungle","Monster","Boss","JungleBoss"} do
	assert(group("Farm", kind, false, false, nil))
	assert(not group("Siege", kind, true, false, nil))
end
for _, kind in {"Tower","Base"} do
	assert(group("Siege", kind, false, false, nil))
	assert(not group("Farm", kind, true, false, nil))
end
for _, kind in {"Hero","Summon","WatchBell"} do
	assert(not group("Siege", kind, true, false, nil) and not group("Farm", kind, true, false, nil))
end
assert(not group("Main","Cosmetic",true,false,nil))
assert(not group("Exact","Minion",false,false,nil))
assert(group("Exact","Minion",true,false,nil) == 0)
assert(group("Manual","Tower",false,false,nil) == group("Manual","Hero",true,false,nil))
assert(not group("Manual","Minion",false,true,nil))
assert(group("Manual","Hero",false,true,nil))

local function main(kind: string, focus: boolean, slot: number?): number
	return assert(group("Main",kind,focus,false,slot))
end
assert(main("Hero",true,nil) < main("Hero",false,nil))
assert(main("Hero",false,nil) < main("Minion",true,nil))
assert(main("Minion",true,2) < main("Minion",false,1))
assert(main("Minion",false,1) < main("Minion",false,2))
assert(main("Boss",false,nil) < main("Jungle",false,nil))
assert(metric("Percent",true,90,200,10) < metric("Percent",true,60,100,2))
assert(metric("Health",true,60,100,10) < metric("Health",true,90,200,2))
assert(metric("Closest",true,100,100,2) < metric("Closest",true,1,100,10))
assert(metric("Closest",false,90,200,10) < metric("Closest",false,60,100,2))
assert(metric("Health",false,90,200,10) < metric("Health",false,60,100,2))
assert(Select.better(2,10000,20,3,.01,1), "hero against creep")
assert(Select.better(2,1,20,2,1.01,1), "HP margin beats distance")
assert(Select.better(2,.8,3,2,.8,4), "break ties by distance")
assert(not Select.better(2,.8,4,2,.8,4), "retain identical score")

-- 1000 repeated picks, each containing five enemy heroes, 108 creeps and
-- 30 summons. No scene, networking or raycasts are simulated here.
local start, total = os.clock(), 0
for frame = 1,1000 do
	local bestGroup, bestMetric, bestDistance = math.huge, math.huge, math.huge
	local best = 0
	local focus = frame % 5 + 1
	for index = 143,1,-1 do
		local kind = if index <= 5 then "Hero" elseif index <= 113 then "Minion" else "Summon"
		local rank = main(kind,index == focus,nil)
		local distance = index % 22 + 1
		local value = metric("Percent",kind=="Hero",(frame+index)%100+1,100,distance)
		if Select.better(rank,value,distance,bestGroup,bestMetric,bestDistance) then
			bestGroup,bestMetric,bestDistance,best = rank,value,distance,index
		end
	end
	assert(best == focus)
	total += best
end
assert(total == 3000)
print(string.format("PASS MeleeSelection: 143,000 synthetic candidate comparisons (%.2f ms)", (os.clock()-start)*1000))
