--!nocheck
-- Inject the production damage, life and hazard services. No game clock, network
-- or datastore. Stub physics, equipment passives and the scoreboard only.
local function noop() end
local function yes() return true end
local function no() return false end
local function signal()
	local sink={}
	function sink:Connect(fn) self.fn=fn;return {Disconnect=noop} end
	function sink:Fire(...) if self.fn then self.fn(...) end end
	return sink
end
local function event()
	local e=signal()
	return {Event=e,Fire=function(_,...) e:Fire(...) end}
end
local debug={profilebegin=noop,profileend=noop}
local Instance={new=event}
local Random={new=noop}
local pending={}
local task={defer=function(fn) table.insert(pending,fn) end}
local function flush()
	for _,fn in pending do fn() end
	table.clear(pending)
end
local now=100
local workspace={GetServerTimeNow=function() return now end,GetAttribute=noop}
local ids=setmetatable({},{__index=function(_,key) return key end})
local shared={Game=ids,Abilities=ids,Config=ids,Combat=ids}
local script={Parent=ids}
local users={}
local players={
	PlayerRemoving=signal(),
	GetPlayerFromCharacter=function(_,m) return m.user end,
	GetPlayerByUserId=function(_,id) return users[id] end,
}
local game={Players=players,ReplicatedStorage={Shared=shared,WaitForChild=function() return shared end}}
function game:GetService(id) return self[id] end
local function actor(kind,team,id)
	local m={Parent=workspace,Name=kind,TeamId=team,RoundId=4,EntityKind=kind,AutonomousSummon=kind=="Summon",
		AncestryChanged=signal(),Humanoid={Health=5000,MaxHealth=5000,Died=signal()}}
	m.Humanoid.Parent=m
	function m.Humanoid:TakeDamage(amount)
		if self.Parent.ForceField then return end
		self.Health-=amount
		if self.Health<=0 then self.Died:Fire() end
	end
	function m:GetAttribute(key) return self[key] end
	function m:SetAttribute(key,v) self[key]=v end
	function m:GetPivot() return {Position=0} end
	function m:IsA(class) return class=="Model" end
	function m:IsDescendantOf(root) return self.Parent==root end
	m.HasTag=no
	m.FindFirstChildOfClass=m.GetAttribute
	if id then
		if kind=="Summon" then m.SummonOwner=id
		else
			m.user={UserId=id,TeamId=team,GetAttribute=m.GetAttribute}
			users[id]=m.user
		end
	end
	return m
