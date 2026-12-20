--!strict
local State = require("../src/shared/Combat/CombatState")
local Config = require("../src/shared/Config/CombatConfig")
local Rate = require("../src/shared/Combat/BasicAttackRules")
local Progression = require("../src/shared/Game/ProgressionRules").configure(require("../src/shared/Config/ProgressionConfig"), {})
local profile = Config.Profiles.Default
local passed = 0
local function check(name: string, value: boolean)
 assert(value, name); passed += 1; print("PASS BasicAttack: " .. name)
end
local function near(a: number, b: number): boolean return math.abs(a-b) < 0.00001 end
local captive = State.new()
State.Request(captive, profile, 1, 1)
captive.holdUntil = 5
State.Stun(captive, 1.05, 0, true)
check("capture interrupts a swing before it lands", State.ClaimHit(captive, 1.2) == nil)
check("attack rejected throughout capture", State.Request(captive, profile, 4.99, 2) == "Rejected")
State.Stun(captive, 4, 2, true)
captive.holdUntil = nil
check("release preserves overlapping stun", State.Request(captive, profile, 5, 3) == "Rejected")
check("release permits next attack after stun", State.Request(captive, profile, 6.1, 4) == "Started")
local state = State.new()
for index = 1, 8 do
 local at = 10 + (index-1) * profile.AttackCooldown
 check("repeat starts " .. index, State.Request(state, profile, at, index) == "Started")
 local attack = state.active; assert(attack)
 check("same directed attack without escalation " .. index, attack.step == 1 and near(attack.hitAt-at,profile.HitDelay) and near(attack.endsAt-at,profile.AttackDuration))
 check("no hit during windup " .. index, State.ClaimHit(state,at+profile.HitDelay-0.001)==nil)
 check("one impact after windup " .. index, State.ClaimHit(state,at+profile.HitDelay) == attack and State.ClaimHit(state,at+profile.HitDelay+0.001)==nil)
end
check("single target, no finisher configuration",profile.MaxTargets==1 and profile.AnimationKey=="Punch1")
local stats1=Progression.stats(Progression.new())
local leveled=Progression.new(); leveled.Level=30
local stats30=Progression.stats(leveled)
local speed1=Rate.speed(profile,stats1.Agility); local speed30=Rate.speed(profile,stats30.Agility)
check("rate uses actual growing AGI",stats30.Agility>stats1.Agility and speed30>speed1)
check("rate cap",near(Rate.speed(profile,10000)/profile.AttackCooldown,profile.MaxAttacksPerSecond))
for name,p in Config.Profiles do
 local native=name~="Default"
 check(name.." agility coefficient",near(Rate.speed(p,100),if native then 3 else 2))
 check(name.." attack speed ceiling",near(Rate.speed(p,10000),if native then 5 else 7))
