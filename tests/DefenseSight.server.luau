--!nocheck
-- Studio only. Install in ServerScriptService in a disposable copy, start
-- solo and do not move. The test destroys a Mid tower and all four guards.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer())
local services = game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local shared = game.ReplicatedStorage:WaitForChild("Shared")
local match = require(services.MatchService)
local damage = require(services.DamageService)
local fighters = require(services.FighterStateService)
local field = require(services.KakashiField)
local sight = require(shared.Combat.TeamSight)
local visibility = require(shared.Combat.EnemyVisibility)
local cleanup, hits = {}, {}
script:SetAttribute("Completed",false)
script:SetAttribute("Error","")

local function waitFor(label,probe,seconds)
	local deadline = os.clock()+(seconds or 5)
	repeat
		if probe() then return end
		task.wait()
	until os.clock()>deadline
	error("DefenseSight timeout: "..label)
end

-- Reproduce the shared hide reason and the actual spell-specific values.
-- A detector may reveal the unit to its team but never end the spell.
local function hide(unit,key)
	local reason = if key=="ItachiHidden" then "ItachiWater" else "Zabuza"
	local token = if key=="ItachiHidden" then true else workspace:GetServerTimeNow()
	field.hide(unit,reason,true)
	unit:SetAttribute(key,token)
	local function clear()
		if unit:GetAttribute(key)~=token then return end
		field.hide(unit,reason,false)
		unit:SetAttribute(key,nil)
	end
	table.insert(cleanup,clear)
	return clear
end

local function expect(viewer,target,seen,label)
	local team = viewer:GetAttribute("TeamId")
	assert(target:GetAttribute("KakashiConcealed") and
		(target:GetAttribute("ItachiHidden") or target:GetAttribute("ZabuzaHidden")), label.." spell cancelled")
	assert(visibility.hidden(viewer,target)==(not seen),label.." lock")
	assert((visibility.presentation(viewer,team,target)<1)==seen,label.." presentation")
	assert(sight.canSpot(viewer,target,true)==seen,label.." team sight")
	assert(damage.CanDamage(viewer,target)==seen,label.." damage")
end

