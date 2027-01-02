--!nonstrict
-- StudioTestService:ExecuteMultiplayerTestAsync(8,"PerfArena8")
-- For the Valley use PerfSingleLane2 or PerfSingleLane6.
local test=game:GetService("StudioTestService")
assert(game:GetService("RunService"):IsStudio())
local mode,digits=tostring(test:GetTestArgs()):match("^Perf(%a+)(%d+)$")
if not mode then return end
local n=tonumber(digits)
local R=game.ReplicatedStorage
local players=game.Players
local H=game.HttpService
local S=game.ServerScriptService.Server.Services
local ready,results={},{}
local remote=Instance.new("RemoteEvent")
remote.Name="PerfPeers"
remote.OnServerEvent:Connect(function(p,event,data)
	if event=="ready" then ready[p]=true elseif event=="result" then results[p]=data end
end)
remote.Parent=R
local function waitFor(label,fn)
	local stop=os.clock()+(if label=="village" then 180 else 75)
	repeat task.wait(.1) assert(os.clock()<stop,"timeout "..label.." players="..#players:GetPlayers()) until fn()
end
local function run()
	local state=assert(R:WaitForChild("SurvivalState",65))
	local teams=require(S.TeamService)
	local dev=require(S.DeveloperCommandService)
	local heroes=require(S.HeroService)
	local ability=require(S.AbilityService)
	local summons=require(S.NarutoSummonService)
	local toads=require(S.GamakichiService)
	local village=require(R.Shared.Config.VillageLobby)
	local window,peak,finish=require(R.PerfWindow)(script)
	local function mark(name)
		window(name)
		remote:FireAllClients(name)
	end
	waitFor("village",function()
		local group=players:GetPlayers()
		if #group~=n then return false end
		for _,p in group do
			if not (ready[p] and p:GetAttribute("InVillage") and teams.IsSpawnReady(p)) then return false end
		end
		return true
	end)
	local roster=players:GetPlayers()
	mark("village")
	task.wait(6)
	mark("load")
	for i,p in roster do
		local pad=assert(village.Pads[mode..n.."_"..i])
		p.Character:PivotTo(CFrame.new(village.Origin+pad.Offset+Vector3.new(0,4,0)))
	end
	waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" and state:GetAttribute("DraftEnds") end)
	assert(teams.MatchMode()==mode and teams.ExpectedPlayers()==n)
	-- Keep a clone caster on each side in the Valley. Arena still stresses all casters.
	local lineup={"OrangeNinja","Madara","Kakashi","Sasuke","Itachi"}
	local seats,casters={},{}
	for _,p in roster do
		local pick="OrangeNinja"
		if mode=="SingleLane" then
			local team=assert(p:GetAttribute("TeamId"))
			seats[team]=(seats[team] or 0)+1
			if seats[team]>1 then
				local ok,reason=heroes.TrySelect(p,lineup[1])
				assert(not ok and reason=="Героя уже выбрал союзник")
			end
			pick=lineup[seats[team]]
		end
		assert(heroes.TrySelect(p,pick))
		if pick=="OrangeNinja" then table.insert(casters,p) end
	end
	waitFor("fight",function() return state:GetAttribute("Phase")=="InProgress" end)
	mark("spawn")
	for i,p in roster do
		if mode=="SingleLane" then assert(dev.Execute(p,"level 30")) end
		local a=math.pi*2*i/n
		p.Character:PivotTo(CFrame.new(math.cos(a)*17,37,math.sin(a)*17))
	end
	task.wait(1)
	local active=0
	for _,p in casters do
		local ok=ability.TryCast(p,50001,p.Character,"Gamakichi")
		if ok then active+=1 end
	end
	task.wait(2)
	local toadCount=0
	for _,p in roster do if toads.Get(p) then toadCount+=1 end end
	mark("fight")
	local accepted,top=0,0
	for _,p in casters do
		assert(dev.Execute(p,"refresh"))
		if ability.TryCast(p,50002,p.Character,"ShadowClones") then accepted+=1 end
	end
	local t=os.clock()
	repeat
		game:GetService("RunService").Heartbeat:Wait()
		top=math.max(top,summons.GetCount())
		peak(top)
	until os.clock()-t>=9 or state:GetAttribute("Phase")~="InProgress"
	if mode=="SingleLane" then require(S.BaseService).Get("Red").humanoid.Health=0 end
	waitFor("results",function() return state:GetAttribute("Phase")=="Finished" and state:FindFirstChild("Results") end)
	finish()
	remote:FireAllClients("done")
	waitFor("measurements",function()
		for _,p in roster do if not results[p] then return false end end
		return true
	end)
	local rows={}
	for _,p in roster do
		local stats=results[p]
		-- Some background Studio windows never render a frame during a phase.
		-- Keep those clients in the roster and report the missing sample.
		local f=stats.fight and H:JSONDecode(stats.fight)
		local v=stats.village and H:JSONDecode(stats.village)
		if f then
			table.insert(rows,{f.n,f.hz,f.p50,f.p95,f.p99,f.max,f.work95 or -1,f.mb,f.rx or -1,f.tx or -1,f.ping or -1,v and v.p95 or -1,stats.boot})
		else
			table.insert(rows,{0,stats.boot,v and v.p95 or -1})
		end
	end
	local function read(key) return H:JSONDecode(script:GetAttribute(key)) end
	local summary={mode=mode,n=n,clones=top,casts=accepted,toads=toadCount,requested=active,
		village=read("village"),load=read("load"),fight=read("fight"),spawn=read("spawn"),
		rows=rows,results=#state.Results:GetChildren(),reason=state:GetAttribute("FinishReason")}
	return H:JSONEncode(summary)
end
local ok,msg=xpcall(run,debug.traceback)
test:EndTest(if ok then msg else "FAIL "..msg)
