--!nocheck
-- Appended to navigation-mock's controlled world. Exercise production
-- Spawn, Update, targeting, movement and the actual server strike queue.
wall=false
table.clear(tracked)
local players, units = {}, {}
workspace.Gravity=196.2
workspace.FallenPartsDestroyHeight=-500
function workspace:FindFirstChild() return {} end
V.zero=V.new(0,0,0)
Enum.HumanoidDisplayDistanceType={None=0}
-- Model pivots coincide with their anchored roots in this test.
CFrame.__index=CFrame
function CFrame.lookAlong(p,heading) return setmetatable({LookVector=heading.Unit,Position=p},CFrame) end
function CFrame.lookAt(p,q) return CFrame.lookAlong(p,q-p) end
function CFrame.__add(cf,offset) return CFrame.lookAlong(cf.Position+offset,cf.LookVector) end
function CFrame.__sub(cf,offset) return cf+offset*(-1) end
function CFrame:ToObjectSpace(other) return {Position=other.Position-self.Position} end
function CFrame.__mul(cf,offset) assert(offset.Position.Magnitude<.001);return cf end
local debug={profilebegin=noop,profileend=noop}
local Instance={new=function() return {Fire=noop} end}
local function body(x,z,kind)
	local m=model(x,z)
	m.Name=kind
	m.Parent=workspace
	m.attributes.EntityKind=kind
	m.root.CFrame=CFrame.lookAt(m.root.Position,m.root.Position+V.new(0,0,-1))
	m.root.Parent=m
	function m.root:IsA(k) return k=="BasePart" end
	m.hp={Health=100,MaxHealth=100,HipHeight=2,WalkSpeed=16,Parent=m}
	function m:GetPivot() return self.root.CFrame end
	function m:PivotTo(cf) self.root.CFrame=cf;self.root.Position=cf.Position end
	function m:HasTag() return false end
	function m:FindFirstChild(k) return if k=="HumanoidRootPart" then self.root else nil end
	function m:FindFirstChildOfClass(k) return if k=="Humanoid" then self.hp else nil end
	function m:Destroy() self.Parent=nil; tracked[self]=nil end
	return m
end
local function signal()
	return {Event={Connect=function(self,f) self.fire=f end}}
end
local hits,scans=0,0
local damage={Applied=signal(),AttackAttempt=signal(),CanAct=function() return true end,CanUseBasicAttack=function() return true end,
	-- Ground effects can damage a concealed unit. Tracking one requires sight as well.
	CanDamage=function(_,target) return target.Parent and target.hp.Health>0 end,
	ApplyAttack=function(_,hp,amount) hits+=1;return amount end}