local function check()
	waitFor("match",function()
		local state=match.GetState()
		return state and state.phase=="InProgress" and workspace.Map:GetAttribute("BattlefieldReady")
	end,180)
	local state=match.GetState()
	local mode=workspace.Map:GetAttribute("BattlefieldMode")
	script:SetAttribute("Mode",mode)
	local players=game.Players:GetPlayers()
	assert(#players==1,"fresh solo match required")
	local hero=players[1].Character
	local root,hp=hero.HumanoidRootPart,hero.Humanoid
	local team=hero:GetAttribute("TeamId")
	local enemy=if team=="Blue" then "Red" else "Blue"
	local tower=workspace.Map.Towers[enemy.."_Mid"]
	local ally=workspace.Map.Bases[enemy.."Base"]
	local pos=tower.PrimaryPart.Position
	local lane=Vector3.xAxis*(if enemy=="Red" then -1 else 1)
	local radius=tower:GetAttribute("AttackRange")
	local home,anchored,maxHP,health,nextWave=root.CFrame,root.Anchored,hp.MaxHealth,hp.Health,state.nextWaveAt
	local listener=damage.Applied.Event:Connect(function(source,target,amount)
		if amount>0 then hits[source]=target end
	end)
	table.insert(cleanup,function()
		listener:Disconnect()
		state.nextWaveAt=nextWave
		hero:SetAttribute("ItachiSealed",nil)
		root.CFrame,root.Anchored=home,anchored
		hp.MaxHealth,hp.Health=maxHP,health
	end)
	state.nextWaveAt=workspace:GetServerTimeNow()+90
	root.Anchored=true
	hp.MaxHealth,hp.Health=10000,10000
	local function move(distance)
		root.CFrame=CFrame.new(pos+lane*distance)
		task.wait(.22)
	end
	local clear=hide(hero,"ItachiHidden")
	move(radius+2)
	assert(sight.visibleAt(ally,root.Position),"fixture outside ordinary vision")
	expect(tower,hero,false,"outside tower")
	local wall=Instance.new("Part")
	wall.Anchored=true
	wall.Size=Vector3.new(2,15,14)
	wall.Position=pos+lane*10
	wall.Parent=workspace.Map.Ground
	table.insert(cleanup,function() wall:Destroy() end)
	move(radius-2)
	expect(tower,hero,false,"behind wall")
	assert(not hits[tower],"tower attacked through cover")
	wall:Destroy()
	task.wait(.22)
	expect(tower,hero,true,"Itachi in range")
	expect(ally,hero,true,"shared tower sight")
	waitFor("tower hit Itachi",function() return hits[tower]==hero end)
	move(radius+2)
	expect(tower,hero,false,"Itachi left tower")
	clear()
	hits[tower]=nil
	hide(hero,"ZabuzaHidden")
	move(15)
	expect(tower,hero,true,"Zabuza in range")
	waitFor("tower hit Zabuza",function() return hits[tower]==hero end)
	script:SetAttribute("TowerHits",2)
	hero:SetAttribute("ItachiSealed",true)
	task.wait(.22)
	expect(tower,hero,false,"sealed")
	hero:SetAttribute("ItachiSealed",nil)
	assert(damage.Apply(hero,tower.Humanoid,100000,"Pure")>0 and tower.Humanoid.Health==0)
	task.wait(.22)
	expect(ally,hero,false,"destroyed tower")
	if mode=="Classic" then return end

	local guards=assert(workspace:FindFirstChild("BaseGuards"))
	local probe=Instance.new("Model")
	probe.Name="InvisibleSummon"
	probe:SetAttribute("EntityKind","Summon")
	probe:SetAttribute("AutonomousSummon",true)
	probe:SetAttribute("TeamId",enemy)
	probe:SetAttribute("RoundId",state.roundId)
	local body=Instance.new("Part")
	body.Name="HumanoidRootPart"
	body.Anchored,body.CanCollide,body.CanTouch=true,false,false
	body.Position=Vector3.new(0,pos.Y,0)
	body.Parent=probe
	local life=Instance.new("Humanoid")
	life.RequiresNeck=false
	life.MaxHealth,life.Health=10000,10000
	life.Parent=probe
	probe.PrimaryPart,probe.Parent=body,workspace
	table.insert(cleanup,function() probe:Destroy() end)
	assert(fighters.GetOrCreate(probe))
	hide(probe,"ItachiHidden")
	local sides={}
	for _,g in guards:GetChildren() do
		local id=g:GetAttribute("TeamId")
		local side=sides[id] or {target=if id==enemy then hero else probe,viewer=workspace.Map.Bases[id.."Base"]}
		side[if g:GetAttribute("GuardRanged") then "ranged" else "melee"]=g
		sides[id]=side
	end
	assert(sides.Red and sides.Blue)
	for _,s in sides do
		local center=(s.melee.PrimaryPart.Position+s.ranged.PrimaryPart.Position)*.5
		s.forward=Vector3.xAxis*-math.sign(center.X)
		s.center=center
		s.target.HumanoidRootPart.CFrame=CFrame.new(center+s.forward*34)
	end
	task.wait(.22)
	for _,s in sides do
		expect(s.viewer,s.target,false,"outside guard sight")
		s.target.HumanoidRootPart.CFrame=CFrame.new(s.center+s.forward*28)
	end
	task.wait(.22)
	for _,s in sides do
		expect(s.melee,s.target,true,"guard sight")
		expect(s.viewer,s.target,true,"shared guard sight")
		s.target.HumanoidRootPart.CFrame=CFrame.new(s.center+s.forward*8)
	end
	waitFor("hits by both guard pairs",function()
		for _,s in sides do
			if hits[s.melee]~=s.target or hits[s.ranged]~=s.target then return false end
		end
		return true
	end)
	script:SetAttribute("GuardAttackers",4)
	for _,s in sides do
		assert(damage.Apply(s.target,s.melee.Humanoid,10000,"Pure")>0)
	end
	task.wait(.22)
	for _,s in sides do
		expect(s.viewer,s.target,true,"one surviving guard")
		assert(damage.Apply(s.target,s.ranged.Humanoid,10000,"Pure")>0)
	end
	task.wait(.22)
	for _,s in sides do
		assert(sight.visibleAt(s.viewer,s.target.HumanoidRootPart.Position),"base lost ordinary vision")
		expect(s.viewer,s.target,false,"no guard remains")
	end
	script:SetAttribute("HiddenAtBases",2)
end

local ok,err=xpcall(check,debug.traceback)
for i=#cleanup,1,-1 do cleanup[i]() end
if ok then print("PASS DefenseSight",script:GetAttribute("Mode"))
else script:SetAttribute("Error",tostring(err)); warn(err) end
script:SetAttribute("Completed",true)