end
local state={roundId=4,phase="InProgress"}
local modules={
	CombatMetrics=require("../src/server/Services/CombatMetrics"),
	TeamService={GetState=function() return state end,GetId=function(m) return m.TeamId end,
		IsParticipant=yes,IsNeutral=no,IsActive=yes,IsEnemy=function(a,b) return a.TeamId~=b.TeamId end},
	ArenaService={hit=noop},
	ArenaRules=require("../src/shared/Game/ArenaRules"),
	NejiDefinitions=require("../src/shared/Abilities/NejiDefinitions"),
	EnemyVisibility=require("../src/shared/Combat/EnemyVisibility"),
	StructureRules=require("../src/shared/Game/StructureRules"),
	ProgressionConfig=require("../src/shared/Config/ProgressionConfig"),
	ProgressionRules=require("../src/shared/Game/ProgressionRules"),
	ItemConfig=require("../src/shared/Config/ItemConfig"),
	WarcraftArmor=require("../src/shared/Combat/WarcraftArmor"),
	EquipmentRules=require("../src/shared/Game/EquipmentRules"),
	RewardLedger=require("../src/shared/Game/RewardLedger"),
	SasukeFireRules=require("../src/shared/Abilities/SasukeFireRules"),
	WorldUnits=require("../src/shared/Abilities/WorldUnits"),
	CharacterStatsService={Equipment=noop,GetForModel=function(m) return m.stats end},
	StructureService={CanReceive=yes},TowerRewardService={Confirmed=noop},FountainZone={Protects=no},
	OilStatusService={MissesAttack=no},
	EquipmentEffects={empowered=no,defend=function(_,_,amount) return amount end,
		absorb=function(_,amount) return amount end,threshold=noop,contact=noop,techniqueHit=noop},
}
local function require(id) return modules[id] end
local function lifeModule()
-- INSERT_CombatLifeService
end
modules.CombatLifeService=lifeModule()
local function damageModule()
-- INSERT_DamageService
end
local damage=damageModule()
local function fireModule()
-- INSERT_SasukeFireService
end
local fire=fireModule()
local death,bounties=0,0
local last
modules.CombatLifeService.Died.Event:Connect(function(e) death+=1;last=e end)
modules.CombatLifeService.SummonKilled.Event:Connect(function() bounties+=1 end)
for _,arena in {false,true} do
	local totals={}
	modules.CombatMetrics.begin(4,if arena then "Arena" else "SingleLane",now,function(id,key,value)
		totals[id]=totals[id] or {}
		totals[id][key]=(totals[id][key] or 0)+value
	end)
	local blue,red=if arena then "Arena_1" else "Blue",if arena then "Arena_2" else "Red"
	local owner,foe=actor("Hero",blue,1),actor("Hero",red,2)
	local summon,clone=actor("Summon",blue,1),actor("Summon",blue,1)
	clone.NativeNarutoClone,clone.OutgoingDamageMultiplier=true,.3
	local hp=foe.Humanoid
	for _,unit in {owner,foe,summon,clone} do unit.Arena=arena end
	foe.stats={Defense=20,GearArmor=0,BasicAttackReduction=0,MagicResistance=25}
	assert(damage.ApplyAttack(summon,hp,120)==100,"armor only")
	foe.stats.BasicAttackReduction=.25
	assert(damage.ApplyAttack(summon,hp,120)==75,"basic attack reduction")
	assert(damage.Apply(summon,hp,120,"Spell")==90,"magic resistance")
	assert(damage.ApplyAttack(clone,hp,120)==22.5,"clone multiplier applied once")
	assert(damage.ApplyAttack(clone,owner.Humanoid,120)==0,"friendly fire")
	for key,value in {NejiGuardUntil=now+1,MadaraGuardActive=true,ObitoPhase=true,ItachiSealed=true,
		KakashiBuried=true,NagatoHidden=true,KakashiDimension=true,ZabuzaHidden=72,ItachiHidden=true,
		BrushHidden=true,ObitoRealm=4,CombatDisabled=true,RoundId=3} do
		local previous=foe[key]
		foe[key]=value
		assert(not damage.CanDamage(summon,foe) and damage.Apply(summon,hp,100,"Pure")==0,key)
		foe[key]=previous
	end
	foe.ItachiHidden,foe.RevealedTo=true,blue
	assert(damage.CanDamage(summon,foe))
	foe.ItachiHidden,foe.RevealedTo=nil,nil
	if arena then
		foe.ArenaShield=now+2
		assert(not damage.CanDamage(summon,foe) and damage.Apply(summon,hp,100,"Pure")==0)
		assert(damage.Apply(owner,hp,100,"Amaterasu")==0)
		foe.ArenaShield=now
		assert(damage.CanDamage(summon,foe),"expired shield")
	end
	-- Black flames are an exception to friendly fire. A second ignition from
	-- the same caster must not add a second timer. Stop all ticks on reset.
	local burns=0
	fire.Configure({canBurn=damage.CanAmaterasuDamage,validBurn=function(s) return damage.CanAmaterasuSource(s.model) end,
		emit=function(_,name) if name=="BlackBurn" then burns+=1 end end,actors={},root=noop,
		burn=function(s,m,n) return damage.Apply(s.model,m.Humanoid,n,"Amaterasu") end})
	local source={model=owner}
	fire.Ignite(source,owner,800,now)
	fire.Ignite(source,owner,800,now)
	local before=owner.Humanoid.Health
	now+=.25
	fire.Update(now)
	assert(burns==1 and before-owner.Humanoid.Health==20,"self burn or duplicate burn")
	fire.Reset()
	now+=.5
	fire.Update(now)
	assert(before-owner.Humanoid.Health==20,"burn crossed round reset")
	if arena then
		for _,step in {1.75,1.5} do
			local original=hp.Health
			foe.ArenaShield=now+2
			fire.Ignite(source,foe,800,now)
			now+=step
			fire.Update(now)
			assert(hp.Health==original,"burn bypassed arena shield")
			now+=2-step
			fire.Update(now)
			assert(original-hp.Health==15,"expired shield replayed protected burn, damage "..(original-hp.Health))
			fire.Reset()
		end
	end
	local beforeKills,beforeBounties=death,bounties
	assert(damage.ApplyAttack(owner,hp,120)==75)
	assert(totals[1].FirstAttack==totals[1].FirstAction and not totals[1].SummonDamage)
	hp.Health=1
	assert(damage.ApplyAttack(clone,hp,120)==1)
	hp.Died:Fire()
	flush()
	assert(death==beforeKills+1 and last.killer.userId==1 and last.victimUserId==2 and #last.assists==0,
		"clone attributed once to owner")
	local hostileCopy=actor("Summon",red,2)
	hostileCopy.Humanoid.Health=1
	assert(damage.ApplyAttack(summon,hostileCopy.Humanoid,120)==1)
	modules.CombatLifeService.Record(summon,hostileCopy)
	flush()
	assert(death==beforeKills+1 and bounties==beforeBounties+1,"summon bounty cannot create a hero death")
	modules.CombatLifeService.Reset()
	modules.CombatMetrics.finish(4,1)
	assert(totals[1].CloneDamage==23.5 and totals[1].SummonDamage==265)
	assert(totals[2].DamageTaken==363.5+(if arena then 30 else 0))
	assert(totals[2].Protected==167+(if arena then 10 else 0),"clone multiplier and overkill cannot count as mitigation")
	print("PASS",if arena then "Arena" else "SingleLane","summon 100/75, spell 90, clone 22.5, armor, guards, burn, owner and duplicate death")
end
