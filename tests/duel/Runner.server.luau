--!strict
-- Start this fixture using Studio Server & Clients with exactly two clients.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Match = require(services.MatchService)
local Teams = require(services.TeamService)
local Heroes = require(services.HeroService)
local Village = require(RS.Shared.Config.VillageLobby)
local driver = Instance.new("RemoteEvent"); driver.Name = "DuelDriver"; driver.Parent = RS
local ready: {[Player]: boolean} = {}
local left: {[Player]: boolean} = {}
local replies: {[Player]: {ok: boolean, message: string}} = {}
driver.OnServerEvent:Connect(function(player: Player, kind: string, ok: boolean?, message: string?)
	if kind == "Ready" then ready[player] = true
	elseif kind == "LeftQueue" then left[player] = true
	elseif kind == "SelectionResult" then replies[player] = {ok = ok == true, message = message or ""} end
end)
local checks = 0
local function check(name: string, value: boolean)
	assert(value, name); checks += 1; print("PASS DuelRuntime: " .. name)
end
local function waitFor(predicate: () -> boolean, timeout: number, message: string)
	local untilTime = os.clock()+timeout
	repeat if predicate() then return end; task.wait(.05) until os.clock() >= untilTime
	error(message)
end
local function pick(player: Player, id: string, accepted: boolean)
	replies[player] = nil; driver:FireClient(player, id)
	waitFor(function() return replies[player] ~= nil end,10,"Remote selection response missing")
	check("remote pick " .. id .. " accepted=" .. tostring(accepted), replies[player].ok == accepted)
end
local function root(player: Player): BasePart
	local model = player.Character; assert(model)
	local part = model:FindFirstChild("HumanoidRootPart"); assert(part and part:IsA("BasePart")); return part
end
local function body(player: Player): Model
	local model = player.Character; assert(model); return model
end
local function inVillage(player: Player): boolean
	local model = player.Character
	if not model or not player:GetAttribute("InVillage") then return false end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local part = model:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Health > 0 and humanoid.WalkSpeed > 0
		and part ~= nil and part:IsA("BasePart") and not part.Anchored and model:GetAttribute("CombatDisabled") == true
end
local function enter(player: Player, id: string, side: number)
	local pad = assert(Village.Pads[id])
	body(player):PivotTo(CFrame.new(Village.Origin + pad.Offset + Vector3.new(side * pad.Radius * .35, 4, 0)))
end
local function searching(player: Player, mode: string, size: number, count: number): boolean
	return player:GetAttribute("QueueStatus") == "Searching" and player:GetAttribute("QueueMode") == mode
		and player:GetAttribute("QueueSize") == size and player:GetAttribute("QueueCount") == count
		and root(player).Anchored and player:GetAttribute("QueueTraining") == false
end
local function leave(player: Player)
	left[player] = nil
	driver:FireClient(player,"LeaveQueue")
	waitFor(function() return left[player] == true and inVillage(player) end,15,"Queue exit did not restore the village")
	local spawn = assert(player.RespawnLocation)
	local delta = root(player).Position - spawn.Position
	check("Leave restores movement outside all circles", not player:GetAttribute("QueueStatus") and not player:GetAttribute("QueueMode")
		and not player:GetAttribute("QueueSize") and not player:GetAttribute("QueueCount") and delta.X^2+delta.Z^2 < 4)
