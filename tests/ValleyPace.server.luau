--!nonstrict
-- Inject both ValleyPace scripts into a QA copy only. Run 2 clients with "ValleyPace"
-- or 4 with "ValleyPace2". Accelerated enemy waves and scripted fixed hits.
-- No time warps, wallet writes, profile edits or changes to damage coefficients.
if not game:GetService("RunService"):IsStudio() then return end
local test = game:GetService("StudioTestService")
local size = ({ValleyPace=2, ValleyPace2=4, ValleyPace5=10})[test:GetTestArgs()]
if not size then return end
local players = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local s = game.ServerScriptService.Server.Services
local metrics = {}
local function mark(line)
	table.insert(metrics,line)
	print("[ValleyPace]",line)
end
local function await(label, predicate, seconds)
	local deadline = os.clock() + (seconds or 60)
	repeat
		if predicate() then return end
		task.wait(.05)
	until os.clock() > deadline
	error("Timeout at "..label)
end

local function run()
	local board = assert(rs:WaitForChild("SurvivalState",60))
	local village = require(rs.Shared.Config.VillageLobby)
	local teams = require(s.TeamService)
	local heroes = require(s.HeroService)
	local damage = require(s.DamageService)
	local economy = require(s.EconomyService)
	local progression = require(s.HeroProgressionService)
	local shop = require(s.ItemShopService)
	local items = require(rs.Shared.Config.ItemConfig)
	local rules = require(rs.Shared.Game.ProgressionRules).configure(require(rs.Shared.Config.ProgressionConfig),items.Items)
	local build = assert(require(rs.Shared.Game.ShopSuggestions).build("Madara","sustain"))
	local minions = require(rs.Shared.Config.MinionConfig)
	local spawner = require(s.MinionSpawnerService)
	local structures = require(s.StructureService)
	local ai = require(s.MinionAIService)
	local state = assert(teams.GetState())
	await("all visitors",function()
		local list = players:GetPlayers()
		if #list ~= size then return false end
		for _,p in list do
			if not p:GetAttribute("InVillage") or not teams.IsSpawnReady(p) or not p.Character then return false end
		end
		return true
	end,90)
	local group = players:GetPlayers()
	for index,p in group do
		local pad = assert(village.Pads["SingleLane"..size.."_"..index])
		p.Character:PivotTo(CFrame.new(village.Origin+pad.Offset+Vector3.yAxis*4))
	end
	local lineup={"Madara","Kakashi","Sasuke","Itachi","Neji"}
	local function begin(round)
		await("draft "..round,function() return state.roundId==round and state.phase=="SelectingHeroes" end)
		assert(teams.MatchMode()=="SingleLane" and not workspace:GetAttribute("TrainingSize"))
		for i,p in group do
			assert(p:GetAttribute("TeamId")==(if i%2==1 then "Blue" else "Red"),"wrong side")
			local slot=math.ceil(i/2)
			if slot>1 then
				local ok,reason=heroes.TrySelect(p,lineup[1])
				assert(not ok and reason=="Героя уже выбрал союзник" and p:GetAttribute("HeroChosenRound")==nil)
			end
			assert(heroes.TrySelect(p,lineup[slot]))
		end
		await("battle "..round,function() return state.phase=="InProgress" end)
		for _,p in group do
			local data = assert(progression.Get(p))
			assert(data.Level==1 and data.CurrentXP==0 and data.TotalMinionKills==0 and not next(data.Owned))
			assert(economy.GetGold(p)==100 and not next(data.ReadyAt) and not next(data.RefundUntil))
		end
		assert(workspace.Map:GetAttribute("ValleyBossEnabled")==(size>=4))
		mark("round "..round.." "..size.." players, fresh profiles")
	end
	begin(1)
	local function elapsed() return workspace:GetServerTimeNow()-state.startedAt end
	-- Stop the scheduled rollout, then spawn one real enemy formation per step.
	state.nextWaveAt = state.startedAt+3600
	local a = group[1]
	local attacker = a.Character
	local origin = require(rs.Shared.Config.MapConfig).Origin + Vector3.yAxis*6
	for i,p in group do
		local rig = p.Character
		rig.HumanoidRootPart.Anchored=true
		rig:PivotTo(CFrame.new(origin+Vector3.new(if i%2==1 then -6 else 6,0,i*4-20)))
	end
	local data = assert(progression.Get(a))
	local request, spent = 0,0
	local function buy(id)
		-- Replay creates a fresh profile while keeping the same Player.
		local profile = assert(progression.Get(a))
		local before = economy.GetGold(a)
		local price = rules.purchaseCost(profile.Owned,id)
		assert(before>=price)
		request += 1
		assert(shop.HandleRequest(a,request,id,state.roundId))
		spent += price
		assert(profile.Owned[id] and economy.GetGold(a)==before-price,id.." debit")
		mark(string.format("%s %d @%.2fs",id,price,elapsed()))
	end
	buy("ChakraPaper")
	assert(not shop.HandleRequest(a,request,"ChakraPaper",state.roundId) and economy.GetGold(a)==20)
	local n=1
	for wave=1,100 do
		local corpses = {}
		for slot,kind in minions.WaveComposition do
			local model = assert(spawner.Spawn("Red","Mid",kind,slot))
			model:PivotTo(CFrame.new(origin+Vector3.zAxis*(slot*5-10)))
			local hp=model:FindFirstChildOfClass("Humanoid")
			assert(damage.Apply(attacker,hp,hp.MaxHealth,"Fixed")==hp.MaxHealth,kind.." lethal hit")
			assert(damage.Apply(attacker,hp,1,"Fixed")==0,"double death")
			table.insert(corpses,model)
		end
		await("wave "..wave,function() return data.TotalMinionKills==wave*4 end,5)
		for _,model in corpses do ai.Remove(model) end
		if wave==1 then
			for i,p in group do
				local profile=progression.Get(p)
				local blue=i%2==1
				assert(profile.Level==(if blue then 3 else 1) and profile.CurrentXP==(if blue then 75 else 0),"wave XP")
				assert(economy.GetGold(p)==(if p==a then 105 elseif blue then 155 else 100),"wave payout")
			end
			mark(if size==2 then "wave 85 gold, 325 XP, enemy 0" else "wave 85/55 gold, 325 XP per nearby ally, enemies 0")
		end
		local id=build.Items[n]
		if economy.GetGold(a)>=rules.purchaseCost(data.Owned,id) then
			buy(id)
			assert(not data.Owned.ChakraPaper,"component was not consumed")
			n+=1
			if n>#build.Items then break end
		end
		task.wait(.10)
	end
	assert(n==7 and spent==7600)
	mark(string.format("%d last hits, %d spent, %d left",data.TotalMinionKills,spent,economy.GetGold(a)))
	local core=assert(require(s.BaseService).Get("Red"))
	local tower=assert(structures.FrontTower("Red","Mid"))
	assert(damage.Apply(attacker,core.humanoid,100,"Fixed")==0 and not structures.CanReceive(core.model))
	local start=elapsed()
	assert(damage.Apply(attacker,tower.humanoid,100,"Fixed")==25,"unsupported siege")
	local grid=require(s.UnitGrid)
	local fighters=require(s.FighterStateService)
	local support={}
	for slot,kind in minions.WaveComposition do
		local unit=assert(spawner.Spawn("Blue","Mid",kind,slot))
		-- Keep tower support alive and targetable without letting the wave
		-- attack the structure or triggering recovery for a pinned root.
		unit:PivotTo(CFrame.new(tower.root.Position+Vector3.new(-12,0,slot*5-10)))
		fighters.StunSpell(assert(fighters.Get(unit)),10)
		grid.touch(unit)
		table.insert(support,unit)
	end
	local function strike(hp,count)
		for _=1,count do
			task.wait(.5)
			local expected=math.min(hp.Health,100)
			assert(expected>0 and damage.Apply(attacker,hp,100,"Fixed")==expected,"siege damage")
		end
		assert(hp.Health==0)
	end
	strike(tower.humanoid,6)
	mark(string.format("tower @%.2fs (+%.2fs)",elapsed(),elapsed()-start))
	for _,unit in support do ai.Remove(unit) end
	assert(structures.CanReceive(core.model),"throne locked")
	start=elapsed()
	strike(core.humanoid,15)
	mark(string.format("throne @%.2fs (+%.2fs)",elapsed(),elapsed()-start))
	await("victory",function() return board:GetAttribute("Phase")=="Finished" end,5)
	assert(board:GetAttribute("Winner")=="Blue" and board:GetAttribute("FinishReason")=="Throne")
	board:SetAttribute("ValleyPaceReplay",state.roundId)
	begin(2)
	assert(not shop.HandleRequest(a,request+1,"IronBlade",1) and economy.GetGold(a)==100,"stale round")
	assert(structures.FrontTower("Red","Mid") and not structures.CanReceive(require(s.BaseService).Get("Red").model))
	buy("ChakraPaper")
end
local ok,err=xpcall(run,debug.traceback)
local summary=(if ok then "PASS" else "FAIL "..tostring(err)).." | "..table.concat(metrics," | ")
print("[ValleyPace]",summary)
test:EndTest(summary)
