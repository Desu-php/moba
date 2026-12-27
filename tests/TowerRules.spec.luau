--!strict
local Rules = require("../src/shared/Game/TowerRules")
local Structures = require("../src/shared/Game/StructureRules")
local Config = require("../src/shared/Config/TowerConfig")
local count = 0
local function check(name: string, value: boolean) assert(value, name); count += 1; print("PASS Towers: " .. name) end
local wave, otherWave = {kind="Minion"}, {kind="Minion"}
local hero, diver, summon = {kind="Hero"}, {kind="Hero"}, {kind="Summon"}
local function newTarget(target: Rules.Target): Rules.State
	local state = Rules.new()
	assert(Rules.focus(state,target,false))
	return state
end

local idle = assert(Rules.rank("Hero",false,false))
local hitting = assert(Rules.rank("Minion",true,false))
local assisting = assert(Rules.rank("Summon",false,true))
check("ignore structures", Rules.rank("Tower",true,true)==nil and Rules.rank("Base",false,false)==nil)
check("direct attack beats assist, assist beats idle", hitting<assisting and assisting<idle)
check("no passive class priority", idle==Rules.rank("Minion",false,false) and idle==Rules.rank("Summon",false,false))
check("nearest tied unit wins", Rules.better(idle,4,5,idle,5,1))
check("spawn order breaks ties", Rules.better(idle,4,1,idle,4,2))
for _,radius in {Config.Range,Config.SingleLaneRange} do
	local edge = radius*Config.ProtectionRatio
	check("protect at inner edge", Rules.protects(edge,radius) and not Rules.protects(edge+.01,radius))
	check("scaled flight time",math.abs(radius/(radius*Config.SpeedRatio)-700/750)<.0001)
end
local state = newTarget(hero)
check("later creep cannot steal focus", not Rules.focus(state,wave,false))
check("start swing", Rules.begin(state,0) and not Rules.begin(state,.01))
check("aggressor overrides another hero", Rules.focus(state,diver,true) and state.shot==diver)
check("divers cannot stall a shot",not Rules.begin(state,.2) and state.contactAt==Config.Windup)
check("no early shot",Rules.launch(state,Config.Windup-.01)==nil)
local launch = Config.Windup
local missile = Rules.launch(state,launch)
check("launch exactly once",missile==diver and not Rules.launch(state,launch))
Rules.release(state)
check("flight retains original target",Rules.focus(state,wave,false) and missile==diver)
check("no reset after firing",not Rules.begin(state,state.readyAt-.01))
check("start next while in flight",Rules.begin(state,state.readyAt))
check("full period",math.abs(state.contactAt-launch-Config.AttackInterval)<.0001)
Rules.cancel(state)
check("match reset",not state.target and not state.shot and not Rules.begin(state,9))
state=newTarget(hero)
check("cannot pass to farther ally",not Rules.redirect(state,wave,0,10,8))
check("redirect to nearer ally",Rules.redirect(state,wave,0,7,8))
check("manual redirect cooldown",not Rules.redirect(state,otherWave,2.49,4,7))
check("cooldown inclusive",Rules.redirect(state,otherWave,2.5,4,7))
check("clone can intercept",Rules.focus(state,summon,true))
for i,tier in Config.Tiers do
	local min,max = tier.Damage-Config.DamageSpread,tier.Damage+Config.DamageSpread
	check("damage endpoints "..i,if i==1 then min==88 and max==92 else min==170 and max==174)
end
state = newTarget(hero)
assert(Rules.begin(state,0))
check("destroy claimed once",Rules.destroy(state))
check("destroy cancels charging",not state.target and not state.shot and Rules.launch(state,1)==nil)
check("repeated destruction rejected",not Rules.destroy(state))
check("destroyed cannot select or attack",not Rules.focus(state,wave,false) and not Rules.begin(state,1))
check("no friendly bounty", not Rules.claimReward(state, false))
check("confirmed team bounty", Rules.claimReward(state, true))
check("no duplicate bounty", not Rules.claimReward(state, true))
check("live tower has no bounty", not Rules.claimReward(Rules.new(), true))
check("connected active teammate rewarded without alive condition", Rules.recipient("Blue", "Blue", true, true, false))
check("enemy not rewarded", not Rules.recipient("Blue", "Red", true, true, false))
check("departed not rewarded", not Rules.recipient("Blue", "Blue", false, true, false))
check("eliminated not rewarded", not Rules.recipient("Blue", "Blue", true, true, true))
check("inactive not rewarded", not Rules.recipient("Blue", "Blue", true, false, false))
check("both structures recognized", Structures.isStructure("Base") and Structures.isStructure("Tower") and not Structures.isStructure("Summon"))
check("intact lanes protect base", not Structures.canReceive("Base", Structures.baseBlockers({3,3,3})))
check("one surviving tower per lane protects base", not Structures.canReceive("Base", Structures.baseBlockers({1,1,1})))
check("one cleared lane opens base", Structures.canReceive("Base", Structures.baseBlockers({3,0,3})))
check("other lanes do not shield a tower", Structures.canReceive("Tower", 3, 0))
check("earlier same-lane tower blocks damage", not Structures.canReceive("Tower", 3, 1))
check("all earlier same-lane towers must fall", not Structures.canReceive("Tower", 3, 2))
check("three tiers per lane", #Config.Tiers == 3)
for _, lanes in Config.Positions :: { [string]: { [string]: { { number } } } } do
	for _, positions in lanes do
		check("lane has three tower positions", #positions == #Config.Tiers)
		for index = 2, #positions do
			check("successive towers approach their base", math.abs(positions[index][1]) > math.abs(positions[index-1][1]))
		end
	end
end
for index = 2, #Config.Tiers do
	local current, previous = Config.Tiers[index], Config.Tiers[index-1]
	check("successive tier has more health", current.HealthMultiplier > previous.HealthMultiplier)
	check("damage never drops", current.Damage >= previous.Damage)
end
print("ALL PASS: " .. count .. " tower rules checks")