end
check("generic profile retains prototype attack rate",speed30/profile.AttackCooldown>2.5)
check("invalid AGI cannot poison clock",Rate.speed(profile,0/0)==1 and Rate.speed(profile,math.huge)==1 and Rate.speed(profile,-100)==1)
state=State.new(); check("speed admission",State.Request(state,profile,20,100,speed1)=="Started")
local attack=state.active; assert(attack)
check("speed scales windup, recovery and interval together",near(attack.hitAt-20,profile.HitDelay/speed1) and near(attack.endsAt-20,profile.AttackDuration/speed1) and near(state.nextAttackAt-20,profile.AttackCooldown/speed1))
for id=101,200 do State.Request(state,profile,20.01,id,speed1) end
check("spam cannot add attacks or future hits",state.attackSerial==1 and state.buffered==nil)
local nextAt=state.nextAttackAt
check("real early click buffers once",State.Request(state,profile,nextAt-0.05,201,speed1)=="Buffered" and State.Request(state,profile,nextAt-0.04,202,speed1)=="Rejected")
check("buffer does not fire early",State.TakeBuffer(state,nextAt-0.01)==nil)
State.Update(state,nextAt); local id,valid=State.TakeBuffer(state,nextAt); assert(id and valid)
check("buffer repeats same attack",State.Request(state,profile,nextAt,id,speed1)=="Started" and (state.active :: State.Attack).step==1)
State.Stun(state,nextAt+0.01,0.5,false)
check("stun cancels windup and buffer",State.ClaimHit(state,nextAt+0.2)==nil and state.active==nil and state.buffered==nil and State.Request(state,profile,nextAt+0.2,203)=="Rejected")
State.Stun(state,nextAt+0.4,0.5,false); State.Update(state,nextAt+0.6)
check("overlapping stun preserves later deadline",state.mode=="Stunned")
State.Update(state,nextAt+1); check("stun recovers",state.mode=="Idle")
State.Request(state,profile,nextAt+1,204); State.Kill(state)
check("death invalidates pending impact",State.ClaimHit(state,nextAt+1.3)==nil and state.active==nil and state.buffered==nil)
check("dead state cannot revive through clock",not State.Update(state,1000) and State.Request(state,profile,1000,205)=="Rejected")
state=State.new(); State.Request(state,profile,30,300); State.Request(state,profile,30.45,301); State.Update(state,31)
local expired,timely=State.TakeBuffer(state,31)
check("stale buffer and late impact discarded",expired==301 and not timely and State.ClaimHit(state,31)==nil)
check("invalid speed rejected before mutation",State.Request(State.new(),profile,40,400,0)=="Rejected" and State.Request(State.new(),profile,40,401,math.huge)=="Rejected")
check("physical armor retained",near(Progression.mitigate(100,0),100) and near(Progression.mitigate(100,100),50) and near(Progression.mitigate(100,50),100*100/150))
local melee = Config.Profiles.OrangeNinja
state = State.new()
State.Request(state, melee, 0, 1)
local swing = state.active
assert(swing)
check("melee windup still allows retreat", State.ContactSample(state, swing.hitAt - .001, melee.ContactWindow) == nil)
check("crossing target can enter during follow-through", State.ContactSample(state, swing.hitAt, melee.ContactWindow) == swing
	and State.ContactSample(state, swing.hitAt + .17, melee.ContactWindow) == swing)
check("late entry outside follow-through misses", State.ContactSample(state, swing.hitAt + .181, melee.ContactWindow) == nil)
swing.hitClaimed = true
check("a contact or dodge spends the swing", State.ContactSample(state, swing.hitAt + .09, melee.ContactWindow) == nil)
local function score(angle: number, distance: number, hero: boolean, preferred: boolean): number
	return Rate.aimScore(distance * math.sin(math.rad(angle)), distance * math.cos(math.rad(angle)), hero, preferred, 6)
end
for _,angle in {0, 2, 5} do
	check("aligned crowd at "..angle, score(angle, 4, true, false) < score(angle, 2, false, false))
end
check("near ties favour the held hero", score(3, 4, true, true) < score(0, 2, false, false))
check("centred minion can be last-hit over held hero", score(0, 2, false, false) < score(4, 4, true, true))
check("outside centre prefer precise angle to previous target", score(15, 3, false, false) < score(16, 4, true, true))
check("contact bounds", melee.HitboxSize.X == 6.5 and melee.MaxTargets == 1 and melee.MaxTargetDistance == 6)
check("large forms retain original profile", Config.Profiles.MadaraSusanoo.ContactWindow == .10
	and Config.Profiles.SasukeSusanoo.HitboxSize.X == 12 and Rate.startReach(13) == 13 + Rate.StartTolerance)