local names=setmetatable({},{__index=function(_,k) return k end})
local shared={Abilities=names,Combat=names,Config=names,Game=names}
local script={Parent=names}
local game={ReplicatedStorage={Shared=shared},GetService=function(_,k)
	return if k=="Players" then players elseif k=="Workspace" then workspace else {Shared=shared,WaitForChild=function() return shared end}
end}
local modules={
	TeamService={IsEnemy=function(_,m) return not m.ally end},
	CombatLifeService={Register=function(m) m:SetAttribute("LifeId",1) end},
	DamageService=damage,AbilityTargetService={Visible=function(_,target) return not target.wall end},
	StructureService={GetAll=function() return {} end},CloneNavigation=Navigation,
	UnitGrid={refresh=noop,near=function(_,_,visit)
		scans+=1
		for i,m in units do visit(m,m.root,i) end
	end},
	CloneAutonomyPolicy=originalRequire("../src/shared/Abilities/CloneAutonomyPolicy"),
	CloneNavigationPolicy=originalRequire("../src/shared/Abilities/CloneNavigationPolicy"),
	CloneState=originalRequire("../src/shared/Abilities/CloneState"),
	CloneFormRules=originalRequire("../src/shared/Abilities/CloneFormRules"),
	NarutoRules=originalRequire("../src/shared/Abilities/NarutoRules"),
	NarutoDefinitions=originalRequire("../src/shared/Abilities/NarutoDefinitions"),
	WorldUnits=originalRequire("../src/shared/Abilities/WorldUnits"),
	CombatConfig=originalRequire("../src/shared/Config/CombatConfig"),
	CombatState=originalRequire("../src/shared/Combat/CombatState"),
	BasicAttackRules=originalRequire("../src/shared/Combat/BasicAttackRules"),
	AbilityReach=originalRequire("../src/shared/Combat/AbilityReach"),
	MeleeHistory=originalRequire("../src/server/Services/MeleeHistory"),
	MeleeQuery={IsFiniteCFrame=function(cf) return cf.Position.Magnitude<math.huge end},
	EnemyVisibility=originalRequire("../src/shared/Combat/EnemyVisibility"),
	NarutoSleepService={CanWakeAlly=function() return false end},
	StructureRules={isStructure=function() return false end},
	KunaiSlow={multiplier=function() return 1 end},
	FighterStateService={Get=noop,GetOrCreate=noop,Remove=noop,GetWalkSpeed=function(m) return m.hp.WalkSpeed end},SummonCollision={Apply=noop},
	NpcBody={create=function() return body(0,0,"Summon") end},OilStatusService={Movement=function() return 1 end},
	CharacterStatsService={Get=function() return {WalkSpeed=16.875,Agility=0,AttackDamageMultiplier=1,AttackDamageBonus=200,GearAttack=200} end}
}
local function require(k) return modules[k] end
local function melee()
-- MELEE_UNDER_TEST
end
modules.MeleeStrike=melee()
local function npcStrike()
-- NPC_STRIKE_UNDER_TEST
end
modules.NpcStrike=npcStrike()
local function targeting()
-- TARGETING_UNDER_TEST
end
modules.SummonTargeting=targeting()
local function service()
-- SUMMONS_UNDER_TEST
end
local summons=service()
local caster=body(0,0,"Hero")
local player={Character=caster,Parent=players,UserId=1}
do
	local summon=body(0,0,"Summon")
	local enemy=body(6,0,"Hero")
	local other=body(11,0,"Minion")
	local profile={acquire=20,pursue=20}
	units={enemy,other}
	local function pick(current)
		return modules.SummonTargeting.choose(summon,summon.root.Position,current,profile)
	end
	for _,teams in {{"Blue","Red"},{"Arena_1","Arena_2"}} do
		summon.attributes.TeamId,enemy.attributes.TeamId=teams[1],teams[2]
		summon.attributes.RoundId,enemy.attributes.RoundId=9,9
		for _,key in {"KakashiConcealed","ZabuzaHidden","ItachiHidden","BrushHidden"} do
			assert(pick(nil)==enemy,"visible hero before creep")
			enemy.attributes[key]=if key=="ZabuzaHidden" then 42 else true
			assert(pick(nil)==other,"summon acquired hidden "..key)
			assert(pick(enemy)==other,"summon tracked hidden "..key)
			enemy.attributes.RevealedTo=teams[1]
			assert(pick(nil)==enemy,"defense sight did not restore "..key)
			enemy.attributes.ItachiSealed=true
			assert(pick(enemy)==other,"detection exposed a sealed body")
			enemy.attributes.ItachiSealed=nil
			enemy.attributes.RevealedTo=nil
			enemy.attributes[key]=nil
		end
	end
	units={}
	enemy:Destroy();other:Destroy();summon:Destroy()
	print("PASS summon acquisition, pursuit, stealth, team reveal and seal")
end
do
	local wild=body(6,0,"Minion")
	wild.attributes.RequiresProvocation=true
	local summon=body(0,0,"Summon")
	local function pick()
		return modules.SummonTargeting.choose(summon,summon.root.Position,wild,{acquire=20,pursue=20})
	end
	wild.attributes.AIState="Idle"
	assert(pick()==nil,"a passing clone woke an idle valley camp")
	wild.attributes.AIState="Chasing"
	assert(pick()==wild,"clone cannot help clear an engaged camp")
	wild.attributes.AIState="Returning"
	assert(pick()==nil,"clone followed a returning camp")
	wild.attributes.RequiresProvocation=nil
	wild.attributes.AIState="Idle"
	assert(pick()==wild,"classic jungle selection changed")
	wild:Destroy()
	summon:Destroy()
