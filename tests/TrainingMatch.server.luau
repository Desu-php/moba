--!nonstrict
-- Private Studio fixture. The initial Valley has no stat, health or time edits.
assert(game:GetService("RunService"):IsStudio())
local Players=game.Players
local R=game.ReplicatedStorage
local S=game.ServerScriptService.Server.Services
local driver=Instance.new("RemoteEvent")
driver.Name="TrainingRoundDriver"
driver.Parent=R
local log={}
local function mark(text)
	table.insert(log,text)
	workspace:SetAttribute("TrainingReport",table.concat(log," / "))
	print("[Training]",text)
end
local function waitFor(label,test,seconds)
	local deadline=os.clock()+(seconds or 45)
	repeat
		if test() then mark(label);return end
		task.wait(.15)
	until os.clock()>deadline
	error("Timeout "..label)
end
local function run()
	local state=assert(R:WaitForChild("SurvivalState",60))
	local teams=require(S.TeamService)
	local bots=require(S.TrainingBots)
	local pads=require(R.Shared.Config.VillageLobby)
	local sizes=require(R.Shared.Config.MatchSizes).Training
	local p=Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local results,previous
	local account=require(S.AccountService)
	local settlements=0
	local original=account.finish
	account.finish=function(...)
		settlements+=1
		return original(...)
	end
	driver.OnServerEvent:Connect(function(who,n,tag)
		if p==who and tag=="Results" then results=n end
	end)
	local hits,casts={},{}
	require(S.DamageService).Applied.Event:Connect(function(a,t,damage)
		if a:GetAttribute("TrainingBotId") and damage>0 then
			local k=t:GetAttribute("EntityKind")
			hits[k]=(hits[k] or 0)+damage
			workspace:SetAttribute("TrainingHits_"..k,math.floor(hits[k]))
		end
	end)
	local function phase(name) return state:GetAttribute("Phase")==name end
	local function village(epoch)
		waitFor("village "..epoch,function()
			return state:GetAttribute("RoundId")==epoch and p:GetAttribute("InVillage") and teams.IsSpawnReady(p)
				and p.Character and p.Character:GetAttribute("VillageVisitor")
		end,65)
		assert(not workspace:FindFirstChild("TrainingBots") and not workspace:GetAttribute("TrainingSize"))
		assert(not state:FindFirstChild("Results") and not state:GetAttribute("ArenaEnds"))
	end
	local function start(epoch,mode,replay)
		if not replay then
			village(epoch)
			task.wait(1)
			p.Character:PivotTo(CFrame.new(pads.Origin+pads.Pads[mode.."Training"].Offset+Vector3.yAxis*4))
		end
		waitFor(mode.." draft "..epoch,function()
			return phase("SelectingHeroes") and state:GetAttribute("RoundId")==epoch and state:GetAttribute("DraftEnds")
		end,65)
		assert(state:GetAttribute("MatchId")~=previous and not state:FindFirstChild("Results"))
		previous=state:GetAttribute("MatchId")
		assert(not workspace:FindFirstChild("TrainingBots") and not p:GetAttribute("ReplayVoted"))
		assert(workspace:GetAttribute("TrainingSize")==sizes[mode] and teams.Count()==1)
		driver:FireClient(p,epoch,"Confirm")
		waitFor(mode.." combat "..epoch,function()
			return phase("InProgress") and workspace:FindFirstChild("TrainingBots") and #bots.results()==sizes[mode]-1
		end)
		assert(p:GetAttribute("HeroId")=="Neji" and teams.MatchMode()==mode)
		for _,row in bots.results() do
			assert(row.teamId~=p:GetAttribute("TeamId") and row.profile.TotalDeaths==0 and row.profile.TotalKills==0)
			assert(row.profile.Level==(if mode=="Arena" then 30 else 1))
		end
		driver:FireClient(p,epoch-1,"ExitTraining")
	end
	local function finish(epoch,mode,limit)
		waitFor("finish "..epoch,function()
			for _,m in (if workspace:FindFirstChild("TrainingBots") then workspace.TrainingBots:GetChildren() else {}) do
				for k in m:GetAttributes() do
					if k:sub(1,6)=="Ready_" and not casts[k] then casts[k]=true;mark(k) end
				end
			end
			return phase("Finished") and state:FindFirstChild("Results")
		end,limit)
		assert(state:GetAttribute("FinishReason")==(if mode=="Arena" then "Time" else "Throne"))
		local board=state.Results:GetChildren()
		assert(#board==sizes[mode] and not workspace:FindFirstChild("TrainingBots"))
		local count=0
		for _,row in board do
			if row:GetAttribute("Bot") then
				count+=1
				if mode=="SingleLane" then
					assert(row:GetAttribute("Won") and row:GetAttribute("MinionKills")>0 and row:GetAttribute("Level")>1)
					mark("CS "..row:GetAttribute("MinionKills").." lvl "..row:GetAttribute("Level"))
				end
			end
			if mode=="Arena" then assert(row:GetAttribute("Rank") and row:GetAttribute("Level")==30) end
		end
		assert(count==sizes[mode]-1 and state:GetAttribute("ReplayRequired")==1 and state:GetAttribute("ReplayAvailable"))
		assert(settlements==0,"unexpected competitive settlement")
		waitFor("HUD "..epoch,function() return results==epoch end,12)
		task.wait(3)
		driver:FireClient(p,epoch,"Replay")
	end
	local function respawn(epoch)
		local first=workspace.TrainingBots:GetChildren()[1]
		local id=first:GetAttribute("TrainingBotId")
		local originalProfile=require(S.CharacterStatsService).BotProfile(first)
		task.wait(2)
		assert(phase("InProgress"))
		first.Humanoid.Health=0
		local old=p.Character
		old.Humanoid.Health=0
		waitFor("revived "..epoch,function()
			for _,m in workspace.TrainingBots:GetChildren() do
				if m~=first and m:GetAttribute("TrainingBotId")==id and m.Humanoid.Health>0 then
					assert(not require(S.CharacterStatsService).BotProfile(first) and require(S.CharacterStatsService).BotProfile(m)==originalProfile)
					return p.Character and p.Character~=old and teams.IsSpawnReady(p) and p.Character.Humanoid.Health>0
				end
			end
		end,50)
		driver:FireClient(p,epoch,"ExitTraining")
	end
	if script:GetAttribute("ArenaOnly") then
		start(1,"Arena",false)
		finish(1,"Arena",require(R.Shared.Game.ArenaRules).Duration+12)
		assert(hits.Hero and next(casts),"expected hero damage and spells")
		start(2,"Arena",true)
		respawn(2)
		village(3)
		mark("PASS")
		return
	end
	start(1,"SingleLane",false)
	finish(1,"SingleLane",2400)
	assert(hits.Minion and hits.Tower and hits.Base,"expected direct siege and last hits")
	start(2,"SingleLane",true)
	respawn(2)
	start(3,"Arena",false)
	finish(3,"Arena",require(R.Shared.Game.ArenaRules).Duration+12)
	assert(hits.Hero and next(casts),"expected hero damage and spells")
	start(4,"Arena",true)
	respawn(4)
	village(5)
	mark("PASS")
end
local ok,err=xpcall(run,debug.traceback)
if not ok then mark("FAIL "..err);warn(err) end
