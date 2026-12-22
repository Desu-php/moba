--!strict
-- Run as a temporary ServerScriptService Script during a fresh, solo
-- Studio Classic match. No player input, time skip or AI reset required.
local Run = game:GetService("RunService")
assert(Run:IsServer() and Run:IsStudio() and #game:GetService("Players"):GetPlayers() == 1)
local services = game.ServerScriptService.Server.Services
local match = assert(require(services.MatchService).GetState())
assert(match.phase == "InProgress" and require(services.GameModeService).Layout().id=="Classic")
local Strike = require(services.NpcStrike)
local Factory = require(services.MinionFactory)
local Fighters = require(services.FighterStateService)
local Life = require(services.CombatLifeService)
local Grid = require(services.UnitGrid)
local Config = require(game.ReplicatedStorage.Shared.Config.MinionConfig)
local stats, windup = Config.Types.Melee, Config.Windup.Melee
local timing = {duration=windup+.38}
local count = Config.MaxActiveNPCs
assert(count >= 24 and count % 2 == 0)
local folder = Instance.new("Folder")
folder.Name = "StrikeLoadFixture"
folder.Parent = workspace
local actors: {Model} = {}
local health: {Humanoid} = {}
local partners: {[Model]: Model} = {}
local received: {[Model]: number} = {}
local function register(team: string, position: Vector3, facing: Vector3)
	local model = Factory.Create("Melee",team,Color3.new(1,1,1),position,stats)
	table.insert(actors,model)
	model:SetAttribute("RoundId",match.roundId)
	model:SetAttribute("Lane","Mid")
	model:SetAttribute("AIState","Attacking")
	assert(model.PrimaryPart).Anchored = true
	model:PivotTo(CFrame.lookAlong(position,facing))
	model.Parent = folder
	local fighter = assert(Fighters.GetOrCreate(model))
	table.insert(health,fighter.humanoid)
	return model
end
local function hit(source: Model, target: Model, _at: number)
	assert(partners[source] == target, "strike switched targets")
	received[target] = (received[target] or 0) + 1
end

local function percentile(samples: {number}, fraction: number)
	table.sort(samples)
	return samples[math.ceil(#samples * fraction)]
end

local function run()
	-- Keep both teams out of live lanes, sight lines, jungle and reward range.
	for i = 0, count / 2 - 1 do
		local p = Vector3.new(800 + i%9 * 15, 500, 800 + math.floor(i/9) * 16)
		local a = register("Blue",p,Vector3.xAxis)
		local b = register("Red",p+Vector3.xAxis*4,-Vector3.xAxis)
		partners[a], partners[b] = b,a
		if i%3 == 2 then Run.Heartbeat:Wait() end
	end
	script:SetAttribute("Actors",#actors)
	script:SetAttribute("FixtureInstances",#folder:GetDescendants())
	local enqueueMs, resolveMs, frameMs = {}, {}, {}
	local warmup, samples = 3, 30
	-- Synchronous worst case. Backdate only our swing starts by one windup.
	-- Never pass a future time to the shared scheduler or drain other fights.
	for batch = 1, warmup + samples do
		local now = workspace:GetServerTimeNow()
		local previous = Strike.count()
		local started = os.clock()
		for _, a in actors do
			assert(Strike.begin(a,partners[a],now-windup-.001,windup,stats.AttackRange,1,hit,timing))
		end
		local accepted = os.clock()
		assert(Strike.count() == previous + count)
		local before = os.clock()
		Strike.update(now)
		local elapsed = os.clock()-before
		assert(Strike.count() == previous+count, "recovery released at contact")
		Strike.update(now)
		for i, a in actors do
			assert(Strike.busy(a) and received[a] == batch, "missing or duplicate callback")
			assert(health[i].Health == stats.MaxHealth - batch, "wrong damage per contact")
			assert(not Strike.cancel(a), "a spent attack cannot refund its cooldown")
		end
		local dt = Run.Heartbeat:Wait()
		if batch > warmup then
			table.insert(enqueueMs,(accepted-started)*1000)
			table.insert(resolveMs,elapsed*1000)
			table.insert(frameMs,dt*1000)
		end
	end
	script:SetAttribute("MeasuredHits",count*samples)
	script:SetAttribute("StartP95Ms",percentile(enqueueMs,.95))
	script:SetAttribute("ResolveP95Ms",percentile(resolveMs,.95))
	script:SetAttribute("ResolvePeakMs",percentile(resolveMs,1))
	script:SetAttribute("FrameP95Ms",percentile(frameMs,.95))

	-- The real MatchService heartbeat now resolves all queued attacks.
	-- Each odd actor targets the following even actor, one case per pair.
	table.clear(received)
	local now = workspace:GetServerTimeNow()
	local previous = Strike.count()
	for i = 1, 23, 2 do
		local a,b = actors[i],actors[i+1]
		assert(Strike.begin(a,b,now,windup,stats.AttackRange,1,hit,timing))
		assert(Strike.busy(a) and not Strike.begin(a,b,now,windup,stats.AttackRange,1,hit,timing))
	end
	assert(Strike.count() == previous+12)
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(.5,8,8)
	wall.Position = actors[1]:GetPivot().Position+Vector3.xAxis*2
	wall.Parent = folder
	actors[4]:PivotTo(actors[4]:GetPivot()+Vector3.xAxis*40)
	Life.Remove(actors[6])
	health[6].Health = 0
	Life.Remove(actors[7])
	health[7].Health = 0
	Life.Remove(actors[10])
	Life.Register(actors[10])
	Life.Remove(actors[11])
	Life.Register(actors[11])
	Fighters.Stun(assert(Fighters.Get(actors[13])),2,true)
	Fighters.Sleep(assert(Fighters.Get(actors[15])),now,2)
	actors[18]:SetAttribute("BrushHidden",true)
	actors[20]:SetAttribute("RoundId",match.roundId+1)
	Strike.cancel(actors[21])
	Strike.cancel(actors[21])
	assert(Strike.count() == previous+11, "cancel must be idempotent")
	local base = stats.MaxHealth-warmup-samples
	assert(health[24].Health == base and not next(received), "early damage")
	repeat Run.Heartbeat:Wait() until workspace:GetServerTimeNow() >= now+timing.duration+.10
	for i = 1, 23, 2 do
		assert(not Strike.busy(actors[i]), "contact still queued")
		local hits = if i==23 then 1 else 0
		assert((received[actors[i+1]] or 0) == hits, "unexpected contact for source "..i)
		assert(health[i+1].Health == (if i==5 then 0 else base-hits), "damage mismatch for source "..i)
	end
	script:SetAttribute("Cancelled",11)
	return "ok"
end

local ok, err = xpcall(run,function(message: any)
	return debug.traceback(tostring(message),2)
end)
local pending = 0
for _, a in actors do
	if Strike.busy(a) then pending += 1 end
	Strike.cancel(a)
	Fighters.Remove(a)
	Life.Remove(a)
	Grid.remove(a)
end
folder:Destroy()
script:SetAttribute("PendingAtCleanup",pending)
if not ok then
	script:SetAttribute("Failure",err)
	error(err)
end
assert(pending==0)
script:SetAttribute("Completed",true)
print("PASS NPC strikes",count,"attackers",script:GetAttribute("MeasuredHits"),"timed hits")
