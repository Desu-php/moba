--!nonstrict
-- Insert only in a private Studio copy. One human, real training bots and client remotes.
assert(game:GetService("RunService"):IsStudio())
local Players = game:GetService("Players")
local R = game.ReplicatedStorage
local S = game.ServerScriptService.Server.Services
local driver = Instance.new("RemoteEvent")
driver.Name = "TrainingRoundDriver"
driver.Parent = R
local log = {}
local function mark(label)
	table.insert(log,label)
	workspace:SetAttribute("RoundReport",table.concat(log," / "))
	print("[RoundTraining]",label)
end
local function untilTrue(label, test, limit)
	local deadline = os.clock() + (limit or 35)
	repeat
		if test() then mark(label); return end
		task.wait(.1)
	until os.clock() > deadline
	error("Timeout "..label)
end
local function run()
	local state = assert(R:WaitForChild("SurvivalState",60))
	local teams = require(S.TeamService)
	local bases = require(S.BaseService)
	local economy = require(S.EconomyService)
	local profiles = require(S.HeroProgressionService)
	local config = require(R.Shared.Config.VillageLobby)
	local rules = require(R.Shared.Game.ArenaRules)
	local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local previous, remoteCount
	local seen = {}
	driver.OnServerEvent:Connect(function(who,epoch,tag)
		if p==who and state:GetAttribute("RoundId")==epoch then seen[epoch]=tag end
	end)
	local function phase(value) return state:GetAttribute("Phase")==value end
	for i, mode in {"SingleLane","SingleLane","Arena","SingleLane"} do
		if i~=2 then
			untilTrue("village "..i,function() return p:GetAttribute("InVillage") and teams.IsSpawnReady(p)
				and p.Character:GetAttribute("VillageVisitor") end,55)
			task.wait(1)
			p.Character:PivotTo(CFrame.new(config.Origin+config.Pads[mode.."Training"].Offset+Vector3.new(0,4,0)))
		end
		untilTrue(mode.." draft "..i,function() return phase("SelectingHeroes") and state:GetAttribute("RoundId")==i and state:GetAttribute("DraftEnds") end,60)
		assert(previous~=state:GetAttribute("MatchId") and not state:FindFirstChild("Results") and not p:GetAttribute("ReplayVoted"))
		previous=state:GetAttribute("MatchId")
		assert(not workspace:FindFirstChild("TrainingBots") and not state:GetAttribute("ArenaEnds"))
		assert(require(S.NarutoSummonService).GetCount()==0)
		assert(teams.MatchMode()==mode and state:GetAttribute("Wave")==0)
		local count=0
		for _,v in R:GetDescendants() do if v:IsA("RemoteEvent") then count+=1 end end
		assert(not remoteCount or remoteCount==count,"Remote count grew")
		remoteCount=count
		driver:FireClient(p,i,if i==1 then "Highlight" else "Confirm")
		untilTrue("combat "..i,function() return phase("InProgress") and workspace:FindFirstChild("TrainingBots") end,50)
		assert(p:GetAttribute("HeroId")=="Neji" and p:GetAttribute("HeroChosenRound")==i)
		local profile=profiles.Get(p)
		assert(profile.Level==(if mode=="Arena" then 30 else 1) and profile.TotalKills==0 and profile.TotalDeaths==0)
		assert(next(profile.Owned)==nil and profile.CurrentXP==0)
		assert(not state:GetAttribute("ResultsEnds") and not state:GetAttribute("OpponentEnds"))
		if mode~="Arena" then
			assert(economy.GetGold(p)==100,"gold carried")
			assert(bases.Get("Red").humanoid.Health==bases.Get("Red").humanoid.MaxHealth)
			assert(economy.AddGold(p,513,"QA")==513)
			profiles.AddXP(p,1200)
			task.wait(2)
			bases.Get("Red").humanoid.Health=0
		end
		untilTrue("result "..i,function() return phase("Finished") and state:FindFirstChild("Results") end, rules.Duration+10)
		assert(#state.Results:GetChildren()==(if mode=="Arena" then 4 else 2))
		assert(state:GetAttribute("ReplayRequired")==1 and state:GetAttribute("ReplayAvailable"))
		assert(state:GetAttribute("FinishReason")==(if mode=="Arena" then "Time" else "Throne"))
		untilTrue("HUD "..i,function() return seen[i]=="Results" end,12)
		task.wait(4)
		if i<4 then driver:FireClient(p,i,if i==1 then "Replay" else "ChangeMode") end
	end
	untilTrue("auto return",function() return state:GetAttribute("RoundId")==5 and p:GetAttribute("InVillage") and teams.IsSpawnReady(p) end,50)
	assert(not workspace:FindFirstChild("TrainingBots") and not state:FindFirstChild("Results") and economy.GetGold(p)==100)
	-- Vote again in the other mode. Leave the next draft untouched to check AFK.
	task.wait(1)
	p.Character:PivotTo(CFrame.new(config.Origin+config.Pads.ArenaTraining.Offset+Vector3.new(0,4,0)))
	untilTrue("extra Arena draft",function() return phase("SelectingHeroes") and state:GetAttribute("DraftEnds") end,60)
	driver:FireClient(p,5,"Confirm")
	untilTrue("extra Arena",function() return phase("InProgress") and state:GetAttribute("MatchMode")=="Arena" end)
	untilTrue("extra Arena HUD",function() return phase("Finished") and seen[5]=="Results" end,rules.Duration+12)
	task.wait(5)
	driver:FireClient(p,5,"Replay")
	untilTrue("Arena replay",function() return phase("SelectingHeroes") and state:GetAttribute("RoundId")==6 and state:GetAttribute("DraftEnds") end)
	assert(not p:GetAttribute("ReplayVoted") and not state:GetAttribute("ArenaEnds") and not state:FindFirstChild("Results"))
	untilTrue("AFK to village",function()
		assert(not phase("InProgress"),"AFK player started a fight")
		return state:GetAttribute("RoundId")==7 and p:GetAttribute("InVillage") and teams.IsSpawnReady(p)
	end,50)
	assert(not workspace:FindFirstChild("TrainingBots") and state:GetAttribute("Winner")=="" and economy.GetGold(p)==100)
	local stats=require(game.ServerScriptService.Server.Services.GameAnalytics).inspect()
	local counts={}
	for _,event in stats.events do counts[event.name]=(counts[event.name] or 0)+1 end
	assert(stats.errors==0,"Analytics adapter failed")
	assert(counts.MatchStart==5 and counts.RoundStart==5 and counts.RoundEnd==5,"Round count mismatch")
	assert(counts.ResultsViewed==5 and counts.Battles==3 and counts.Replay==2,"Results or replay mismatch")
	assert(counts.Onboarding==11 and not counts.Tokens and not counts.Reward,"Training analytics mismatch")
	mark("analytics")
	mark("PASS")
end
local ok, message = xpcall(run,debug.traceback)
if not ok then mark("FAIL "..message);warn(message) end
