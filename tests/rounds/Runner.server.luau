--!strict
-- Build tests/rounds.project.json, run Studio Server & Clients with two clients.
-- For four clients, build with --party and ExecuteMultiplayerTestAsync(4, "PartyTest").
-- Only the QA copies made by round-training-qa.mjs shorten the Arena clock.
assert(game:GetService("RunService"):IsStudio())
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Match = require(Services.MatchService)
local Teams = require(Services.TeamService)
local Towers = require(Services.TowerService)
local Bases = require(Services.BaseService)
local Structures = require(Services.StructureService)
local Damage = require(Services.DamageService)
local Clones = require(Services.NarutoSummonService)
local Native = require(Services.NarutoAbilityService)
local Spawner = require(Services.MinionSpawnerService)
local AI = require(Services.MinionAIService)
local Strike = require(Services.NpcStrike)
local Jungle = require(Services.JungleService)
local Progression = require(Services.HeroProgressionService)
local Economy = require(Services.EconomyService)
local Config = require(Storage.Shared.Config.RoundConfig)
local PreparationTime = require(Storage.Shared.Config.GameModeConfig).PreparationTime
local Valley = require(Storage.Shared.Config.VillageLobby)
local Progress = require(Storage.Shared.Config.ProgressionConfig)
local Blade = require(Storage.Shared.Config.ItemConfig).Items.IronBlade
local Tower = require(Storage.Shared.Config.TowerConfig)
local Arena = require(Storage.Shared.Game.ArenaRules)

local count, serial = 0, 0
local replies: {[Player]: {id: number, data: any}} = {}
local driver = Instance.new("RemoteEvent")
driver.Name = "RoundTestDriver"
driver.OnServerEvent:Connect(function(p: Player, id: number, data: any)
	replies[p] = {id=id, data=data}
end)
driver.Parent = Storage
local function check(message: string, value: any)
	assert(value, message)
	count += 1
	print("[RoundTests] PASS "..message)
end
local function waitFor(message: string, timeout: number, ready: ()->any)
	local deadline = os.clock() + timeout
	repeat
		if ready() then return end
		task.wait(.05)
	until os.clock() >= deadline
	error("Timeout: "..message)
end
local function command(p: Player, action: string, epoch: number, value: string?): any
	serial += 1
	driver:FireClient(p, serial, action, epoch, value)
	waitFor(action, 10, function() return replies[p] and replies[p].id == serial end)
	return replies[p].data
end
local function visitor(p: Player): boolean
	local m = p.Character
	local root = m and m:FindFirstChild("HumanoidRootPart")
	return p:GetAttribute("InVillage") == true and m ~= nil and m:GetAttribute("VillageVisitor") == true
		and root ~= nil and root:IsA("BasePart") and not root.Anchored and Teams.IsSpawnReady(p)
end
local function enter(p: Player, mode: string, slot: number, size: number?)
	local pad = assert(Valley.Pads[mode..tostring(size or 2).."_"..slot])
	assert(p.Character):PivotTo(CFrame.new(Valley.Origin + pad.Offset + Vector3.new(0,4,0)))
end
local function remotes(): number
	local n = 0
	for _, item in Storage:GetDescendants() do
		if item:IsA("RemoteEvent") or item:IsA("UnreliableRemoteEvent") then n += 1 end
	end
	return n
end
local function connections(): number
	local n = 0
	for _, tower in Towers.GetAll() do
		for _, connection in tower.connections do if connection.Connected then n += 1 end end
	end
	return n
end

local test = game:GetService("StudioTestService")
local disconnect = test:GetTestArgs()=="RoundLeave"
local checkDraftExit = test:GetTestArgs()=="RoundSeries"
local partyTest = test:GetTestArgs()=="PartyTest"

