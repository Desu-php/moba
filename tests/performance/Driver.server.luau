--!nonstrict
-- Full map test copy only. Keep production stats and lifetimes, accelerate only
-- the Arena clock and round ending. Requires one local Player.
local boot=os.clock()
local Run=game:GetService("RunService")
assert(Run:IsStudio())
local R=game.ReplicatedStorage
local S=game.ServerScriptService.Server.Services
local hub=Instance.new("RemoteEvent")
hub.Name="Perf07"
local ready
hub.OnServerEvent:Connect(function(p,action)
	if action=="ready" then ready=p end
end)
hub.Parent=R
local window,peak,finish=require(R.PerfWindow)(script)
local function waitFor(name,check,limit)
	local deadline=os.clock()+(limit or 45)
	repeat
		task.wait(.1)
		assert(os.clock()<deadline,"timeout "..name)
	until check()
end
local function run()
	local state=assert(R:WaitForChild("SurvivalState",60))
	local teams=require(S.TeamService)
	local config=require(R.Shared.Config.VillageLobby)
	local summons=require(S.NarutoSummonService)
	local cfg=require(R.Shared.Abilities.NarutoDefinitions).Clones
	local dev=require(S.DeveloperCommandService)
	local ability=require(S.AbilityService)
	local towers=require(S.TowerService)
	local ai=require(S.MinionAIService)
	local bases=require(S.BaseService)
	local spawnUnit=require(S.MinionSpawnerService)
	local profiles=require(S.HeroProgressionService)
	local economy=require(S.EconomyService)
	local wave=require(R.Shared.Config.MinionConfig).WaveComposition
	local impacts,shots=0,0
	local monitor=Run.Heartbeat:Connect(function() peak(summons.GetCount()) end)
	local contact=towers.Event.Event:Connect(function(kind)
		if kind=="Impact" then impacts+=1 end
	end)
	local strikes=ai.Shot.Event:Connect(function() shots+=1 end)
	waitFor("client",function() return ready end,75)
	local p=ready
	assert(#game.Players:GetPlayers()==1)
	local function village()
		return p:GetAttribute("InVillage") and teams.IsSpawnReady(p) and p.Character:GetAttribute("VillageVisitor")
	end
	local function phase(value) return state:GetAttribute("Phase")==value end
	local function send(name,i) hub:FireClient(p,name,i) end
	local function mark(name,i)
		script:SetAttribute("Stage",name)
		window(name)
		send(name,i)
	end
	local function checkpoint(i)
		waitFor("village",village)
		mark("rest"..i,i)
		task.wait(6)
		assert(not workspace:FindFirstChild("TrainingBots") and not state:FindFirstChild("Results"))
		assert(summons.GetCount()==0 and ai.GetCount()==0,"active units after return")
		assert(next(profiles.Get(p).Owned)==nil and economy.GetGold(p)==100,"inventory carried")
	end
	checkpoint(0)
	for i,mode in {"SingleLane","SingleLane","SingleLane","Arena"} do
		mark("load"..i,i)
		local t=os.clock()
		p.Character:PivotTo(CFrame.new(config.Origin+config.Pads[mode.."Training"].Offset+Vector3.new(0,4,0)))
		waitFor("draft",function() return phase("SelectingHeroes") and state:GetAttribute("DraftEnds") end,65)
		local epoch=state:GetAttribute("RoundId")
		send("draft",epoch)
		waitFor("combat",function() return phase("InProgress") and workspace:FindFirstChild("TrainingBots") end)
		assert(p:GetAttribute("HeroId")=="OrangeNinja" and teams.MatchMode()==mode)
		script:SetAttribute("join"..i,math.round((os.clock()-t)*1000))
		mark("spawn"..i,i)
		task.wait(3)
		if mode=="SingleLane" then
			assert(dev.Execute(p,"level 30"))
			task.wait(.5)
			for j=1,2 do
				assert(dev.Execute(p,"refresh"))
				mark("cast"..i.."_"..j,i)
				local ok,msg=ability.TryCast(p,100000+i*10+j,p.Character,"ShadowClones")
				assert(ok,msg)
				local high=0
				local started=os.clock()
				repeat
					Run.Heartbeat:Wait()
					high=math.max(high,summons.GetCount())
				until os.clock()-started>=4
				assert(high==cfg.MassCount,"clones "..high)
				mark("live"..i.."_"..j,i)
				task.wait(math.max(0,cfg.Lifetime-4)+2)
				assert(summons.GetCount()==0,"expiry")
			end
			mark("tower"..i,i)
			local pos
			for _,tower in towers.GetAll() do
				if tower.structure.teamId=="Blue" then pos=tower.structure.root.Position break end
			end
			assert(pos,"no tower")
			local centre=Vector3.new(pos.X+12,p.Character:GetPivot().Position.Y,pos.Z)
			p.Character:PivotTo(CFrame.new(centre+Vector3.new(-6,1,0)))
			shots,impacts=0,0
			for n=1,3 do
				for slot,kind in wave do
					for _,team in {"Blue","Red"} do
						local m=assert(spawnUnit.Spawn(team,"Mid",kind,slot))
						local x=(if team=="Blue" then -1 else 1)*(n*4)
						m:PivotTo(CFrame.new(centre+Vector3.new(x,0,(slot-2.5)*4)))
						local unit=ai.GetAll()[m]
						unit.lastPosition=unit.root.Position
					end
				end
				Run.Heartbeat:Wait()
			end
			task.wait(9)
			script:SetAttribute("impacts"..i,impacts)
			script:SetAttribute("shots"..i,shots)
			assert(impacts>0 and shots>0,"tower load not active")
			bases.Get("Red").humanoid.Health=0
		else
			mark("arena",i)
		end
		waitFor("results",function() return phase("Finished") and state:FindFirstChild("Results") end)
		assert(#state.Results:GetChildren()==(if mode=="Arena" then 4 else 2))
		assert(state:GetAttribute("FinishReason")==(if mode=="Arena" then "Time" else "Throne"))
		mark("result"..i,i)
		task.wait(4)
		send("back",epoch)
		checkpoint(i)
	end
	finish()
	monitor:Disconnect()
	contact:Disconnect()
	strikes:Disconnect()
	send("stop",4)
	script:SetAttribute("Stage","PASS")
end
local ok,err=xpcall(run,debug.traceback)
if not ok then script:SetAttribute("Error",err) error(err) end