check("Kurama keeps its separate sweep", Config.Profiles.Kurama.ContactWindow == 0)
local lengths: {[string]: number} = {Shinobi=2, RockLee=3, MightGuy=3}
for style, count in lengths do
	local p = Config.Profiles[if style == "Shinobi" then "OrangeNinja" else style]
	local chain = State.new()
	local at = 10
	for index = 1, count+1 do
		assert(State.Request(chain, p, at, index, 1) == "Started")
		local current = chain.active
		assert(current)
		check(style.." advances and wraps "..index, current.step == (index-1)%count+1)
		check(style.." recovery covers contact "..index, at < current.hitAt and current.hitAt < current.endsAt and current.endsAt <= chain.nextAttackAt)
		at = chain.nextAttackAt
	end
	State.Request(chain, p, at+.5, 20)
	check(style.." resets after a pause", chain.step == 1)
	State.Stun(chain, at+.52, .1, true)
	check(style.." stun breaks the chain", chain.step == 0)
end
for _, sign in {-1, 1} do
	local angle = math.rad(sign * Rate.AssistAngle)
	check("arc includes outer corner "..sign, Rate.inStrikeCone(6*math.sin(angle), 6*math.cos(angle), 0, 6))
	angle = math.rad(sign * (Rate.AssistAngle + .1))
	check("sidestep clears arc "..sign, not Rate.inStrikeCone(3*math.sin(angle), 3*math.cos(angle), 0, 6))
end
check("contact rejects back, height and excess range", not Rate.inStrikeCone(0,-3,0,6)
	and not Rate.inStrikeCone(0,4,2.51,6) and not Rate.inStrikeCone(0,6.01,0,6))
-- Locked swings: facing is irrelevant, reach is horizontal from root to
-- root plus the body radius, the start tolerance and the impact leash.
check("lock reach ignores facing", Rate.withinReach(-6,0,0,6,0,0) and Rate.withinReach(0,0,-6,6,0,0)
	and Rate.withinReach(4.24,0,4.24,6,0,0))
do
	-- Another client's view of a swing from 10 to 10.6, impact at 10.15.
	local function view(now: number, gap: number) return Rate.swingView(now, 10, 10.15, 10.6, gap) end
	local t0, s0 = view(9.99, 3)
	local tMid, sMid = view(10.075, 3)
	local tHit, sHit = view(10.15, 3)
	local tEnd, sEnd = view(10.6, 3)
	local _, sFar = view(10.15, 40)
	local tNear, sNear = view(10.15, -2)
	check("swing view steps across the gap by the impact", t0 == 0 and s0 == 0 and tMid == 1 and math.abs(sMid - 1.5) < 1e-6
		and tHit == 1 and math.abs(sHit - 3) < 1e-6 and tEnd == 0 and sEnd == 0)
	check("swing view caps the step and never pushes back", math.abs(sFar - Rate.LungeLimit) < 1e-6 and tNear == 1 and sNear == 0)
	local _, back = view(10.375, 3)
	local turnIn = view(10.03, 3)
	check("swing view eases the turn and returns after impact", math.abs(turnIn - .5) < 1e-6 and math.abs(back - 1.5) < 1e-6
		and select(2, Rate.swingView(10.15, 10, 0, 10.6, 3)) > 0)
end
check("lock reach rejects excess range and height", not Rate.withinReach(6.01,0,0,6,0,0)
	and not Rate.withinReach(0,Rate.MaxRise+.01,1,6,0,0) and not Rate.withinReach(0,0/0,1,6,0,0))
check("start tolerance and leash extend only their own phase",
	Rate.withinReach(6+Rate.StartTolerance,0,0,6,0,Rate.StartTolerance) and not Rate.withinReach(6+Rate.StartTolerance+.01,0,0,6,0,Rate.StartTolerance)
	and Rate.withinReach(6+Rate.Leash,0,0,6,0,Rate.Leash) and not Rate.withinReach(6+Rate.Leash+.01,0,0,6,0,Rate.Leash))
check("leash covers what start admits", Rate.Leash > Rate.StartTolerance)
check("body radius extends a giant's reach", Rate.withinReach(9,0,0,6,3,0) and not Rate.withinReach(9,0,0,6,-3,0))
print(string.format("ALL PASS: %d basic attack/state checks",passed))