end
local function spawn(n)
	summons.Reset()
	assert(modules.NpcStrike.count()==0,"removed clones must not retain attacks")
	caster.root.Position=V.new(0,3,0)
	caster.root.CFrame=CFrame.lookAt(caster.root.Position,V.new(0,3,-1))
	caster.attributes.KuramaActive=n==4
	local state=modules.CloneState.new("1",1,1)
	for i=1,n do
		local c={id=i,expiresAt=now+20,hasPayload=false}
		state.clones[i]=c
		assert(summons.Spawn(player,caster,state,c,{}))
	end
end
local function ticks(n)
	for _=1,n do
		now+=1/20
		modules.NpcStrike.update(now)
		summons.Update(now,1/20,noop)
		flush()
	end
end
local function coverScene()
	units={}
	scans=0
	hits=0
	spawn(30)
	ticks(20)
	assert(scans<=5,"one scan per pack")
	local enemy1,enemy2,creep=body(0,-10,"Hero"),body(4,-3,"Hero"),body(0,-1,"Minion")
	local ally=body(2,1,"Hero")
	ally.ally=true
	units={creep,enemy1,enemy2,ally}
	damage.AttackAttempt.Event.fire(caster,enemy1)
	damage.Applied.Event.fire(enemy2,caster,1)
	ticks(15)
	local assigned,guards,front=0,0,0
	for m,r in summons.GetAll() do
		if r.assignedTarget==enemy1 then assigned+=1 end
		if r.role=="Guard" and r.assignedTarget==enemy2 then guards+=1 end
		if r.front==enemy1 then front+=1 end
	end
	return assigned>=8 and guards==4 and front==8,enemy1,enemy2,ally
end
-- Optional repeated scene after tests/run-clone-navigation.ps1:
-- luau build/clone-squad.generated.luau -a guard-stress
if ...=="guard-stress" then
	local misses=0
	local started=os.clock()
	for _=1,120 do
		if not coverScene() then misses+=1 end
	end
	print("guard assignment failures",misses,"of",120,"ms",(os.clock()-started)*1000)
	assert(misses==0,"guard priority changed between identical encounters")
	return
end
do
	-- The owner's attacker is already surrounded. A guard must still protect
	-- the owner even if it was following the owner's unoccupied attack target.
	local guard=body(-7.6,15.6,"Summon")
	local focus,threat=body(0,-10,"Hero"),body(4,-3,"Hero")
	units={focus,threat}
	local point=caster.root.Position
	local pack=modules.SummonTargeting.scan(caster,point,48,now)
	pack.focus,pack.threat=focus,threat
	local counts={[threat]=modules.CloneNavigationPolicy.FrontlineLimit,[focus]=0}
	local profile=modules.CloneAutonomyPolicy
	local policy={acquire=profile.AcquireRadius,pursue=profile.PursueRadius,leash=profile.OwnerLeash}
	local function selectHero(role,previous)
		return modules.SummonTargeting.choose(guard,guard.root.Position,previous,policy,point,counts,{
			pack=pack,role=role,charged=false,withdrawing=false,
		})
	end
	assert(selectHero("Guard",nil)==threat,"guard priority changed with crowding")
	assert(selectHero("Guard",focus)==threat,"guard kept its previous focus")
	assert(selectHero("Assault",nil)==focus,"assault lost owner focus")
	threat.wall=true
	assert(selectHero("Guard",threat)==focus,"guard tracked a blocked threat")
	threat.wall=nil
	threat.attributes.KakashiConcealed=true
	assert(selectHero("Guard",threat)==focus,"guard tracked an invisible threat")
	threat.attributes.KakashiConcealed=nil
	assert(selectHero("Guard",focus)==threat,"guard ignored a visible attacker")
	threat.hp.Health=0
	assert(selectHero("Guard",threat)==focus,"guard tracked a dead threat")
	units={}
	guard:Destroy();focus:Destroy();threat:Destroy()
	print("PASS guard and assault priorities, crowded target, occlusion, concealment, reveal and death")
