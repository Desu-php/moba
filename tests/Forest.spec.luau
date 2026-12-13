--!strict
local plan=require("../src/shared/Game/MapSceneryPlan")
local rules=require("../src/shared/Game/JungleRules")
local minions=require("../src/shared/Config/MinionConfig")
local progression=require("../src/shared/Config/ProgressionConfig")
assert(#plan.Camps==14 and #plan.Seals==2 and #plan.Brush==14)
local count=0
for name,route in plan.Paths do
	count+=1
	if string.sub(name,-2)=="-1" then continue end
	local other=plan.Paths[string.sub(name,1,-2).."-1"]
	for i,q in route do assert(q[1]==-other[i][1] and q[2]==-other[i][2]) end
end
assert(count==36)
for i,c in plan.Camps do
	local opposite=plan.Camps[if i>=13 then 27-i elseif i>6 then i-6 else i+6]
	assert(c[1]==-opposite[1] and c[2]==-opposite[2])
	for _,lane in plan.Routes do
		assert(plan.Distance(c[1],c[2],lane)>(if i<=12 then 70 else 45))
	end
	for j,b in plan.Camps do
		assert(i==j or (c[1]-b[1])^2+(c[2]-b[2])^2>62^2)
	end
end
for stage=0,4 do
	local rewards=progression.laneRewards(stage*360)
	local gold,xp=0,0
	for _,unit in minions.waveAt(stage*360) do
		local bounty = assert((rewards :: {[string]: {Gold:number, XP:number}})[unit])
		gold+=bounty.Gold
		xp+=bounty.XP
	end
	local g,x=0,0
	for i,n in {3,4,1,1,4,3} do
		for j=1,n do
			local payment=rules.reward(math.min(i,7-i),gold,xp,j,n)
			assert(payment.Gold>0 and payment.XP>0)
			g+=payment.Gold;x+=payment.XP
		end
	end
	assert(g==4*gold and x==4*xp)
	print("Forest",stage*6,g,x)
end
print("PASS Forest: mirroring, lane clearance, camp separation, pack payouts")
