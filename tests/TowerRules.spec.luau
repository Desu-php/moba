--!strict
local Rules = require("../src/shared/Game/TowerRules")
local Structures = require("../src/shared/Game/StructureRules")
local Config = require("../src/shared/Config/TowerConfig")
local Minions = require("../src/shared/Config/MinionConfig")
local count = 0
local function check(name: string, value: boolean) assert(value, name); count += 1; print("PASS Towers: " .. name) end
local outer = Config.Tiers[1]
local wave, otherWave = {kind="Minion"}, {kind="Minion"}
local hero, diver, summon = {kind="Hero"}, {kind="Hero"}, {kind="Summon"}
local function newTarget(target: Rules.Target): Rules.State
	local state = Rules.new()
	assert(Rules.focus(state,target,false))
	return state
end

local melee = assert(Rules.rank("Minion","Melee"))
local ranged = assert(Rules.rank("Minion","Ranged"))
local champion = assert(Rules.rank("Hero",nil))
check("ignore structures", Rules.rank("Tower",nil)==nil and Rules.rank("Base",nil)==nil)
check("frontline before thrower on simultaneous entry", Rules.better(melee,20,3,ranged,2,1))
check("thrower before hero", Rules.better(ranged,20,3,champion,2,1))
check("damageable summons can tank", assert(Rules.rank("Summon",nil)) < champion)
check("nearest in class", Rules.better(melee,6,3,melee,10,1))
check("equal distances use spawn order", Rules.better(melee,7,1,melee,7,2) and not Rules.better(melee,7,2,melee,7,1))
local state = newTarget(hero)
check("hero who walked in first cannot hide behind later minions", not Rules.focus(state,wave,false) and state.target==hero)
check("another diver cannot interrupt a hero lock", not Rules.focus(state,diver,true) and state.target==hero)
Rules.release(state)
check("reacquire after leaving", Rules.focus(state,wave,false))
check("arriving creep cannot redirect", not Rules.focus(state,otherWave,false))
check("arriving hero cannot redirect", not Rules.focus(state,hero,false))
check("start charging", Rules.begin(state,0,outer))
check("cannot charge twice", not Rules.begin(state,.1,outer))
check("hero damage overrides wave", Rules.focus(state,hero,true) and state.shot==nil)
check("new target receives a full windup", Rules.begin(state,.1,outer) and Rules.launch(state,.3)==nil)
check("second hostile hero cannot starve shot", not Rules.focus(state,diver,true))
check("launch at windup", Rules.launch(state,.4)==hero and state.shot==nil)
check("one release only", Rules.launch(state,.41)==nil)
Rules.release(state)
check("leaving clears focus only", state.target==nil and state.flight==hero)
check("new focus independent of missile", Rules.focus(state,wave,false) and state.flight==hero)
check("cannot impact early", Rules.impact(state,state.impactAt-.001)==nil)
check("impact once on original victim", Rules.impact(state,state.impactAt)==hero and Rules.impact(state,.7)==nil)
check("cooldown retained after loss of target", not Rules.begin(state,1.099,outer))
check("anti-dive cadence", Rules.begin(state,1.1,outer) and state.readyAt==1.1+Config.AttackInterval)
Rules.release(state)
check("invalidating before launch cancels shot", not state.shot and not Rules.launch(state,1.5))
assert(Rules.focus(state,wave,false) and Rules.begin(state,2,outer))
assert(Rules.launch(state,2.3)==wave)
check("aggression during flight cannot transfer already fired shot", Rules.focus(state,hero,true) and Rules.impact(state,2.55)==wave)
check("held hero stays even after original aggro window", state.target==hero and Rules.begin(state,8,outer))
Rules.cancel(state)
check("cancel all on finish", not state.shot and not state.flight and not state.target and not Rules.begin(state,9,outer))
assert(Rules.focus(state,wave,false))
check("summon can defend when owner unavailable", Rules.focus(state,summon,true))
check("hero can take aggro from summon", Rules.focus(state,hero,true) and not Rules.focus(state,summon,true))

local function damageTests()
	local current = Rules.new()
	for n,expected in {110,165,237,330,330} do
		check("ramp shot "..n,Rules.damage(current,"Hero",n,outer)==expected)
		Rules.recordHit(current,"Hero",n)
	end
	check("ramp belongs to this tower", Rules.damage(Rules.new(),"Hero",6,outer)==110)
	check("brief dodge does not clear bonus", Rules.damage(current,"Hero",7.99,outer)==330)
	check("time clears ramp", Rules.damage(current,"Hero",8,outer)==110)
	for n,tier in Config.Tiers do
		local hits=({6,4,3})[n]
		for kind,unit in Minions.Types do
			local hp=unit.MaxHealth
			for i=1,hits do
				hp -= Rules.damage(current,"Minion",i,tier)
				check(kind.." tier "..n.." shot "..i,(hp <= 0)==(i==hits))
			end
		end
		check("no ramp on summons "..n,Rules.damage(current,"Summon",6,tier)==tier.HeroDamage)
		local cadence = newTarget(hero)
		check("hero interval tier "..n,Rules.begin(cadence,6,tier) and cadence.readyAt==7)
		local regular = newTarget(wave)
		check("wave interval tier "..n,Rules.begin(regular,6,tier) and regular.readyAt==6+Config.AttackInterval*tier.IntervalMultiplier)
	end
	Rules.recordHit(current,"Minion",7)
	check("minion does not extend hero heat",Rules.damage(current,"Hero",8,outer)==110)
	Rules.recordHit(current,"Hero",9)
	Rules.cancel(current)
	check("cleanup clears ramp",Rules.damage(current,"Hero",10,outer)==110)
end
damageTests()

state = newTarget(hero)
assert(Rules.begin(state,0,outer) and Rules.launch(state,.3)==hero)
check("destroy claimed once",Rules.destroy(state))
check("destroy cancels charging and flight",not state.target and not state.shot and not state.flight and Rules.impact(state,1)==nil)
check("repeated destruction rejected",not Rules.destroy(state))
check("destroyed cannot select or attack",not Rules.focus(state,wave,false) and not Rules.begin(state,1,outer))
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
	check("successive tier has more damage", current.HeroDamage > previous.HeroDamage and current.MinionDamage > previous.MinionDamage)
	check("successive tier shoots faster", current.IntervalMultiplier < previous.IntervalMultiplier)
end
print("ALL PASS: " .. count .. " tower rules checks")
