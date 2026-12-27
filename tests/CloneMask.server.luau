-- Studio-only two-client fixture. One fresh match per mode.
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() then return end
local mode = test:GetTestArgs()
if not table.find({"Arena","SingleLane","Classic"},mode) then return end
local function waitFor(label,check)
	local stop = os.clock()+30
	repeat
		if check() then return end
		task.wait(.1)
	until os.clock()>stop
	error("timeout "..label)
end
local function run()
	local state = game.ReplicatedStorage:WaitForChild("SurvivalState")
	local s = game.ServerScriptService.Server.Services
	local teams, heroes = require(s.TeamService), require(s.HeroService)
	local pool = require(s.NarutoAbilityService)
	local ack = Instance.new("RemoteEvent")
	ack.Name = "CloneMaskQA"
	ack.Parent = state
	waitFor("players",function() return teams.Count()>=2 end)
	local a,b = table.unpack(game.Players:GetPlayers())
	local stage = 0
	ack.OnServerEvent:Connect(function(sender,value)
		if sender==b then stage=value end
	end)
	local host = teams.Host()
	assert(teams.SetLobbyMode(host,mode) and teams.StartLobby(host))
	waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
	assert(heroes.TrySelect(a,"OrangeNinja"))
	assert(heroes.TrySelect(b,"Itachi"))
	waitFor("battle",function() return state:GetAttribute("Phase")=="InProgress" end)
	assert(teams.IsEnemy(a.Character,b.Character))
	task.wait(2.3)
	a.Character:PivotTo(CFrame.new(0,37,0))
	b.Character:PivotTo(CFrame.new(12,37,0))
	ack:SetAttribute("Mode",mode)
	ack:SetAttribute("Owner",a.UserId)
	ack:SetAttribute("Viewer",b.UserId)
	waitFor("enemy lock",function() return stage==1 end)
	assert(pool.TryCast(a,"ShadowClones",1,workspace:GetServerTimeNow(),nil))
	waitFor("lost lock, matching plates, selectable copies and map",function() return stage==2 end)
	if mode=="Arena" then
		local copy = assert(workspace.HeroSummons:FindFirstChild("ShadowClone"))
		local now = workspace:GetServerTimeNow()
		local before = pool.Get(b).pool.mana
		assert(require(s.ItachiAbilityService).TryCast(b,"ItachiTsuki",now,copy))
		assert(b.Character:GetAttribute("Ready_ItachiTsuki")>now and pool.Get(b).pool.mana<before,"cost and cooldown")
		assert(copy:GetAttribute("SoulHeld") and not a.Character:GetAttribute("SoulHeld"),"wrong victim")
	end
	return "PASS "..mode.." clone lock, selection, plates, Byakugan and Kamui filters, "..(if mode=="Arena" then "Tsukuyomi cost + isolated hold" else "map pins")
end
local ok,result=pcall(run)
test:EndTest(if ok then result else "FAIL "..tostring(result))