end
for _,n in {3,7,30,4} do
	for k=0,7 do
		spawn(n)
		ticks(5)
		local before={}
		for m,r in summons.GetAll() do
			assert(r.attackDamage == modules.CombatConfig.Profiles.OrangeNinja.Damage, "clone inherited flat item attack")
			assert(r.root.Position.Z>0,"spawn in rear")
			before[m]=r.root.Position
		end
		caster.root.CFrame=CFrame.lookAt(caster.root.Position,V.new(0,3,1))
		ticks(10)
		for m,r in summons.GetAll() do assert((before[m]-r.root.Position).Magnitude<.001,"turn in place") end
		local theta=k*math.pi/4
		caster.root.Position=V.new(75*math.cos(theta),3,75*math.sin(theta))
		ticks(260)
		for m,r in summons.GetAll() do before[m]=r.root.Position end
		ticks(40)
		local returning,moving=0,0
		for m,r in summons.GetAll() do
			if r.returning then returning+=1 end
			if (before[m]-r.root.Position).Magnitude>.1 then moving+=1 end
		end
		assert(summons.GetCount()==n)
		assert(returning+moving==0, string.format("regroup %d/%d: %d returning, %d moving",n,k,returning,moving))
	end
end
print("PASS 32 regroup routes with no stuck return or idle movement")
for _,n in {3,7,30,4} do
	spawn(n)
	for step=1,120 do
		local direction=if step<=40 then V.new(0,0,-1) elseif step<=80 then V.new(1,0,0) else V.new(0,0,1)
		caster.root.Position+=direction*(16.875/20)
		caster.root.CFrame=CFrame.lookAt(caster.root.Position,caster.root.Position+direction)
		ticks(1)
	end
	ticks(120)
	local before={}
	for m,r in summons.GetAll() do before[m]=r.root.Position end
	ticks(40)
	for m,r in summons.GetAll() do
		assert(r.root.Position.Z<=caster.root.Position.Z,"clear forward lane after two turns")
		assert((r.root.Position-before[m]).Magnitude<.1,"stand still after two turns")
	end
end
print("PASS moving formations, two turns and idle")
spawn(30)
for i=1,36 do
	caster.root.Position+=V.new(.8,0,0)
	ticks(1)
end
ticks(60)
for _,r in summons.GetAll() do
	assert(r.root.Position.Z>0,"strafing keeps the view clear")
end
local blockcast=workspace.Blockcast
function workspace:Blockcast(cf,size,d)
	if d.Z>2 then return {Distance=2} end
	return blockcast(self,cf,size,d)
end
spawn(30)
ticks(20)
local positions={}
for _,r in summons.GetAll() do
	local p=r.root.Position
	assert(math.abs(p.X)>=6 and p.Z<=2,"leave center clear by a rear wall")
	for _,other in positions do assert((other-p).Magnitude>2.35,"wall must not collapse spawn positions") end
	table.insert(positions,p)
end
workspace.Blockcast=blockcast
print("PASS lateral movement and 30 distinct wall spawns")
spawn(7)
local chaser=body(0,-4,"Hero")
units={chaser}
ticks(15)
for i=1,28 do
	caster.root.Position+=V.new(0,0,.8)
	ticks(1)
end
local pursuing=0
for _,r in summons.GetAll() do if r.assignedTarget then pursuing+=1 end end
assert(pursuing<=2,"break pursuit when owner retreats")
chaser.root.Position=caster.root.Position-V.new(0,0,9)
damage.AttackAttempt.Event.fire(chaser,caster)
ticks(10)
local intercept=0
for _,r in summons.GetAll() do if r.assignedTarget==chaser then intercept+=1 end end
assert(intercept>0,"cover re-engages a chaser")
print("PASS retreat and interception")
spawn(10)
local far=body(0,-6,"Hero")
local near=body(0,3,"Minion")
units={near,far}
local charged
for _,r in summons.GetAll() do
	if r.slot==10 then charged=r; r.clone.hasPayload=true end
