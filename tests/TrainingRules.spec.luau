--!strict
local AI = require("../src/shared/Game/TrainingRules")
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")
local Items = require("../src/shared/Config/ItemConfig")
local Config = require("../src/shared/Config/ProgressionConfig")
local Combat = require("../src/shared/Config/CombatConfig")
local A = require("../src/shared/Game/ArenaRules")
local Match = require("../src/shared/Game/MatchState")
local Ledger = require("../src/shared/Game/RewardLedger")
local Rewards = require("../src/shared/Game/RewardRules")
local Rules = require("../src/shared/Game/ProgressionRules").configure(Config,Items.Items)
local Valley = require("../src/shared/Game/ValleyPlan")

assert(AI.retreat(.18,false) and AI.retreat(.6,true) and not AI.retreat(.6,false) and not AI.retreat(.9,true))
assert(AI.retreat(.38,false,true) and not AI.retreat(.38,false,false))
assert(AI.lastHit(21,21,8,true) and not AI.lastHit(22,21,8,true))
assert(not AI.lastHit(1,21,15,true) and not AI.lastHit(1,21,4,false))
assert(AI.waitForWave(-250,nil,false) and AI.waitForWave(12,nil,true))
assert(AI.waitForWave(45,39,true) and not AI.waitForWave(39,45,true))
assert(not AI.waitForWave(-100,nil,true))
assert(AI.towerSafe(55,46,false) and not AI.towerSafe(48,46,false) and AI.towerSafe(10,46,true))
assert(AI.priority("Hero",8,1,false,false)>AI.priority("Minion",7,1,false,false))
assert(AI.priority("Minion",9,.1,false,false)>AI.priority("Hero",39,1,false,false))
assert(AI.priority("Hero",16,.2,false,true)>AI.priority("Hero",11,1,false,true))
assert(AI.priority("Hero",13,.8,true,true)>AI.priority("Hero",11,.8,false,true))

-- Both sides follow the bends, leave the court on the spring side, then
-- follow the reverse route to safety without overshooting the fountain.
for _,dir in {-1,1} do
	local springX,springZ = -dir*(Valley.FortressX+32),dir*16
	local x,z = AI.lane(dir,springX,springX,springZ,false)
	assert((x-springX)*dir>0 and z==springZ)
	for _=1,24 do
		x,z=AI.lane(dir,x,springX,springZ,false)
		if x*dir>=-Valley.CourtyardX then assert(z==Valley.centerZ(x)) end
	end
	assert(x*dir>0)
	for _=1,30 do x,z=AI.lane(dir,x,springX,springZ,true) end
	assert(x==springX and z==springZ)
end

local human = -1
local ids = {A.team(human)}
local samples = {{userId=human,teamId=ids[1],active=true,alive=true,inRange=true}}
local rows = {{id=human,k=0,d=0,damage=0}}
for i,hero in AI.heroes do
	local id = AI.id(i)
	local team = A.team(id)
	assert(not table.find(ids,team))
	assert(Combat.Profiles[hero.hero].MaxTargets==1)
	local profile = Rules.new()
	profile.Level=if i==1 then 1 else Config.MaxLevel
	Learning.apply(profile.Learned,hero.hero,profile.Level)
	local ready=false
	for _,id in hero.spells do ready=ready or Learning.unlocked(hero.hero,id,profile.Level) end
	assert(ready and #hero.spells>1)
	for _,item in Items.Builds[hero.hero][1].Items do
		assert(not Rules.purchaseReason(profile,Config.MaxGold,item,100,100))
		Rules.equip(profile.Owned,item)
	end
	table.insert(ids,team)
	table.insert(samples,{userId=id,teamId=team,active=true,alive=true,inRange=true})
	table.insert(rows,{id=id,k=0,d=0,damage=0})
end
local match = Match.new(ids)
for _,a in ids do
	for _,b in ids do assert(Match.enemy(match,a,b)==(a~=b)) end
end
local function death(killer:number,victim:number,assist:number)
	local ledger=Ledger.new()
	Ledger.record(ledger,{userId=assist,teamId=A.team(assist)},A.team(victim),1)
	Ledger.record(ledger,{userId=killer,teamId=A.team(killer)},A.team(victim),2)
	local claimed,last,assists=Ledger.claim(ledger,3,10)
	assert(claimed and not Ledger.claim(ledger,3,10))
	local plan=Rewards.plan({kind="Hero",victimUserId=victim,teamId=A.team(victim),killer=last,assists=assists},
		samples,nil,Config.HeroReward,Config.AssistReward,true)
	assert(plan[killer].Kills==1 and plan[victim].Deaths==1 and plan[assist].Assists==1)
	for _,row in rows do
		if row.id==killer then row.k+=1 elseif row.id==victim then row.d+=1 end
	end
end
death(AI.id(1),human,AI.id(2))
assert(A.rank(rows)==AI.id(1))
death(human,AI.id(1),AI.id(3))
assert(A.rank(rows)==nil)
death(human,AI.id(2),AI.id(1))
assert(A.rank(rows)==human)
print("Training hero builds, lane routing, threat, arena attribution and standings passed")
