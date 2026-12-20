--!strict
local Lane = require("../src/shared/Game/LaneRules")
local Config = require("../src/shared/Config/MinionConfig")
local passed = 0
local function check(ok: boolean, message: string)
	assert(ok,message)
	passed += 1
end

local function rank(kind: string, attacking: string?): number
	return assert(Lane.rank(kind,attacking))
end
local guard = rank("Minion","Hero")
local duel = rank("Minion","Minion")
local lane = rank("Minion",nil)
local summon = rank("Summon",nil)
local hero = rank("Hero",nil)
check(guard < duel and duel < lane and lane < summon and summon < hero,"protect allies before acquiring passive targets")
for _, role in {"Tower","Base","WatchBell","Cosmetic","Forest","Jungle"} do
	check(not Lane.rank(role,nil),"not a lane combatant: "..role)
end
check(Lane.better(guard,15,4,duel,1,3),"assistance outranks proximity")
check(Lane.better(duel,3,5,duel,4,3),"same group favors distance")
check(Lane.better(lane,4,1,lane,4,4),"stable tie")
check(not Lane.better(lane,4,4,lane,4,1),"stable reverse tie")

for _, t in {0,10,1000,1800123456} do
	local expires = t + Config.AggroDuration
	check(Config.AggroDuration==1,"one second retaliation")
	check(not Lane.canDefend(t+.01,expires,true),"no duplicate signal on impact")
	check(not Lane.canDefend(t+.95,expires,false),"second attacker cannot steal focus")
	check(Lane.canDefend(t+.75,expires,true),"repeated attack sustains defense")
	check(Lane.canDefend(t+1,expires,false),"can change attacker after expiration")
end

for kind, stats in Config.Types do
	for _, tempo in { .5, 1, 1.3, 2, 3 } do
		local delay = stats.AttackCooldown / tempo
		local windup = Lane.windup(kind,delay)
		check(windup>0 and windup<delay,"windup fits attack cycle")
		local start = 0
		local contact = start + windup
		for _ = 1, 40 do
			local nextContact = contact + delay
			start = nextContact - windup
			check(start > contact and math.abs(start + windup - contact - delay) < .00001,"no cooldown drift")
			contact = nextContact
		end
	end
end
check(#Config.waveAt(0)==4 and #Config.waveAt(3600)==4,"constant four-minion waves")
check(Config.Types.Melee.AttackRange < Config.Types.Ranged.AttackRange,"melee range")
check(Config.Types.Melee.MaxHealth > Config.Types.Ranged.MaxHealth,"melee health")

local elapsed = os.clock()
local checksum = 0
for i=1,108 do
	local bestRank,bestDistance,bestId = math.huge,math.huge,math.huge
	for j=1,108 do
		local r = rank(if j%4==0 then "Hero" else "Minion", if j%7==0 then "Hero" else "Minion")
		local d = math.abs((j-i)%16)
		if Lane.better(r,d,j,bestRank,bestDistance,bestId) then
			bestRank,bestDistance,bestId = r,d,j
		end
	end
	check(bestRank==guard and bestId % 7==0 and bestId%4~=0,"crowd priority")
	checksum += bestId
end
print("PASS LaneRules",passed,"checks, 108 x 108 comparisons",checksum,os.clock()-elapsed)
