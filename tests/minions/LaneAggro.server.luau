--!nocheck
-- Run as a server Script in an isolated solo Studio match.
assert(game:GetService("RunService"):IsStudio())
local services=game.ServerScriptService.Server.Services
local shared=game.ReplicatedStorage.Shared
local ai=require(services.MinionAIService)
local factory=require(services.MinionFactory)
local fighters=require(services.FighterStateService)
local damage=require(services.DamageService)
local strike=require(services.NpcStrike)
local match=require(services.MatchService)
local config=require(shared.Config.MinionConfig)
local heartbeat=game:GetService("RunService").Heartbeat
local now=function() return workspace:GetServerTimeNow() end
local function untilTrue(predicate,seconds,label)
	local endAt=now()+seconds
	repeat if predicate() then return end;heartbeat:Wait() until now()>endAt
	error(label)
end
local function run()
	untilTrue(function() return match.GetState() and match.GetState().phase=="InProgress" end,40,"solo match")
	match.GetState().nextWaveAt=now()+10000
	ai.Reset();ai.SetRunning(true)
	local room=Instance.new("Folder");room.Name="LaneAggroFixture";room.Parent=workspace
	local floor=Instance.new("Part");floor.Size=Vector3.new(240,2,200);floor.Anchored=true
	floor.Position=Vector3.new(800,500,800);floor.Parent=workspace
	local center=Vector3.new(800,504,800)
	local route={center-Vector3.xAxis*100,center,center+Vector3.xAxis*95}
	local function unit(name,team,pos,kind,lane,register)
		local stats=table.clone(config.Types[kind]);stats.MaxHealth=3000
		local m=factory.Create(kind,team,Color3.new(1,1,1),pos,stats)
		m.Name=name;m:SetAttribute("RoundId",match.GetState().roundId);m:SetAttribute("Lane",lane);m.Parent=room
		if register then ai.Register(m,team,kind,lane,route,stats)
		else m.PrimaryPart.Anchored=true;fighters.GetOrCreate(m) end
		return m
	end
	local creep=unit("MidMelee","Blue",center,"Melee","Mid",true)
	local ranged=unit("MidRanged","Blue",center+Vector3.new(-6,0,4),"Ranged","Mid",true)
	local meleeAI,rangedAI=ai.GetAll()[creep],ai.GetAll()[ranged]
	local stranger=unit("ForeignWave","Red",center+Vector3.xAxis*6,"Melee","Top",false)
	local started=now()
	while now()-started<1.5 do
		heartbeat:Wait()
		assert(meleeAI.target~=stranger and rangedAI.target~=stranger,"chased another lane's creep")
	end
	stranger:Destroy()
	local bait=unit("Bait","Red",creep.PrimaryPart.Position+Vector3.new(4,0,0),"Melee","Mid",false)
	untilTrue(function()return meleeAI.target==bait and rangedAI.target==bait end,2,"failed to engage opposing wave")
	local origin=creep.PrimaryPart.Position
	local initial=bait.PrimaryPart.Position
	local start=now();local furthest=0
	while now()-start<7 do
		bait:PivotTo(CFrame.new(initial+Vector3.zAxis*math.min(78,(now()-start)*10)))
		furthest=math.max(furthest,creep.PrimaryPart.Position.Z-origin.Z,ranged.PrimaryPart.Position.Z-origin.Z)
		heartbeat:Wait()
	end
	script:SetAttribute("FurthestSideways",furthest)
	assert(furthest>4 and furthest<35,"unbounded pursuit or creep ignored nearby bait")
	assert(meleeAI.target~=bait and rangedAI.target~=bait,"wave still chasing")
	untilTrue(function()return math.abs(creep.PrimaryPart.Position.Z-center.Z)<8 and creep.PrimaryPart.Position.X>origin.X+12 end,10,"wave failed to rejoin and advance")
	bait:Destroy()
	local front=creep.PrimaryPart.Position
	local enemy=unit("EnemyFront","Red",front+Vector3.xAxis*4,"Melee","Mid",false)
	local contactAt=nil
	local hook=damage.Applied.Event:Connect(function(a,t)
		if a==creep and t==enemy then contactAt=now() end
	end)
	untilTrue(function()return meleeAI.target==enemy and strike.busy(creep) end,3,"missing windup")
	local due=creep:GetAttribute("MinionAttackAt")
	assert(not contactAt and due>now(),"damage before contact")
	untilTrue(function()return contactAt~=nil end,1,"frontline fight")
	assert(contactAt>=due-.005,"early melee impact")
	hook:Disconnect()
	assert(meleeAI.aimTarget==enemy.PrimaryPart,"aim reference missing on attack")
	assert(creep:GetAttribute("MinionAim")==nil,"position updates should stay local")
	assert(math.abs(creep:GetAttribute("MinionAttackAt")+creep:GetAttribute("MinionAttackDelay")-meleeAI.nextAttack)<.001,"windup diverged")
	local attacker=unit("EnemyHero","Red",front+Vector3.new(0,0,8),"Melee",nil,false)
	attacker:SetAttribute("EntityKind","Hero")
	local ally=unit("AllyHero","Blue",front+Vector3.new(0,0,10),"Melee",nil,false);ally:SetAttribute("EntityKind","Hero")
	assert(damage.Apply(attacker,ally.Humanoid,1,"Area")>0)
	task.wait(.3)
	assert(not meleeAI.aggroHero and meleeAI.target==enemy,"collateral damage stole focus")
	local issued=now()
	damage.NotifyAttackAttempt(attacker,ally)
	untilTrue(function()return meleeAI.target==attacker end,.5,"hero attack did not draw aggro")
	local untilAt=meleeAI.aggroUntil
	assert(untilAt>=issued+.99 and untilAt<issued+1.15,"unexpected aggro duration")
	untilTrue(function()return meleeAI.target==enemy end,1.4,"hero aggro did not expire")
	assert(now()>=untilAt and now()<untilAt+.4,"late or early aggro release")
	assert(damage.Apply(attacker,ally.Humanoid,1,"Magic",true)>0)
	untilTrue(function()return meleeAI.target==attacker end,.5,"targeted technique did not draw aggro")
	attacker:SetAttribute("ItachiHidden",true)
	untilTrue(function()return meleeAI.target==enemy end,.5,"hidden attacker still tracked")
	attacker:Destroy(); ally:Destroy(); enemy:Destroy()
	untilTrue(function()return not meleeAI.engageFrom and not meleeAI.returnTo end,5,"combat not cleared")
	local before=creep.PrimaryPart.Position
	creep:PivotTo(CFrame.new(before.X,before.Y,center.Z+55))
	local sideEnemy=unit("SideLaneHero","Red",creep.PrimaryPart.Position+Vector3.xAxis*4,"Melee",nil,false)
	sideEnemy:SetAttribute("EntityKind","Hero")
	untilTrue(function()return meleeAI.returnTo~=nil end,1,"displaced creep did not return")
	assert(meleeAI.target==nil,"acquired local target while returning")
	untilTrue(function()return not meleeAI.returnTo and math.abs(creep.PrimaryPart.Position.Z-center.Z)<8 end,10,"displaced creep failed to rejoin")
	room:Destroy();floor:Destroy()
end
local ok,err=xpcall(run,debug.traceback)
script:SetAttribute("Result",if ok then "PASS" else tostring(err))
