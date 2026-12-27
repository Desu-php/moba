--!nocheck
-- Studio solo, fresh InProgress, no manual inputs. Run as a server Script
-- so the match, damage and tower modules share the live server VM.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
local services = game.ServerScriptService.Server.Services
local towers = require(services.TowerService)
local damage = require(services.DamageService)
local fighters = require(services.FighterStateService)
local cfg = require(game.ReplicatedStorage.Shared.Config.TowerConfig)
local state = require(services.MatchService).GetState()
assert(state and state.phase=="InProgress" and #game.Players:GetPlayers()==1)
local p = game.Players:GetPlayers()[1]
local hero = assert(p.Character)
local root, hp = hero.HumanoidRootPart, hero.Humanoid
local home, anchored = root.CFrame, root.Anchored
local health, maxHealth = hp.Health, hp.MaxHealth
local team = hero:GetAttribute("TeamId")
local enemyTeam = if team=="Blue" then "Red" else "Blue"
local tower = workspace.Map.Towers[enemyTeam.."_Mid"]
local record = assert(towers.GetAll()[tower])
local at = tower.HumanoidRootPart.Position
local attackRange = assert(tower:GetAttribute("AttackRange"))
-- Test from the lane side. The opposite side is occluded by ShinobiScenery.Spur.
local lane = if enemyTeam=="Red" then 1 else -1
local towerHealth = tower.Humanoid.Health
local oldWave = state.nextWaveAt
local dummies = {}
local function dummy(kind,side,offset)
	local m = Instance.new("Model")
	m.Name = "Fixture"..kind
	m:SetAttribute("EntityKind",kind)
	m:SetAttribute("TeamId",side)
	m:SetAttribute("RoundId",state.roundId)
	if kind=="Minion" then
		m:SetAttribute("Lane","Mid")
		m:SetAttribute("MinionType","Melee")
	end
	local body = Instance.new("Part")
	body.Name = "HumanoidRootPart"
	body.Anchored, body.CanCollide = true,false
	body.CFrame = CFrame.new(at+offset)
	body.Parent = m
	local life = Instance.new("Humanoid")
	life.RequiresNeck = false
	life.MaxHealth = 10000
	life.Health = 10000
	life.Parent = m
	m.PrimaryPart, m.Parent = body,workspace
	table.insert(dummies,m)
	assert(fighters.GetOrCreate(m))
	return m
end
local function waitFor(label,fn)
	local untilAt = os.clock()+3.2
	repeat
		if fn() then return end
		task.wait()
	until os.clock()>untilAt
	error("Tower failed: "..label)
end
local function focus()
	local locked=record.logic.target
	return if locked then locked.model else nil
end
local function runFlanks()
	local shared = game.ReplicatedStorage.Shared
	local valley = require(shared.Game.ValleyPlan)
	local speed = require(shared.Config.ProgressionConfig).BaseStats.WalkSpeed
	local center = valley.Towers[enemyTeam][1]
	local edge = valley.halfWidth(center)-2
	assert(attackRange==cfg.SingleLaneRange and cfg.Range<edge)
	-- The shield still checks the original siege support radius.
	local remote = dummy("Minion",team,Vector3.new(0,0,edge))
	waitFor("shared acquisition radius",function() return focus()==remote end)
	assert(tower:GetAttribute("WaveShield"),"remote wave affected siege")
	remote:Destroy()
	waitFor("release remote wave",function() return not focus() end)
	for _,side in {-1,1} do
		local start = workspace:GetServerTimeNow()
		local before = hp.Health
		local sawFocus = false
		repeat
			local x = (workspace:GetServerTimeNow()-start)*speed-attackRange
			-- Follow the actual bank as it widens into the village.
			local _,z = valley.clamp(center+x*lane,side*valley.Depth,2)
			root.CFrame = CFrame.new(at+Vector3.new(x*lane,0,z))
			task.wait()
			sawFocus = sawFocus or focus()==hero
		until x>=attackRange
		assert(sawFocus and hp.Health<before,"safe flank "..side)
		assert(tower:GetAttribute("WaveShield"),"extended support radius")
	end
	script:SetAttribute("Flanks",2)
end
local function run()
	state.nextWaveAt = workspace:GetServerTimeNow()+60
	root.Anchored=true
	hp.MaxHealth=10000
	hp.Health=10000
	local creep = dummy("Minion", team, Vector3.new(0,0,12*lane))
	local defender = dummy("Hero", enemyTeam, Vector3.new(-9*lane,0,8*lane))
	waitFor("wave takes focus",function() return focus()==creep and not tower:GetAttribute("WaveShield") end)
	assert(damage.Apply(hero,tower.Humanoid,20,"Pure")==20,"wave must open full damage")
	root.CFrame = CFrame.new(at+Vector3.new(-8*lane,0,6*lane))
	assert(damage.Apply(hero,defender.Humanoid,10,"Area")>0)
	assert(damage.Apply(hero,defender.Humanoid,10,"Physical")>0)
	task.wait(.18)
	assert(focus()==creep,"spells stole aggro")
	towers.Order(p,defender)
	waitFor("defend on order",function() return focus()==hero and tower:GetAttribute("TowerFocus")==p.UserId end)
	local function flying()
		for _,flight in record.flights do if flight.target.model == hero then return true end end
		return false
	end
	local previous=hp.Health
	waitFor("launch at hero",flying)
	assert(previous==hp.Health,"damage before flight")
	local launched=workspace:GetServerTimeNow()
	waitFor("first impact",function() return hp.Health<previous end)
	local first=previous-hp.Health
	assert(first>0 and first<=cfg.Tiers[1].Damage+cfg.DamageSpread)
	script:SetAttribute("Flight",workspace:GetServerTimeNow()-launched)
	local closer = dummy("Minion", team, Vector3.new(0,0,6*lane))
	waitFor("second launch",flying)
	assert(focus()==hero,"later minion stole focus")
	previous=hp.Health
	root.CFrame=CFrame.new(at+Vector3.new((-attackRange-3)*lane,0,6*lane))
	waitFor("post-launch range exit",function() return hp.Health<previous end)
	local second=previous-hp.Health
	assert(second>0 and math.abs(second-first)<=6,"unexpected ramp")
	waitFor("reacquire nearest creep",function() return focus()==closer end)
	root.CFrame=CFrame.new(at+Vector3.new(-12*lane,0,8*lane))
	towers.Order(p,defender)
	waitFor("new lock",function() return focus()==hero end)
	task.wait(.15)
	towers.Order(p,creep)
	waitFor("manual redirect",function() return focus()==closer end)
	root.CFrame=home
	creep:Destroy()
	closer:Destroy()
	waitFor("shield after wave",function() return tower:GetAttribute("WaveShield") and not focus() end)
	assert(damage.Apply(hero,tower.Humanoid,20,"Pure")==20*cfg.UnsupportedDamage,"unsupported damage reduction")
	script:SetAttribute("Hits",2)
	script:SetAttribute("Ratio",second/first)
	if workspace.Map:GetAttribute("BattlefieldMode")=="SingleLane" then runFlanks() end
end
local ok,problem=xpcall(run,debug.traceback)
for _,m in dummies do if m.Parent then m:Destroy() end end
root.CFrame, root.Anchored = home, anchored
hp.MaxHealth, hp.Health = maxHealth, health
tower.Humanoid.Health=towerHealth
state.nextWaveAt=oldWave
script:SetAttribute("Completed",ok)
if not ok then script:SetAttribute("Error",problem); error(problem) end
print("PASS TowerAggro",script:GetAttribute("Hits"),script:GetAttribute("Ratio"))