end
local ok, failure = xpcall(function()
	waitFor(function()
		local players = Players:GetPlayers()
		return #players == 2 and ready[players[1]] == true and ready[players[2]] == true and Match.GetState() ~= nil
	end,120,"Use Server & Clients with two clients")
	local state = Match.GetState(); assert(state)
	local players = Players:GetPlayers(); local a,b = players[1],players[2]
	local lobby = RS:WaitForChild("SurvivalState"):WaitForChild("HostLobby")
	waitFor(function() return inVillage(a) and inVillage(b) end, 30, "Village avatars cannot move or combat is enabled")
	task.wait(2 * Village.PollInterval)
	check("both spawned outside the queues", state.phase == "WaitingForPlayers" and not lobby:GetAttribute("Started")
		and not a:GetAttribute("QueueStatus") and not b:GetAttribute("QueueStatus"))
	local total = 0
	for _,pad in Village.Pads do
		assert(pad.Mode == "SingleLane" or pad.Mode == "Arena","Hidden mode has a physical queue")
		total += 1
	end
	check("nine public formats and two training circles", total == 11 and Village.Pads.SingleLaneTraining.Training
		and Village.Pads.ArenaTraining.Training and not lobby:FindFirstChild("Solo"))
	pick(b,"Sasuke",false)
	enter(a,"Arena4",-1)
	enter(b,"Arena2",1)
	waitFor(function() return searching(a,"Arena",4,1) and searching(b,"Arena",2,1) end,5,"Queue sizes mixed")
	check("different sizes cannot launch a shared arena", not lobby:GetAttribute("Started"))
	leave(b)
	enter(b,"Arena4",1)
	waitFor(function() return searching(a,"Arena",4,2) and searching(b,"Arena",4,2) end,5,"Shared pool count missing")
	check("two cannot start four-player arena", not lobby:GetAttribute("Started") and state.phase == "WaitingForPlayers")
	leave(b)
	waitFor(function() return searching(a,"Arena",4,1) end,5,"Leave retained a stale ticket")
	enter(b,"SingleLane4",1)
	waitFor(function() return searching(a,"Arena",4,1) and searching(b,"SingleLane",4,1) end,5,"Equal sizes mixed across modes")
	check("modes are independent", not lobby:GetAttribute("Started"))
	leave(a)
	leave(b)
	enter(b,"SingleLane2",1)
	waitFor(function() return searching(b,"SingleLane",2,1) end,5,"Valley entry missing")
	check("a solo player cannot start public 1v1", not lobby:GetAttribute("Started") and inVillage(a))
	enter(a,"SingleLane2",-1)
	waitFor(function() return state.phase == "SelectingHeroes" end,10,"Selection phase missing")
	check("full 1v1 leaves the queues", Teams.ExpectedPlayers() == 2 and lobby:GetAttribute("Started") == true
		and not a:GetAttribute("QueueStatus") and not b:GetAttribute("QueueStatus"))
	check("battlefield locked at start", lobby:GetAttribute("Mode") == "SingleLane" and Teams.MatchMode() == "SingleLane")
	check("both left the village", not a:GetAttribute("InVillage") and not b:GetAttribute("InVillage"))
	check("opposite sides", a:GetAttribute("TeamId") ~= b:GetAttribute("TeamId") and Teams.IsParticipant(a) and Teams.IsParticipant(b))
	check("one participant per side", state.teams.Blue.count == 1 and state.teams.Red.count == 1)
	task.wait(6)
	check("unconfirmed lobby never auto-starts", state.phase == "SelectingHeroes" and state.startedAt == 0 and state.wave == 0)
	pick(a,"UnknownHero",false); task.wait(.6)
	pick(a,"OrangeNinja",true)
	waitFor(function() return Teams.IsSpawnReady(a) end,20,"First selected hero not loaded")
	check("first choice waits for second", state.phase == "SelectingHeroes" and not Heroes.AllReady())
	check("lobby movement frozen", root(a).Anchored and body(a):GetAttribute("CombatDisabled") == true)
	task.wait(.6); pick(a,"Sasuke",false)
	pick(b,"Sasuke",true)
	waitFor(function() return state.phase == "Preparing" end,30,"Both picks did not trigger countdown")
	local remaining = state.preparationEnds-workspace:GetServerTimeNow()
	check("five second countdown", remaining > 4 and remaining <= 5)
	check("countdown keeps both heroes at base", root(a).Anchored and root(b).Anchored)
	check("chosen models match", body(a):GetAttribute("HeroId") == "OrangeNinja" and body(b):GetAttribute("HeroId") == "Sasuke")
	waitFor(function() return state.phase == "InProgress" end,10,"Match did not start")
	check("valley built", workspace:WaitForChild("Map"):GetAttribute("BattlefieldMode") == "SingleLane")
	check("start releases both heroes", not root(a).Anchored and not root(b).Anchored)
	check("start enables combat", body(a):GetAttribute("CombatDisabled") == false and body(b):GetAttribute("CombatDisabled") == false)
	pick(b,"OrangeNinja",false)
	local before = b.Character; assert(before)
	local humanoid = before:FindFirstChildOfClass("Humanoid"); assert(humanoid); humanoid.Health = 0
	waitFor(function() return b.Character ~= before and Teams.IsSpawnReady(b) end,35,"Death respawn failed")
	check("respawn preserves chosen hero", body(b):GetAttribute("HeroId") == "Sasuke" and b:GetAttribute("HeroChosenRound") == state.roundId)
	check("respawn does not reopen lobby or freeze hero", state.phase == "InProgress" and not root(b).Anchored)
	workspace:SetAttribute("DuelQAResult", "PASS " .. checks)
	print("[DuelQA] PASS " .. checks)
	return "passed"
end,function(message: any): string return debug.traceback(tostring(message),2) end)
if not ok then workspace:SetAttribute("DuelQAResult", "FAIL " .. tostring(failure)) end
local tests = game:GetService("StudioTestService")
if tests:GetTestArgs() == "VillageQA" then tests:EndTest(workspace:GetAttribute("DuelQAResult")) end
if not ok then error(failure) end