end
ticks(6)
assert(charged.front==far and charged.assignedTarget==far,"charged clone gets contact before uncharged clones and ignores a nearer creep")
local fixed={}
for m,r in summons.GetAll() do if r.front then fixed[m]=true end end
charged.clone.hasPayload=false
ticks(48)
for m in fixed do assert(summons.GetAll()[m].front==far,"swing does not rotate the front line") end
far.wall=true
ticks(12)
for _,r in summons.GetAll() do assert(r.assignedTarget~=far,"do not chase a hero through a wall") end
print("PASS Rasengan, stable contacts and occlusion")
local covered,enemy1,enemy2,ally=coverScene()
assert(covered,"focus, cover, frontline cap")
ticks(40)
assert(hits>0,"engage without commands")
enemy1.hp.Health=0
ticks(12)
for _,r in summons.GetAll() do assert(r.assignedTarget~=enemy1,"dead target released") end
enemy2.attributes.KakashiConcealed=true
ticks(15)
for _,r in summons.GetAll() do
	assert(r.assignedTarget~=enemy2,"hidden target released")
	assert(r.assignedTarget~=ally,"allies never targeted")
end
units={}
ticks(400)
assert(summons.GetCount()==0,"expiry")
print("PASS squad spawn, stationary turn, shared scan, focus, guard, attacks, retarget and expiry")

local function firstSwing()
	hits=0
	spawn(1)
	local clone=next(summons.GetAll())
	local runner=body(0,-6,"Hero")
	units={runner}
	for _=1,100 do
		ticks(1)
		if modules.NpcStrike.busy(clone) then
			assert(clone:GetAttribute("SummonSwingAt")==now and hits==0,"no damage on admission")
			assert(clone:GetAttribute("SummonSwingWindup")==.1 and clone:GetAttribute("SummonSwingDuration")==.28)
			return clone,runner
		end
	end
	error("clone never started its attack")
end
local clone,runner=firstSwing()
local feet=clone.root.Position
local delta=runner.root.Position-feet
local heading=V.new(delta.X,0,delta.Z).Unit
assert(clone.root.CFrame.LookVector:Dot(heading)>.999,"turn toward locked enemy")
for i=1,5 do
	runner:PivotTo(CFrame.lookAlong(runner.root.Position+heading*.8,heading))
	ticks(1)
	assert((clone.root.Position-feet).Magnitude<.001 and modules.NpcStrike.busy(clone),"hold through swing")
	if i==1 then assert(hits==0,"no damage before contact") end
	if i>=3 then assert(hits==1,"one hit on moving target") end
end
ticks(2)
assert(not modules.NpcStrike.busy(clone) and (clone.root.Position-feet).Magnitude>.05,"resume after recovery")
print("PASS clone facing, windup, one hit on a runner, stationary recovery and renewed pursuit")

for _,interrupt in {"wall","respawn","stun","remove"} do
	local attacker,target=firstSwing()
	if interrupt=="wall" then target.wall=true
	elseif interrupt=="respawn" then target:SetAttribute("LifeId",2)
	elseif interrupt=="stun" then attacker:SetAttribute("CombatStunUntil",now+1)
	else summons.Remove(attacker) end
	ticks(7)
	assert(hits==0 and modules.NpcStrike.count()==0,"stale contact after "..interrupt)
end
print("PASS clone windup interrupted by occlusion, changed life, stun and despawn")

local swinging = firstSwing()
local group = summons.GetAll()[swinging].state
local ally = body(40,0,"Hero")
local other = {Character=ally,Parent=players,UserId=2}
local secondGroup = modules.CloneState.new("2",1,1)
local rules = modules.CloneState.configure(modules.NarutoDefinitions.Clones)
local burst = assert(rules.begin(secondGroup,now,1,30,38))
for i=1,30 do
	local c = assert(rules.spawnOne(secondGroup,burst,now+i*.02,true,false))
	assert(summons.Spawn(other,ally,secondGroup,c,{}))
end
assert(summons.GetCount()==31)
modules.CloneState.newLife(group,2)
summons.ClearOwner(player)
summons.ClearOwner(player)
assert(not swinging.Parent and not modules.NpcStrike.busy(swinging))
units={}
ticks(7)
assert(hits==0 and summons.GetCount()==30 and not next(group.clones))
for model,record in summons.GetAll() do
	assert(record.owner==other and model.Parent and secondGroup.clones[record.clone.id]==record.clone)
end
modules.CloneState.newLife(secondGroup,2)
summons.ClearOwner(other)
assert(summons.GetCount()==0 and modules.NpcStrike.count()==0)
print("PASS owner death cancels the pending strike, isolates 30 other clones and tolerates repeated cleanup")
