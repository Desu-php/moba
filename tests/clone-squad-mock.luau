--!nocheck
-- Appended to navigation-mock's controlled world. Exercise production
-- Spawn, Update, targeting and movement without a live player or DataModel.
wall=false
table.clear(tracked)
local players, units = {}, {}
workspace.Gravity=196.2
workspace.FallenPartsDestroyHeight=-500
function workspace:FindFirstChild() return {} end
V.zero=V.new(0,0,0)
Enum.HumanoidDisplayDistanceType={None=0}
function CFrame.lookAt(p,q) return {LookVector=(q-p).Unit,Position=p} end
local Instance={new=function() return {Fire=noop} end}
local function body(x,z,kind)
	local m=model(x,z)
	m.Name=kind
	m.Parent=workspace
	m.attributes.EntityKind=kind
	m.root.CFrame=CFrame.lookAt(m.root.Position,m.root.Position+V.new(0,0,-1))
	m.root.Parent=m
	function m.root:IsA(k) return k=="BasePart" end
	m.hp={Health=100,MaxHealth=100,HipHeight=2,Parent=m}
	function m:FindFirstChild(k) return if k=="HumanoidRootPart" then self.root else nil end
	function m:FindFirstChildOfClass(k) return if k=="Humanoid" then self.hp else nil end
	function m:Destroy() self.Parent=nil; tracked[self]=nil end
	return m
end
local function signal()
	return {Event={Connect=function(self,f) self.fire=f end}}
end
local hits,scans=0,0
local damage={Applied=signal(),AttackAttempt=signal(),CanAct=function() return true end,
	CanDamage=function(_,target) return target.Parent and target.hp.Health>0 and not target.hidden end,
	ApplyAttack=function() hits+=1 end}
local names=setmetatable({},{__index=function(_,k) return k end})
local shared={Abilities=names,Combat=names,Config=names}
local script={Parent=names}
local game={ReplicatedStorage={Shared=shared},GetService=function(_,k)
	return if k=="Players" then players else {WaitForChild=function() return shared end}
end}
local modules={
	TeamService={IsEnemy=function(_,m) return not m.ally end},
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
	CombatConfig={Profiles={OrangeNinja={Damage=20,DamageDice=1,DamageSides=4}}},
	BasicAttackRules={roll=function() return 1 end},KunaiSlow={multiplier=function() return 1 end},
	FighterStateService={Get=noop,GetOrCreate=noop,Remove=noop},SummonCollision={Apply=noop},
	NpcBody={create=function() return body(0,0,"Summon") end},OilStatusService={Movement=function() return 1 end},
	CharacterStatsService={Get=function() return {WalkSpeed=16.875,Agility=0,AttackDamageMultiplier=1,AttackDamageBonus=0,GearAttack=0} end}
}
local function require(k) return modules[k] end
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
local function spawn(n)
	summons.Reset()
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
		summons.Update(now,1/20,noop)
		flush()
	end
end
for _,n in {3,7,30,4} do
	for k=0,7 do
		spawn(n)
		ticks(5)
		local before={}
		for m,r in summons.GetAll() do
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
assert(assigned>=8 and guards==4 and front==8,"focus, cover, frontline cap")
ticks(40)
assert(hits>0,"engage without commands")
enemy1.hp.Health=0
ticks(12)
for _,r in summons.GetAll() do assert(r.assignedTarget~=enemy1,"dead target released") end
enemy2.hidden=true
ticks(15)
for _,r in summons.GetAll() do
	assert(r.assignedTarget~=enemy2,"hidden target released")
	assert(r.assignedTarget~=ally,"allies never targeted")
end
units={}
ticks(400)
assert(summons.GetCount()==0,"expiry")
print("PASS squad spawn, stationary turn, shared scan, focus, guard, attacks, retarget and expiry")
