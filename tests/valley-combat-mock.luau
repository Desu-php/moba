--!nocheck
-- Run with tests/run-valley-combat.ps1. Real production modules, simulated
-- clock and actors. Checks server decisions, not Roblox physics or rendering.
local Match=require("../src/shared/Game/MatchState")
local Jungle=require("../src/shared/Game/JungleRules")
local Config=require("../src/shared/Config/MinionConfig")
local Towers=require("../src/shared/Config/TowerConfig")
local Visibility=require("../src/shared/Combat/EnemyVisibility")
local shared={
	Config={MinionConfig=Config,TowerConfig=Towers},
	Game={
		LaneRules=require("../src/shared/Game/LaneRules"),TowerRules=require("../src/shared/Game/TowerRules"),
		StructureRules=require("../src/shared/Game/StructureRules"),MatchPacingRules=require("../src/shared/Game/MatchPacingRules"),
		JungleRules=Jungle,MapSceneryPlan=require("../src/shared/Game/MapSceneryPlan"),ValleyPlan=require("../src/shared/Game/ValleyPlan"),
	},
	Combat={MinionPoses=require("../src/shared/Combat/MinionPoses"),EnemyVisibility=Visibility,
		CombatState=require("../src/shared/Combat/CombatState")},
}
local services={MinionSlots=require("../src/server/Services/MinionSlots")}
services.CombatMetrics=require("../src/server/Services/CombatMetrics")
local function noop() end
local function yes() return true end
local function no() return false end
local function signal() return {Connect=function() return {Disconnect=noop} end} end
local function event() return {Event=signal()} end
local v={}
local function vec(x,y,z) return setmetatable({X=x,Y=y,Z=z},v) end
v.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
v.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
v.__mul=function(a,b)
	if type(b)=="number" then return vec(a.X*b,a.Y*b,a.Z*b) end
	return vec(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
v.__index=function(a,k)
	if k=="Dot" then return function(p,q) return p.X*q.X+p.Y*q.Y+p.Z*q.Z end end
	local length=math.sqrt(a:Dot(a))
	if k=="Magnitude" then return length elseif k=="Unit" then return a*(1/length) end
end
local zero=vec(0,0,0)
local Vector3={new=vec,zero=zero,yAxis=vec(0,1,0),zAxis=vec(0,0,1)}
local CFrame={new=function(p)
	if p~=zero then return p end
	return setmetatable({},{__mul=function(_,frame) return frame end})
end,Angles=function() return 1 end,
	lookAlong=function(p,dir) return {Position=p,LookVector=dir} end}
local Color3={fromRGB=noop,new=noop}
local Enum={PartType={},Material={}}
local OverlapParams,RaycastParams={new=function() return {} end},{new=function() return {} end}
local debug={profilebegin=noop,profileend=noop}
local objects,visible,guards={}, {}, {}
local methods={}
local function make(name,parent,class)
	local node=setmetatable({Name=name,Parent=parent,class=class or name,attr={}}, {__index=methods})
	table.insert(objects,node)
	return node
end
function methods:IsA(class) return class==self.class end
function methods:IsDescendantOf(p) return self.Parent==p or (self.Parent and self.Parent:IsDescendantOf(p)) end
function methods:SetAttribute(k,val) self.attr[k]=val end
function methods:GetAttribute(k) return self.attr[k] end
function methods:GetChildren()
	local all={}
	for _,item in objects do if item.Parent==self then table.insert(all,item) end end
	return all
end
function methods:FindFirstChild(name)
	for _,item in self:GetChildren() do if item.Name==name then return item end end
end
function methods:FindFirstChildOfClass(name)
	for _,item in self:GetChildren() do if item.class==name then return item end end
end
function methods:Destroy() self.Parent=nil end
local Instance={new=make}
local workspace=make("Workspace")
local now=0
workspace.GetServerTimeNow=function() return now end
workspace.Blockcast=noop
local blockedRadius=0
workspace.GetPartBoundsInBox=function(_,position) return if position.Magnitude<blockedRadius then {1} else {} end
local state=Match.new({"Blue","Red"})
local function actor(kind,team,position,hp)
	local m=make(team..kind,workspace,"Model")
	m.attr={TeamId=team,EntityKind=kind,RoundId=state.roundId}
	local root=make("HumanoidRootPart",m,"BasePart")
	root.Position,root.CanSetNetworkOwnership=position,no
	local life=make("Humanoid",m)
	life.Health,life.MaxHealth=hp or 1000,hp or 1000
	life.Died=signal()
	life.MoveTo=function(_,point) m.destination=point end
	life.Move=function(_,direction) m.destination=if direction.Magnitude>0 then root.Position+direction else nil end
	m.PrimaryPart,m.hp,m.AncestryChanged=root,life,signal()
	return m
end
local players=make("Players")
local roster={}
players.GetPlayers=function() return roster end
local game={ReplicatedStorage={Shared=shared,WaitForChild=function() return shared end},Players=players}
function game:GetService(name) return self[name] end
local script={Parent=services}
services.Parent={Game=shared.Game}
local function require(module) return module end
shared.Config.JungleConfig=(function()
-- LOAD JungleConfig
end)()
local function courtyard(x)
	local frame={Position=vec(x,0,-18),ZVector=Vector3.zAxis}
	return {Frame=setmetatable(frame,{__mul=function(f,p) return f.Position+p end}),CourtyardRadius=60}
end
local sides={Blue=courtyard(-200),Red=courtyard(200)}
shared.Config.MapConfig={Origin=zero,Teams=sides,teamsFor=function() return sides end}
local map=make("Map",workspace)
local spawns=make("SpawnPoints",map)
for id in sides do make("Mid",make(id,spawns),"BasePart").Position=zero end
local towers=make("Towers",map)
local function enemy(a,b) return Match.enemy(state,a.attr.TeamId,b.attr.TeamId) end
services.TeamService={GetState=function() return state end,IsEnemy=enemy,IsActive=yes,
	IsNeutral=function(m) return m.attr.TeamId=="Neutral" end,RegisterNeutral=noop,RemoveNeutral=noop}
services.GameModeService={Layout=function() return {id="SingleLane",lanes={"Mid"},tiers=1} end}
services.UnitGrid={cells={},refresh=noop,remove=noop,near=function(_,_,visit)
	for i,m in visible do if m.Parent and m.hp.Health>0 then visit(m,m.PrimaryPart,i) end end
end}
services.BaseService={GetAll=function() return {} end}
services.CombatLifeService={Register=noop,Remove=noop}
services.NpcStream={aim=noop,track=noop}
services.ForestControl={start=noop,stop=noop,update=noop}
services.KunaiSlow={multiplier=function() return 1 end}
services.AbilityTargetService={Visible=function(_,m) return not m.blocked end}
services.EconomyService={IsEligible=yes,AddGold=function(p,n) p.gold+=n end}
services.MinionFactory={Create=function(kind,team,_,pos,stats) return actor("Minion",team,pos,stats.MaxHealth) end}
services.NpcBody={combat=function(frame)
	local m=actor("Minion","Neutral",frame.Position)
	m.PrimaryPart.CFrame=frame
	table.insert(guards,m)
	return m
end}
services.FighterStateService={GetOrCreate=noop,Remove=noop,Get=function(m) return {logic={},root=m.PrimaryPart} end,
	ApplyKunaiSlow=function(m,duration) m.slow=duration end}
services.SummonCollision={Apply=noop}
services.CloneNavigation={Register=noop,Stop=noop,Hold=noop,Step=noop,Remove=noop}
services.NpcStrike={begin=function(m,target) m.swing=target return true end,cancel=noop,busy=no}
services.DamageService={AttackAttempt=event(),Aggression=event(),Applied=event(),CanAct=yes,CanUseBasicAttack=yes,
	CanDamage=function(a,b) return enemy(a,b) and not b.immune end,
	Apply=function(_,hp,amount) hp.Health-=amount return amount end}
services.StructureService=(function()
-- LOAD StructureService
end)()
local defense=(function()
-- LOAD TowerDefense
end)()
local rewards=(function()
-- LOAD TowerRewardService
end)()
local camps=(function()
-- LOAD JungleService
end)()
local posts=(function()
-- LOAD GuardService
end)()
local sight=(function()
-- LOAD DefenseSight
end)()
local warnings={}
local function warn(message) table.insert(warnings,message) end
local ai=(function()
-- LOAD MinionAIService
end)()

local structures=services.StructureService
local tower=actor("Tower","Red",zero,Towers.Health)
tower.Parent=towers
tower.attr.ManagedTower,tower.attr.Lane,tower.attr.AttackRange=true,"Mid",Towers.SingleLaneRange
local core=actor("Base","Red",vec(200,0,0))
structures.Register(core)
assert(not structures.CanReceive(core),"no tower registered during setup")
structures.Register(tower)
local creep=actor("Minion","Blue",vec(28,0,0))
creep.attr.MinionType,creep.attr.Lane="Melee","Mid"
for _,count in {1,2,3,4,5,1} do
	state.phase="InProgress"
	state.teams.Blue.count,state.teams.Red.count=count,count
	tower.hp.Health=Towers.Health
	tower.attr.RoundId,creep.attr.RoundId=state.roundId,state.roundId
	table.clear(roster)
	for team in sides do
		for i=1,count do
			local p=make(team..i,players)
			p.gold,p.attr.TeamId=0,team
			table.insert(roster,p)
		end
	end
	map:SetAttribute("ValleyBossEnabled",Jungle.valleyBoss(count,count))
	camps.Start(map,true)
	camps.Update(0)
	local group=camps.GetAll()
	assert(#group==(if count==1 then 4 else 5))
	for i,n in {1,1,3,3} do
		assert(#group[i].members==n and group[i].logic.mode=="Idle")
		assert(group[i].model.attr.RequiresProvocation and group[i].respawn==(if i<3 then 90 else 60))
	end
	camps.Update(359.99)
	if count>1 then assert(not group[5].model and group[5].marker.attr.SpawnAt==360) end
	camps.Update(360)
	if count>1 then
		local boss=group[5]
		assert(boss.kind=="CaveSerpent" and boss.model.hp.Health==3200)
		boss.model.hp.Health=0
		for _,t in {361,362,600.99} do camps.Update(t) end
		assert(not boss.model and boss.marker.attr.SpawnAt==601)
		camps.Update(601)
		assert(boss.model.hp.Health==3200)
	else assert(not group[5]) end
	camps.Reset()
	table.clear(guards)
	posts.Start(map,state.roundId)
	assert(#guards==4 and not structures.CanReceive(core))
	local source=actor("Hero","Blue",vec(12,0,0))
	local clone=actor("Summon","Blue",vec(3,0,0))
	visible={source,clone,guards[1]}
	assert(defense.multiplier(tower)==.25,"heroes, guards and clones cannot sustain siege")
	creep.PrimaryPart.Position=vec(28.01,0,0)
	table.insert(visible,creep)
	assert(defense.multiplier(tower)==.25)
	creep.PrimaryPart.Position=vec(28,0,0)
	assert(defense.multiplier(tower)==1)
	creep.hp.Health=0
	assert(defense.multiplier(tower)==.25)
	creep.hp.Health=creep.hp.MaxHealth
	for key,value in {RoundId=0,CombatDisabled=true,TeamId="Red"} do
		local original=creep.attr[key]
		creep.attr[key]=value
		assert(defense.multiplier(tower)==.25)
		creep.attr[key]=original
	end
	sight.Start(map)
	visible={source}
	for _,detector in {tower,guards[3]} do
		local dist=if detector==tower then 46 else 32
		local pos=detector.PrimaryPart.Position
		source.PrimaryPart.Position=pos-vec(dist,0,0)
		source.attr.ItachiHidden=true
		now+=1 sight.Update(now)
		assert(not Visibility.hidden(detector,source))
		source.attr.ItachiHidden,source.attr.ZabuzaHidden=nil,now
		source.PrimaryPart.Position=pos-vec(dist+.1,0,0)
		now+=1 sight.Update(now)
		assert(Visibility.hidden(detector,source))
		source.PrimaryPart.Position=pos-vec(dist,0,0)
		now+=1 sight.Update(now)
		assert(not Visibility.hidden(detector,source))
		source.blocked=true
		now+=1 sight.Update(now)
		assert(Visibility.hidden(detector,source))
		source.blocked=false
		source.attr.ObitoRealm=true
		now+=1 sight.Update(now)
		assert(Visibility.hidden(detector,source))
		source.attr.ObitoRealm,source.attr.ZabuzaHidden=nil,nil
	end
	sight.Stop()
	local melee=guards[3]
	local at=melee.PrimaryPart.Position
	source.PrimaryPart.Position,clone.PrimaryPart.Position,creep.PrimaryPart.Position=at+vec(4,0,0),at+vec(1,0,0),at+vec(2,0,0)
	visible={source,creep,clone}
	melee.hp.Health=1800
	clone.immune=true
	posts.Update(1)
	assert(melee.swing==source and not melee.attr.GuardCastAt,"hero priority, no cast for two")
	clone.immune=false
	posts.Update(2)
	assert(melee.attr.GuardCastAt==2 and melee.hp.Health==2040 and source.hp.Health==760)
	assert(guards[4].attr.GuardCastAt==2 and source.slow==2)
	posts.Update(3)
	assert(melee.attr.GuardCastAt==2 and melee.hp.Health==2040)
	tower.hp.Health=0
	assert(structures.CanReceive(core) and #guards==4,"guards never shield exposed core")
	rewards.Confirmed(creep,tower)
	rewards.Confirmed(source,tower)
	for _,p in roster do assert(p.gold==(if p.attr.TeamId=="Blue" then 50 else 0)) end
	assert(Match.eliminate(state,"Red",700) and state.winner=="Blue" and not Match.eliminate(state,"Blue",700))
	posts.Stop()
	assert(Match.reset(state))
	print("PASS Valley",count,"per team, wave shield, sight, guard, core, bounty, forest, boss",count>=2)
end

state.phase="InProgress"
structures.Remove(tower)
local route={vec(-44,0,0),zero,vec(44,0,0)}
local function approach(kind,distance,waiting)
	local target=actor("Hero","Red",zero)
	local wave=actor("Minion","Blue",vec(-distance,0,0))
	visible={target}
	blockedRadius=if waiting then Config.Types[kind].AttackRange else 0
	ai.SetRunning(true)
	ai.Register(wave,"Blue",kind,"Mid",route,Config.Types[kind],0)
	for step=1,100 do
		ai.Update(step*Config.UpdateInterval)
		if wave.swing then break end
		local goal=wave.destination
		-- Approximate MoveTo arrival. Never move through a blocked front.
		if goal and not waiting and (goal-wave.PrimaryPart.Position).Magnitude>1 then
			wave.PrimaryPart.Position=goal
		end
	end
	if waiting then
		assert(wave.attr.AIState=="Waiting" and not wave.swing,"occupied front")
		blockedRadius=0
		ai.Update(16)
		assert(wave.destination and wave.destination.Magnitude<Config.Types[kind].AttackRange,"free inner slot")
	else assert(wave.swing==target,kind.." stalled at "..distance.." state "..tostring(wave.attr.AIState)) end
	assert(#warnings==0 and wave.Parent,"unexpected recovery or despawn")
	ai.Reset()
end
for _,kind in {"Melee","Ranged"} do
	local reach=Config.Types[kind].AttackRange
	for _,extra in {.05,.3,.39} do approach(kind,reach+extra,false) end
	approach(kind,reach-.6+Config.Separation,true)
	approach(kind,reach-.6+Config.Separation+.9,true)
end
print("PASS Valley: melee and kunai advance through the last fraction of a stud, full fronts wait")

-- Stress the new branch at capacity with a separate target per unit. Only
-- the final two AI decisions are measured. No movement of real assemblies.
visible={}
local units={}
ai.SetRunning(true)
for i=1,Config.MaxActiveNPCs do
	local z=i*50
	local kind=Config.WaveComposition[1+(i-1)%#Config.WaveComposition]
	local stats=Config.Types[kind]
	local target=actor("Hero","Red",vec(0,0,z))
	local m=actor("Minion","Blue",vec(-stats.AttackRange-.3,0,z))
	table.insert(visible,target)
	units[m]=target
	ai.Register(m,"Blue",kind,"Mid",{vec(-44,0,z),vec(44,0,z)},stats,0)
end
ai.Update(.5)
for m in units do
	assert(m.destination and (m.destination-m.PrimaryPart.Position).Magnitude>1 and not m.swing)
	m.PrimaryPart.Position=m.destination
end
ai.Update(.65)
for m,target in units do assert(m.swing==target,"wrong target after closing gap") end
assert(#warnings==0)
print("PASS Valley: all",ai.GetCount(),"independent approaches lead to valid attack orders")
ai.Reset()
assert(ai.GetCount()==0)

-- A truly immobilized body must still emit the configured diagnostics.
local recovery={}
services.CombatMetrics.begin(9,"SingleLane",0,function(_,key,value,reason)
	if key=="LaneRecovery" then recovery[reason]=value end
end)
local trapped=actor("Minion","Blue",vec(-12,0,0))
trapped.PrimaryPart.Anchored=true
visible={actor("Hero","Red",zero)}
ai.SetRunning(true)
ai.Register(trapped,"Blue","Melee","Mid",route,Config.Types.Melee,0)
for step=1,100 do ai.Update(step*Config.UpdateInterval) end
assert(#warnings==4 and warnings[1]:find("Recovery 1/3",1,true) and warnings[4]:find("Despawn stuck",1,true))
for _,message in warnings do
	assert(message:find("id=1 pos=(-12.0,0.0,0.0) goalGap=7.60 target=Hero distance=12.00 slot=4.40 anchored=true",1,true))
end
assert(not trapped.Parent and ai.GetCount()==0)
services.CombatMetrics.finish(9,1)
assert(recovery.Attempt==3 and recovery.Despawn==1 and not recovery.Moved)
print("PASS Valley: immobilized test unit preserved three recovery warnings and the final despawn")

-- Release each minion after one forced recovery. Follow MoveTo orders in
-- speed-limited increments, including the lateral step and the return to the
-- same target. A warning or the Moved counter alone is not proof of arrival.
for cycle=1,3 do
	table.clear(warnings)
	local counters={}
	local epoch=9+cycle
	services.CombatMetrics.begin(epoch,"SingleLane",0,function(_,key,value,reason)
		if key=="LaneRecovery" then counters[reason]=value end
	end)
	ai.Reset()
	ai.SetRunning(true)
	visible={}
	local group={}
	for i=1,3*#Config.WaveComposition do
		local z=60*i
		local kind=Config.WaveComposition[(i-1)%#Config.WaveComposition+1]
		local stats=Config.Types[kind]
		local target=actor("Hero","Red",vec(0,0,z))
		local body=actor("Minion","Blue",vec(-stats.AttackRange-6,0,z))
		local routeZ={vec(-44,0,z),vec(44,0,z)}
		table.insert(visible,target)
		group[body]={target=target,stats=stats,origin=body.PrimaryPart.Position}
		ai.Register(body,"Blue",kind,"Mid",routeZ,stats,0)
	end
	for step=1,50 do
		now=step*Config.UpdateInterval
		ai.Update(now)
		if now<Config.StuckTime then continue end
		for body,item in group do
			if body.swing then continue end
			local root=body.PrimaryPart
			local delta=body.destination-root.Position
			if delta.Magnitude>1 then
				root.Position+=delta.Unit*math.min(delta.Magnitude,item.stats.WalkSpeed*Config.UpdateInterval)
			end
			if math.abs(root.Position.Z-item.origin.Z)>1 then item.detour=true end
		end
	end
	for body,item in group do
		assert(body.Parent and item.detour and body.swing==item.target)
		assert((body.PrimaryPart.Position-item.target.PrimaryPart.Position).Magnitude<=item.stats.AttackRange)
	end
	services.CombatMetrics.finish(epoch,1)
	assert(counters.Attempt==12 and counters.Moved==12 and not counters.Despawn and #warnings==12)
	print("PASS Valley recovery",cycle,"12 stationary, 12 moved, 12 attack orders in range, no despawn")
	ai.Reset()
end

-- Roll out three mirrored waves using the live clock and spawner, then stage
-- their Blue side together at the Red tower with no defenders. No collision,
-- defensive fire or windup simulation: damage is applied on the attack order.
do
	local rules=(function()
-- LOAD GameModeConfig
	end)()
	local plan=shared.Game.ValleyPlan
	shared.Config.GameModeConfig=rules
	services.TeamService.GetActiveTeams=function() return Match.active(state) end
	services.MinionAIService=ai
	services.MapBuilder={Route=function(_,_,reverse)
		local path={}
		for i,p in plan.Route do path[if reverse then #plan.Route+1-i else i]=vec(p[1],0,p[2]) end
		return path
	end}
	sides.Red.Reverse=true
	for team,side in sides do
		spawns:FindFirstChild(team):FindFirstChild("Mid").Position=services.MapBuilder.Route(map,"Mid",side.Reverse)[1]
	end
	local waves=(function()
-- LOAD MinionSpawnerService
	end)()
	waves.Start(map)
	local th=plan.Towers.Red
	tower.PrimaryPart.Position=vec(th[1],0,th[3])
	core.PrimaryPart.Position=vec(plan.FortressX,0,0)
	structures.Register(tower)
	local record=structures.Register(core)
	local hits={}
	local canDamage=services.DamageService.CanDamage
	local strike=services.NpcStrike.begin
	services.DamageService.CanDamage=function(a,b)
		return canDamage(a,b) and b.hp.Health>0 and structures.CanReceive(b)
	end
	services.BaseService.GetAll=function() return {record} end
	services.NpcStrike.begin=function(m,target,_,_,range,amount)
		assert(services.DamageService.CanDamage(m,target))
		assert((m.PrimaryPart.Position-target.PrimaryPart.Position).Magnitude<=range)
		assert(target==tower or target==core)
		if target==tower then assert(defense.multiplier(tower)==1) end
		hits[target]+=1
		target.hp.Health=math.max(0,target.hp.Health-amount)
		return true
	end
	for cycle=1,3 do
		state.phase="WaitingForPlayers"
		state.teams.Blue.count,state.teams.Red.count=5,5
		tower.attr.RoundId,core.attr.RoundId=state.roundId,state.roundId
		tower.hp.Health,core.hp.Health=Towers.Health,rules.BaseHealth
		hits[tower],hits[core]=0,0
		table.clear(warnings)
		assert(Match.advance(state,-rules.PreparationTime,10,2,rules.PreparationTime,Config.FirstWaveDelay))
		assert(Match.advance(state,0,10,2,rules.PreparationTime,Config.FirstWaveDelay))
		for frame=1,920 do
			now=frame/20
			if waves.HasRoom() and Match.waveDue(state,now,Config.WaveInterval) then
				assert(now==Config.FirstWaveDelay+(state.wave-1)*Config.WaveInterval)
				waves.Wave(state.wave,now)
			end
			waves.Step()
		end
		assert(state.wave==3 and ai.GetCount()==24 and waves.HasRoom())
		ai.RemoveTeam("Red")
		assert(ai.GetCount()==12)
		visible={}
		for m,npc in ai.GetAll() do
			local line=(npc.serial-1)//8
			local offset=((npc.serial-1)%8)//2
			m.attr.MinionType=npc.kind
			m.PrimaryPart.Position=tower.PrimaryPart.Position+vec(-10-line*5,0,(offset-1.5)*4.2)
			table.insert(visible,m)
		end
		ai.SetRunning(true)
		local step=0
		while core.hp.Health>0 and step<750 do
			step+=1
			now+=Config.UpdateInterval
			ai.Update(now)
			for m,npc in ai.GetAll() do
				if not m.destination then continue end
				local delta=m.destination-npc.root.Position
				if delta.Magnitude>1 then
					npc.root.Position+=delta.Unit*math.min(delta.Magnitude,npc.stats.WalkSpeed*Config.UpdateInterval)
				end
			end
		end
		assert(tower.hp.Health==0 and core.hp.Health==0 and Match.eliminate(state,"Red",now))
		assert(state.winner=="Blue" and not Match.eliminate(state,"Red",now))
		print("PASS Valley siege",cycle,"tower",hits[tower],"throne",hits[core],"steps",step,"warnings",#warnings)
		waves.Reset()
		assert(not next(ai.GetAll()) and ai.GetCount()==0 and Match.reset(state))
	end
	services.NpcStrike.begin=strike
	services.DamageService.CanDamage=canDamage
end

-- GuySenpu stuns a minion before applying a 35% slow. On a freshly spawned
-- creep the only copy of its original speed is the movement lock snapshot.
do
	game.Workspace=workspace
	players.GetPlayerFromCharacter=noop
	shared.Config.CombatConfig={DefaultProfile="Melee",Profiles={Melee={MaxKnockbackSpeed=90}}}
	shared.Abilities={}
	services.UnitGrid.track=noop
	function methods:HasTag(k) return self.attr[k]==true end
	function methods:AddTag(k) self.attr[k]=true end
	function methods:RemoveTag(k) self.attr[k]=nil end
	methods.Fire=noop
	local refresh,reflect
	services.EquipmentEffects={bindCombat=function(speed,illusion) refresh,reflect=speed,illusion end}
	local fighters=(function()
-- LOAD FighterStateService
	end)()
	assert(refresh==fighters.RefreshWalkSpeed and reflect==fighters.Illusion)
	for _,kind in {"Melee","Ranged"} do
		now=0
		local body=actor("Minion","Blue",vec(-63.1,36,-4.4))
		body.PrimaryPart.AssemblyLinearVelocity=zero
		local speed=Config.Types[kind].WalkSpeed
		body.hp.WalkSpeed=speed
		local f=assert(fighters.GetOrCreate(body))
		fighters.StunSpell(f,.3)
		body.attr.GuySlowFactor,body.attr.GuySlowUntil=.65,2
		fighters.RefreshWalkSpeed(body)
		assert(body.hp.WalkSpeed==0,"slow broke active stun")
		now=.31
		fighters.Update(f,now)
		local slowed=body.hp.WalkSpeed
		now=2.01
		body.attr.GuySlowFactor,body.attr.GuySlowUntil=nil,nil
		fighters.RefreshWalkSpeed(body)
		assert(math.abs(slowed-speed*.65)<.001 and body.hp.WalkSpeed==speed,
			string.format("%s: post-stun %.2f, post-slow %.2f",kind,slowed,body.hp.WalkSpeed))
	end
	print("PASS Valley: fresh melee and ranged minions recover from Guy stun and slow")
end

-- Repeat Arena -> Valley -> Arena -> Valley with no replicated Bases at all.
-- The monument may wait only on a ready Valley stage and only with a timeout.
do
	local waits=0
	local task={spawn=function(fn,...) fn(...) end,wait=function() error("unexpected poll") end}
	local storage=make("ReplicatedStorage")
	storage.Shared,storage.ChildAdded=shared,signal()
	game.ReplicatedStorage=storage
	players.LocalPlayer=make("Player",players)
	local board=make("SurvivalState",storage)
	make("Arena",make("Ground",map),"BasePart")
	make("ShinobiScenery",map)
	make("Jungle",map)
	make("JungleCamps",workspace)
	function methods:WaitForChild(key,timeout)
		if key=="Shared" then return shared end
		if key=="Bases" then
			assert(self==map and board.attr.MatchMode=="SingleLane" and map.attr.StageRoundId==board.attr.RoundId)
			assert(timeout and timeout>0 and timeout<=10,"unbounded Bases wait")
			waits+=1
			return nil
		end
		return assert(self:FindFirstChild(key),key)
	end
	function methods:GetAttributeChangedSignal(key)
		self.listeners=self.listeners or {}
		local list=self.listeners[key] or {}
		self.listeners[key]=list
		return {Connect=function(_,fn) table.insert(list,fn) end}
	end
	function methods:SetAttribute(key,value)
		self.attr[key]=value
		for _,fn in (self.listeners and self.listeners[key] or {}) do fn() end
	end
	local rounds=(function()
-- LOAD Controllers/RoundController
	end)()
	local script={Parent={Controllers={RoundController=rounds,LocalRigMedia={}}}}
	local function mountMonument()
-- LOAD GedoMonument.client
	end
	mountMonument()
	for id,mode in {"Arena","SingleLane","Arena","SingleLane"} do
		board:SetAttribute("RoundId",id)
		board:SetAttribute("MatchMode",mode)
		map:SetAttribute("BattlefieldMode",mode)
		map:SetAttribute("BattlefieldReady",true)
		board:SetAttribute("Phase","InProgress")
		map:SetAttribute("StageRoundId",id)
		assert(waits==math.floor(id/2))
		board:SetAttribute("Phase","Finished")
	end
	print("PASS GedoMonument: no Arena waits, two bounded Valley waits")
end
