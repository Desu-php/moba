--!nocheck
-- Run as a server Script in the isolated solo Studio match.
assert(game:GetService("RunService"):IsStudio())
local services = game.ServerScriptService.Server.Services
local summons = require(services.SasukeSummonService)
local factory = require(services.MinionFactory)
local config = require(game.ReplicatedStorage.Shared.Config.MinionConfig)
local run = game:GetService("RunService")
local clock = function() return workspace:GetServerTimeNow() end
local function waitFor(fn, timeout)
	local deadline = clock() + timeout
	repeat
		local result = fn()
		if result then return result end
		run.Heartbeat:Wait()
	until clock() > deadline
	error("timed out waiting for summon or constriction")
end
local function check()
	local player = waitFor(function()
		local p = game.Players:GetPlayers()[1]
		return p and p:GetAttribute("HeroSpawnReady") and p.Character and p.Character:GetAttribute("TeamId")
			and p.Character:GetAttribute("HeroId")=="Sasuke" and require(services.DamageService).CanAct(p.Character) and p
	end, 30)
	local owner = player.Character
	local originOwner = owner:GetPivot()
	local round = owner:GetAttribute("RoundId")
	local team = owner:GetAttribute("TeamId")
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(150, 2, 150)
	floor.Position = Vector3.new(800, 500, 800)
	floor.Parent = workspace
	owner:PivotTo(CFrame.new(800, 505, 820))
	local stats = table.clone(config.Types.Melee)
	stats.MaxHealth = 2000
	local victim = factory.Create("Melee", if team=="Red" then "Blue" else "Red", Color3.new(1,1,1), Vector3.new(800,505,800), stats)
	victim:SetAttribute("RoundId",round)
	victim.Parent=workspace
	require(services.FighterStateService).GetOrCreate(victim)
	local root=victim.PrimaryPart
	root:SetNetworkOwner(nil)
	task.wait(.5)
	local origin=root.Position
	assert(summons.Spawn(owner, player, 6, origin + Vector3.xAxis*8, Instance.new("BindableEvent"), function()return true end))
	local snake=waitFor(function()return summons.Get(owner)end,4)
	waitFor(function()return snake.channel and snake.channel.target==victim end,4)
	snake.attackAt=clock()+15
	local hp=victim.Humanoid
	local maxVictim,maxSnake=0,0
	local function sample()
		maxVictim=math.max(maxVictim,(root.Position-origin).Magnitude)
		maxSnake=math.max(maxSnake,math.abs(snake.root.Position.Y-origin.Y))
	end
	local start=clock()
	while clock()-start<4.6 do run.Heartbeat:Wait();sample() end
	script:SetAttribute("CreepTravel",maxVictim)
	script:SetAttribute("SnakeVertical",maxSnake)
	script:SetAttribute("Damage",stats.MaxHealth-hp.Health)
	assert(snake.channel==nil,"constriction did not finish")
	assert(math.abs(stats.MaxHealth-hp.Health-250)<.1,"expected five 50-damage ticks")
	assert(maxVictim<1 and maxSnake<2,"fling during constriction or release")
	root.CFrame+=Vector3.new(160,0,0)
	waitFor(function()return not snake.model:FindFirstChild("GripContacts") end,1)
	victim:Destroy()
	local second=factory.Create("Melee", if team=="Red" then "Blue" else "Red", Color3.new(1,1,1), origin+Vector3.xAxis*6,stats)
	second:SetAttribute("RoundId",round);second.Parent=workspace
	second.PrimaryPart:SetNetworkOwner(nil)
	snake.constrictAt=0
	waitFor(function()return snake.channel and snake.channel.target==second end,2)
	second.Humanoid.Health=0;second:Destroy()
	waitFor(function()return snake.channel==nil and not snake.model:FindFirstChild("GripContacts") end,2)
	assert(snake.model.Parent and math.abs(snake.root.Position.Y-origin.Y)<2,"snake displaced on target removal")
	-- The same grip also accompanies a moving ally while guarding.
	owner.PrimaryPart:SetNetworkOwner(nil)
	owner:PivotTo(CFrame.new(origin+Vector3.new(0,.1,15)))
	task.wait(.5)
	local ownerHP=owner:FindFirstChildOfClass("Humanoid")
	local savedHP=ownerHP.Health
	ownerHP.Health=ownerHP.MaxHealth*.45
	snake.constrictAt=0
	waitFor(function()return snake.channel and snake.channel.allied and snake.channel.target==owner end,2)
	local startGuard=owner.PrimaryPart.Position
	owner:PivotTo(owner:GetPivot()+Vector3.xAxis*4)
	task.wait(.4)
	assert((snake.root.Position-owner.PrimaryPart.Position).Magnitude<3,"guard lost the moving ally")
	script:SetAttribute("GuardStartY",startGuard.Y)
	script:SetAttribute("GuardEndY",owner.PrimaryPart.Position.Y)
	assert(math.abs(owner.PrimaryPart.Position.Y-startGuard.Y)<2,"guard launched ally")
	waitFor(function()return not snake.channel end,4)
	ownerHP.Health=savedHP
	owner:PivotTo(originOwner)
	owner.PrimaryPart:SetNetworkOwnershipAuto()
	floor:Destroy()
end
local ok,result=xpcall(check,debug.traceback)
script:SetAttribute("Result",if ok then "PASS" else tostring(result))