local function runParties()
	waitFor("four local clients", 120, function()
		local all = Players:GetPlayers()
		if #all ~= 4 or not Match.GetState() then return false end
		for _, p in all do if not replies[p] or not visitor(p) then return false end end
		return true
	end)
	local state = assert(Match.GetState())
	local replica = Storage:WaitForChild("SurvivalState")
	local players = Players:GetPlayers()
	check("visitors have no team seats", next(Teams.Roster().members) == nil)
	table.sort(players, function(a: Player, b: Player) return a.UserId < b.UserId end)
	local a,b,c,d = players[1],players[2],players[3],players[4]
	-- Each duo would be divided by the original alternating arrival order.
	for i,p in players do
		assert(game.PlaceId == 0 and p.UserId < 0, "Local simulated users only")
		p:SetAttribute("TestParty", if i <= 2 then "duo1" else "duo2")
	end
	local function waiting(p: Player, count: number): boolean
		return p:GetAttribute("QueueStatus") == "Searching" and p:GetAttribute("QueueCount") == count
			and (p:GetAttribute("QueueMessage") ~= nil) == (count == 1)
	end
	enter(a,"Arena",1)
	enter(c,"Arena",2)
	waitFor("two incomplete duos", 8, function() return waiting(a,1) and waiting(c,1) end)
	task.wait(Valley.PollInterval * 3)
	check("two half parties cannot fill a duel", state.phase == "WaitingForPlayers"
		and waiting(a,1) and waiting(c,1) and visitor(b) and visitor(d))
	command(a,"Leave",1)
	waitFor("first cancellation", 5, function() return visitor(a) end)
	check("unrelated party still waiting", waiting(c,1))
	command(c,"Leave",1)
	waitFor("second cancellation", 5, function() return visitor(c) end)

	enter(a,"SingleLane",1,4)
	enter(b,"SingleLane",3,4)
	waitFor("one atomic duo in search", 8, function() return waiting(a,2) and waiting(b,2) end)
	command(b,"Leave",1)
	waitFor("both unanchored", 5, function() return visitor(a) and visitor(b) end)
	check("cancelling either player releases the duo", not a:GetAttribute("QueueStatus") and not b:GetAttribute("QueueStatus"))

	enter(a,"SingleLane",1,4)
	enter(b,"Arena",1,4)
	waitFor("different party formats", 8, function()
		return a:GetAttribute("QueueStatus") == "Searching"
			and b:GetAttribute("QueueStatus") == "Searching" and a:GetAttribute("QueueMessage") and b:GetAttribute("QueueMessage")
	end)
	check("different choices block both requests", state.phase=="WaitingForPlayers" and a:GetAttribute("QueueMode") ~= b:GetAttribute("QueueMode"))
	command(a,"Leave",1)
	waitFor("retry after mismatch", 5, function() return visitor(a) and visitor(b) end)
	enter(a,"SingleLane",1,4)
	enter(b,"SingleLane",2,4)
	waitFor("queued before party change", 8, function() return waiting(a,2) and waiting(b,2) end)
	check("two friends can explicitly choose opposite sides", a:GetAttribute("QueueSide") == "Blue" and b:GetAttribute("QueueSide") == "Red")
	b:SetAttribute("TestParty","")
	waitFor("party change releases old ticket", 5, function() return visitor(a) and visitor(b) end)
	check("no leftover solo after a party change", state.phase=="WaitingForPlayers" and visitor(c) and visitor(d))
	b:SetAttribute("TestParty","duo1")
	for index,mode in {"SingleLane","SingleLane","Arena"} do
		if index ~= 2 then
			enter(a,mode,1,4)
			enter(c,mode,2,4)
			waitFor("partial parties "..index, 8, function() return waiting(a,1) and waiting(c,1) end)
			enter(d,mode,4,4)
			waitFor("only one party submitted "..index, 8, function()
				return waiting(a,1) and waiting(c,2) and waiting(d,2)
			end)
			enter(b,mode,3,4)
		end
		waitFor("four-player draft "..index, Config.LoadingSeconds+10, function()
			return state.roundId == index and state.phase == "SelectingHeroes" and replica:GetAttribute("DraftEnds")
		end)
		check("exact four players "..index, Teams.MatchMode() == mode and Teams.Count() == 4 and Teams.ExpectedPlayers() == 4)
		if mode=="Arena" then
			for _,p in players do command(p,"Confirm",index,"OrangeNinja") end
		else
			command(b,"Highlight",index,"OrangeNinja")
			command(a,"Confirm",index,"OrangeNinja")
			command(c,"Confirm",index,"OrangeNinja")
			waitFor("mirror picks",5,function()
				return a:GetAttribute("HeroChosenRound")==index and c:GetAttribute("HeroChosenRound")==index
			end)
			command(b,"Confirm",index,"OrangeNinja")
			command(d,"Confirm",index,"Sasuke")
			task.wait(.7)
			check("ally duplicate refused without locking "..index, not b:GetAttribute("HeroChosenRound"))
			if index==1 then command(b,"Confirm",index,"Sasuke") end
			-- On replay let the deadline resolve b's contested highlight.
		end
		waitFor("party combat "..index, Config.DraftSeconds+Config.LoadingSeconds+PreparationTime+10, function() return state.phase == "InProgress" end)
		check("both teams keep the confirmed mirror "..index, a:GetAttribute("HeroId")=="OrangeNinja" and c:GetAttribute("HeroId")=="OrangeNinja")
		if mode=="Arena" then
			check("Arena permits all four copies",b:GetAttribute("HeroId")=="OrangeNinja" and d:GetAttribute("HeroId")=="OrangeNinja")
		else
			check("manual retry or timeout resolves collision "..index, d:GetAttribute("HeroId")=="Sasuke"
				and b:GetAttribute("HeroId")~="OrangeNinja" and (index==2 or b:GetAttribute("HeroId")=="Sasuke"))
		end
		for i,p in players do
			check("active and out of queue "..p.Name, Teams.IsParticipant(p) and p:GetAttribute("HeroChosenRound") == index
				and not p:GetAttribute("QueueStatus") and not p:GetAttribute("InVillage"))
			for j=i+1,#players do
				local enemy = mode == "Arena" or (i <= 2 and j > 2)
				check("sides "..i.."/"..j.." round "..index, Teams.IsEnemy(assert(p.Character),assert(players[j].Character)) == enemy)
			end
		end
		if mode == "SingleLane" then
			check("both duos keep their chosen sides through replay "..index,
				a:GetAttribute("TeamId") == "Blue" and b:GetAttribute("TeamId") == "Blue"
				and c:GetAttribute("TeamId") == "Red" and d:GetAttribute("TeamId") == "Red")
			Bases.Destroyed:Fire(c:GetAttribute("TeamId"), index)
		end
		waitFor("all four results "..index, Arena.Duration+10, function()
			local result = replica:FindFirstChild("Results")
			return state.phase == "Finished" and result and #result:GetChildren() == 4
		end)
		check("unanimous rematch offered "..index, replica:GetAttribute("ReplayRequired") == 4 and replica:GetAttribute("ReplayAvailable"))
		for _,p in players do command(p,if index == 1 then "Replay" else "Village",index) end
		if index ~= 1 then
			waitFor("both parties back", 30, function()
				return state.phase == "WaitingForPlayers" and visitor(a) and visitor(b) and visitor(c) and visitor(d)
			end)
		end
	end
	check("two duos returned after three rounds", #Players:GetPlayers() == 4 and state.roundId == 4 and not replica:FindFirstChild("Results"))
end

local function run()
	waitFor("two clients", 120, function()
		local all = Players:GetPlayers()
		return #all == 2 and replies[all[1]] and replies[all[2]] and Match.GetState()
	end)
	local state = assert(Match.GetState())
	local replica = Storage:WaitForChild("SurvivalState")
	local map = workspace:WaitForChild("Map")
	local players = Players:GetPlayers()
	local a, b = players[1], players[2]
	local keep = Instance.new("Folder")
	keep.Name, keep.Parent = "UnmanagedRoundSentinel", map
	local remoteCount, geometry = remotes(), nil :: number?
	local oldCores: {Humanoid} = {}
	local oldTowers: {Humanoid} = {}
	local function village()
		waitFor("both avatars back in Konoha", Config.ResultsSeconds + 35, function()
			return state.phase == "WaitingForPlayers" and visitor(a) and visitor(b)
		end)
		check("no old battlefield in village", not map:GetAttribute("BattlefieldReady")
			and not workspace:FindFirstChild("JungleCamps") and not workspace:FindFirstChild("BaseGuards")
			and not workspace:FindFirstChild("TrainingBots") and not replica:FindFirstChild("ArenaLoot"))
	end
	village()
	if disconnect then
		assert(game:GetService("RunService"):IsStudio() and game.PlaceId==0 and a.UserId<0 and b.UserId<0, "Local simulated users only")
		enter(a, "SingleLane", 1)
		enter(b, "SingleLane", 2)
		waitFor("draft", 40, function() return state.phase=="SelectingHeroes" and replica:GetAttribute("DraftEnds") end)
		command(a,"Confirm",1,"Neji")
		command(b,"Confirm",1,"Sasuke")
		waitFor("start",30,function() return state.phase=="InProgress" end)
		command(b,"Buy",1)
		waitFor("purchase",4,function()
			local profile=Progression.Get(b)
			return profile~=nil and profile.Owned.IronBlade
		end)
		local m=assert(b.Character)
		local id=b.UserId
		local side=a:GetAttribute("TeamId")
		local hp=assert(m:FindFirstChildOfClass("Humanoid"))
		waitFor("spawn protection",8,function()return not m:FindFirstChildOfClass("ForceField") end)
		m:PivotTo(CFrame.new(require(Storage.Shared.Config.MapConfig).Origin+Vector3.new(0,4,0)))
		check("lethal hit", Damage.Apply(assert(a.Character),hp,100000,"Pure")>0)
		waitFor("death",4,function()
			local profile=Progression.Get(b)
			return profile~=nil and profile.TotalDeaths==1 and typeof(b:GetAttribute("RespawnAt"))=="number"
		end)
		local deadline=b:GetAttribute("RespawnAt")
		local gold=Economy.GetGold(b)
		local start=workspace:GetServerTimeNow()
		b:Kick("End synthetic opponent session for local reconnect test")
		waitFor("disconnect",10,function() return b.Parent==nil and replica:GetAttribute("OpponentEnds") end)
		local limit=replica:GetAttribute("OpponentEnds") :: number
		check("real reservation",limit-start>=Config.ReconnectSeconds-.05 and limit-start<Config.ReconnectSeconds+10)
		local ticket=assert(Teams.Snapshot(id),"missing snapshot")
		check("death preserved",ticket.respawnAt==deadline and ticket.profile.TotalDeaths==1)
		check("purchase preserved",ticket.gold==gold and ticket.profile.Owned.IronBlade)
		check("missing opponent blocks attacks",not Damage.CanAct(a.Character))
		local roster=require(Storage.Shared.Game.MatchRoster)
		check("foreign user cannot join",not roster.join(Teams.Roster(),1234567,workspace:GetServerTimeNow()))
		waitFor("forfeit",Config.ReconnectSeconds+8,function()return state.phase=="Finished" end)
		check("waited full deadline",workspace:GetServerTimeNow()>=limit)
		check("forfeit after combat",state.winner==side and replica:GetAttribute("FinishReason")=="Forfeit")
		check("no incomplete replay",not replica:GetAttribute("ReplayAvailable"))
		local results=assert(replica:FindFirstChild("Results"),"missing forfeit results")
		check("two entries",#results:GetChildren()==2)
		command(a,"Village",1)
		waitFor("back to village",12,function()return visitor(a) and state.roundId==2 end)
		check("clean village",not Teams.Snapshot(id) and not replica:FindFirstChild("Results"))
		keep:Destroy()
		return
	end
	for index, mode in {"SingleLane","SingleLane","Arena","SingleLane"} do
		local arena = mode == "Arena"
		if index ~= 2 then
			enter(a, mode, 1)
			enter(b, mode, 2)
		end
		waitFor("draft "..index, Config.LoadingSeconds+10, function()
			local draftEnds=replica:GetAttribute("DraftEnds")
			return state.roundId == index and state.phase == "SelectingHeroes" and typeof(draftEnds)=="number" and draftEnds>0
		end)
		check("fresh draft "..index, Teams.MatchMode() == mode and state.wave == 0 and not state.winner
			and (replica:GetAttribute("ReplayVotes") or 0) == 0 and not a:GetAttribute("ReplayVoted")
			and not a:GetAttribute("HeroChosenRound") and not b:GetAttribute("HeroChosenRound"))
		local deadline = replica:GetAttribute("DraftEnds") :: number
		local left = deadline - workspace:GetServerTimeNow()
		check("server selection deadline "..index, left > 0 and left <= Config.DraftSeconds)
		if index > 1 then
			command(a, "Confirm", index-1, "Sasuke")
			task.wait(.15)
			check("old selection ignored", not a:GetAttribute("HeroChosenRound"))
		end
		command(a, "Confirm", index, "OrangeNinja")
		command(b, if index == 1 then "Highlight" else "Confirm", index, "Sasuke")
		if index == 1 then
			waitFor("server highlight", 3, function() return b:GetAttribute("DraftHighlight") == "Sasuke" end)
			check("highlight does not grant instant lock", b:GetAttribute("HeroChosenRound") == nil)
		end
		waitFor("combat "..index, Config.DraftSeconds+Config.LoadingSeconds+PreparationTime+10, function()
			return state.phase == "InProgress"
		end)
		if index == 1 then check("auto-confirm at deadline", state.startedAt >= deadline) end
		check("fresh roster and heroes "..index, a:GetAttribute("HeroId") == "OrangeNinja" and b:GetAttribute("HeroId") == "Sasuke"
			and a:GetAttribute("HeroChosenRound") == index and b:GetAttribute("HeroChosenRound") == index
			and Teams.IsEnemy(assert(a.Character),assert(b.Character)) and not workspace:GetAttribute("TrainingSize"))
		-- The only match-local remote is ArenaLoot.Exchange.
		check("stable remotes and scene "..index, remotes() == remoteCount + (if arena then 1 else 0) and workspace:FindFirstChild("Map") == map
			and keep.Parent == map and map:GetAttribute("BattlefieldMode") == mode)
		for _,p in players do
			local profile = assert(Progression.Get(p))
			check("fresh progression "..p.Name, profile.Level == (if arena then Progress.MaxLevel else Progress.StartingLevel)
				and profile.CurrentXP == 0 and next(profile.Owned) == nil and profile.TotalKills == 0 and profile.TotalDeaths == 0
				and profile.Assists == 0 and profile.TotalMinionKills == 0 and Economy.GetGold(p) == Progress.StartingGold)
		end
		check("no old summons or NPC swings", Clones.GetCount() == 0 and Strike.count() == 0 and AI.GetCount() == 0)
		local model = assert(a.Character)
		local enemy = b:GetAttribute("TeamId") :: string
		if arena then
			check("no Valley in Arena", connections() == 0 and not map:FindFirstChild("Towers")
				and not map:FindFirstChild("ShinobiScenery") and not map:FindFirstChild("Jungle")
				and not workspace:FindFirstChild("JungleCamps") and not workspace:FindFirstChild("BaseGuards")
				and #Jungle.GetAll() == 0 and replica:FindFirstChild("ArenaLoot"))
			task.wait(Arena.SpawnShield + .5)
			local victim = assert(b.Character)
			local hp = assert(victim:FindFirstChildOfClass("Humanoid"))
			check("Arena lethal hit", Damage.Apply(model, hp, 100000, "Pure") > 0)
			waitFor("Arena respawn", 30, function()
				local body = b.Character
				return body and body ~= victim and Teams.IsSpawnReady(b)
			end)
			check("one Arena kill and death", assert(Progression.Get(a)).TotalKills == 1 and assert(Progression.Get(b)).TotalDeaths == 1)
			print("[RoundTests] Waiting for the normal Arena clock")
			waitFor("Arena timer", Arena.Duration + 15, function() return state.phase == "Finished" end)
			check("Arena clock ended normally", math.abs(state.finishedAt-state.startedAt-Arena.Duration) < 2)
		else
			local guards = workspace:FindFirstChild("BaseGuards")
			check("one Valley battlefield", map:GetAttribute("StageRoundId") == index and guards and #guards:GetChildren() == 4
				and connections() == 2 and Structures.Remaining("Blue") == 1 and Structures.Remaining("Red") == 1
				and #Jungle.GetAll() > 0 and not replica:FindFirstChild("ArenaLoot") and not replica:GetAttribute("ArenaEnds"))
			local descendants = #map:GetDescendants()
			geometry = geometry or descendants
			check("Valley object count stable", descendants == geometry)
			for _,old in oldCores do check("no stale core humanoid", old.Parent == nil) end
			for _,old in oldTowers do check("no stale tower humanoid", old.Parent == nil) end
			table.clear(oldCores)
			table.clear(oldTowers)
			for _,base in Bases.GetAll() do
				table.insert(oldCores, base.humanoid)
				check("full core", not base.destroyed and base.humanoid.Health == base.humanoid.MaxHealth
					and base.model:GetAttribute("RoundId") == index and base.root.CanCollide)
			end
			for _,tower in Towers.GetAll() do
				local record = tower.structure
				table.insert(oldTowers,record.humanoid)
				check("full tower and no old missiles", record.humanoid.Health == record.humanoid.MaxHealth
					and record.model:GetAttribute("RoundId") == index and #tower.flights == 0 and not tower.logic.destroyed)
			end
			local profile = assert(Progression.Get(a))
			local session = assert(Native.Get(a))
			check("fresh cooldowns and no old forest buffs", session.clones.cooldownAt == 0 and not workspace:GetAttribute("SiegeBlue")
				and not workspace:GetAttribute("RenewalRed"))
			workspace:SetAttribute("SiegeBlue", workspace:GetServerTimeNow()+120)
			workspace:SetAttribute("RenewalRed", workspace:GetServerTimeNow()+120)
			if index > 1 then
				command(a, "Buy", index-1)
				Bases.Destroyed:Fire(enemy, index-1)
				task.wait(.2)
				check("stale order and destruction ignored", state.phase == "InProgress" and not profile.Owned.IronBlade)
			end
			command(a, "Buy", index)
			waitFor("shop purchase", 3, function() return profile.Owned.IronBlade end)
			check("one debit after replayed request", Economy.GetGold(a) == Progress.StartingGold - Blade.Cost)
			local unit = assert(Spawner.Spawn(enemy,"Mid","Melee",1))
			local hp = assert(unit:FindFirstChildOfClass("Humanoid"))
			check("fresh wave can spawn", unit:GetAttribute("RoundId") == index and Damage.Apply(model,hp,100000,"Pure") > 0)
			waitFor("one minion reward", 3, function() return profile.TotalMinionKills == 1 end)
			check("same minion cannot pay twice", Damage.Apply(model,hp,100000,"Pure") == 0 and profile.TotalMinionKills == 1)
			Progression.AddXP(a, 500)
			local cast, why = Native.TryCast(a, "ShadowClones", index, workspace:GetServerTimeNow(), nil)
			check("summon before finish "..tostring(why), cast)
			waitFor("live clones", 4, function() return Clones.GetCount() > 0 end)
			local core = assert(Bases.Get(enemy))
			check("protected core", Damage.Apply(model,core.humanoid,100000,"Pure") == 0)
			local tower = assert(Structures.FrontTower(enemy, "Mid"))
			local gold = Economy.GetGold(a)
			check("tower bounty paid once", Damage.Apply(model,tower.humanoid,100000,"Pure") > 0
				and Damage.Apply(model,tower.humanoid,100000,"Pure") == 0 and Economy.GetGold(a) == gold + Tower.TeamGold)
			check("core lethal hit", Damage.Apply(model,core.humanoid,100000,"Pure") > 0)
			waitFor("Valley finish", 5, function() return state.phase == "Finished" end)
			check("Valley victory", state.winner == a:GetAttribute("TeamId") and not Damage.CanAct(model))
		end

		waitFor("result rows", 4, function()
			local results = replica:FindFirstChild("Results")
			return results and #results:GetChildren() == 2
		end)
		check("no stale clones or attacks at finish", Strike.count() == 0 and Clones.GetCount() == 0)
		local first, second = command(a, "Inspect", index), command(b, "Inspect", index)
		check("one complete results panel per client "..tostring(first.title).." / "..tostring(second.title), first.visible and second.visible and first.copies == 1 and second.copies == 1
			and first.complete and second.complete and (arena or first.title == "ПОБЕДА" and second.title == "ПОРАЖЕНИЕ"))
		check("replay offered to both", replica:GetAttribute("ReplayRequired") == 2 and replica:GetAttribute("ReplayAvailable") == true)
		local stamp = state.finishedAt
		local balance = Economy.GetGold(a)
		command(a, "Replay", index-1)
		task.wait(.2)
		check("foreign replay discarded", (replica:GetAttribute("ReplayVotes") or 0) == 0)
		command(a, "Replay", index)
		command(a, "Replay", index)
		waitFor("one vote", 2, function() return replica:GetAttribute("ReplayVotes") == 1 end)
		check("no duplicate vote, finish, or passive income", state.phase == "Finished" and state.finishedAt == stamp
			and state.roundId == index and Economy.GetGold(a) == balance)
		if index == 1 then
			command(b, "Replay", index)
		elseif index == 4 then
			village()
			check("automatic return after results", workspace:GetServerTimeNow() >= stamp + Config.ResultsSeconds)
		else
			command(b, "ChangeMode", index)
			waitFor("individual return", 15, function() return b:GetAttribute("InVillage") end)
			check("other player retains results", not a:GetAttribute("InVillage") and state.phase == "Finished")
			command(a, "Village", index)
			village()
		end
	end
	check("four full rounds without a rejoin", state.roundId == 5 and #Players:GetPlayers() == 2 and remotes() == remoteCount)
	if checkDraftExit then
		assert(game:GetService("RunService"):IsStudio() and game.PlaceId==0 and a.UserId<0 and b.UserId<0, "Local simulated users only")
		enter(a, "SingleLane", 2)
		enter(b, "SingleLane", 1)
		waitFor("fifth draft", 40, function() return state.phase=="SelectingHeroes" and replica:GetAttribute("DraftEnds") end)
		command(a,"Confirm",5,"Neji")
		waitFor("choice",5,function()return a:GetAttribute("HeroChosenRound")==5 end)
		b:Kick("Local test of departure during selection")
		waitFor("incomplete draft cancelled",12,function() return state.phase=="Finished" end)
		check("no unbalanced match",state.startedAt==0 and not state.winner and replica:GetAttribute("FinishReason")=="Cancelled")
		local results=assert(replica:FindFirstChild("Results"),"missing cancelled draft results")
		check("no awards or vote",not replica:GetAttribute("ReplayAvailable") and #results:GetChildren()==0)
		command(a,"Search",5)
		waitFor("search again",20,function() return a:GetAttribute("QueueStatus")=="Searching" end)
		check("same queue and chosen side",a:GetAttribute("QueueMode")=="SingleLane" and a:GetAttribute("QueueSize")==2
			and a:GetAttribute("QueueSide")=="Red" and state.roundId==6)
	end
	keep:Destroy()
end
local ok, failure = xpcall(if partyTest then runParties else run, function(message) return debug.traceback(tostring(message), 2) end)
driver:Destroy()
if ok then
	workspace:SetAttribute("RoundTestsPassed", count)
	print("[RoundTests] ALL PASS: "..count..(if partyTest then " party checks" elseif disconnect then " departure checks" else " Valley, Valley, Arena, Valley checks"))
else
	workspace:SetAttribute("RoundTestsFailed", tostring(failure))
	warn("[RoundTests] FAILED after "..count..": "..tostring(failure))
end

if partyTest or disconnect or checkDraftExit or test:GetTestArgs() == "RoundTests" then
	test:EndTest(if ok then "PASS "..count else "FAIL "..count.." "..tostring(failure))
end
