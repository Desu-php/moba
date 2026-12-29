--!strict
local AI = require("../src/shared/Game/TrainingArenaRules")
local A = require("../src/shared/Game/ArenaRules")
local Loot = require("../src/shared/Game/ArenaLoot")
local roster = require("../src/shared/Game/TrainingRules").heroes

-- All supported heroes compare every pair, and no immediate reversal is profitable.
local pairsChecked = 0
for _,spec in roster do
	for id,rarity in Loot.Tier do
		assert(AI.artifact(spec.hero,nil,id,4,0)>0)
		assert(AI.artifact(spec.hero,id,id,4,0)==0)
		for held,current in Loot.Tier do
			local upgrade = AI.artifact(spec.hero,held,id,4,0)>0
			if rarity~=current then assert(upgrade==(rarity>current)) end
			if upgrade then assert(AI.artifact(spec.hero,id,held,4,0)==0) end
			pairsChecked+=1
		end
	end
end
assert(AI.artifact("Guy","JoninVest","FumaShuriken",5,22)>0)
assert(AI.artifact("Neji","JoninVest","FumaShuriken",5,22)==0)
assert(AI.artifact("Zabuza",nil,"JoninVest",35,5)==0)
assert(AI.artifact("Zabuza",nil,"JoninVest",35,math.huge)>0)
assert(AI.scroll(A.HealScroll,1,0,4,6)==0)
assert(AI.scroll(A.HealScroll,.2,0,24,8)>AI.scroll(1,.2,0,8,8))
assert(AI.scroll(A.RefreshScroll,.9,0,4,10)==0)
assert(AI.scroll(A.RefreshScroll,.9,12,4,10)>0)
assert(AI.recovering(.25,false) and AI.recovering(.41,true) and not AI.recovering(.55,true))

local start=os.clock()
local turns=0
for _,n in {2,4,8} do
	for seconds=0,A.Final do
		local zone=A.zone(A.radius(n),seconds)
		for angle=0,359,5 do
			local dx,dz=math.cos(math.rad(angle)),math.sin(math.rad(angle))
			for _,side in {-1,1} do
				for _,r in {0,zone*.6,zone-4} do
					local x,z=dx*r,dz*r
					local tx,tz=x-dx*5,z-dz*5
					local gx,gz=AI.escape(x,z,tx,tz,zone,side)
					assert(gx*gx+gz*gz<=(zone-8)^2+.001,"outside shrinking circle")
					assert((gx-tx)^2+(gz-tz)^2>25,"failed to open distance")
					turns+=1
				end
			end
		end
	end
end
local x,z=AI.escape(0,0,0,0,70,1)
assert(x>0 and z==0)
print("PASS TrainingArena",pairsChecked,"artifact comparisons, scroll priorities,",turns,"escapes",os.clock()-start)
