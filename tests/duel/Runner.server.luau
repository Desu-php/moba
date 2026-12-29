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
local replies: {[Player]: {ok: boolean, message: string}} = {}
driver.OnServerEvent:Connect(function(player: Player, kind: string, ok: boolean?, message: string?)
	if kind == "Ready" then ready[player] = true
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
local function enter(player: Player, mode: "SingleLane" | "Arena", side: number)
	local pad = Village.Pads[mode]
	body(player):PivotTo(CFrame.new(Village.Origin + pad.Offset + Vector3.new(side * pad.Radius * .35, 4, 0)))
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
		and lobby:GetAttribute("CountArena") == 0 and lobby:GetAttribute("CountSingleLane") == 0
		and not lobby:GetAttribute("EndsArena") and not lobby:GetAttribute("EndsSingleLane"))
	check("no hidden queue", rawget(Village.Pads, "Classic") == nil and lobby:GetAttribute("CountClassic") == nil)
	pick(b,"Sasuke",false)
	local outside = body(b):GetPivot()
	enter(a, "Arena", -1)
	waitFor(function() return lobby:GetAttribute("CountArena") == 1 end, 5, "First arena entry missing")
	check("arena needs two players", not lobby:GetAttribute("EndsArena") and not lobby:GetAttribute("Started"))
	enter(b, "Arena", 1)
	waitFor(function() return lobby:GetAttribute("CountArena") == 2 and lobby:GetAttribute("EndsArena") ~= nil end, 5, "Arena countdown missing")
	body(b):PivotTo(outside)
	waitFor(function() return lobby:GetAttribute("CountArena") == 1 and lobby:GetAttribute("EndsArena") == nil end, 5, "Leaving did not cancel countdown")
	check("leaving returns to waiting", not lobby:GetAttribute("Started") and state.phase == "WaitingForPlayers")
	enter(b, "SingleLane", 1)
	waitFor(function() return lobby:GetAttribute("CountSingleLane") == 1 end, 5, "Valley entry missing")
	check("queues are independent", lobby:GetAttribute("CountArena") == 1 and not lobby:GetAttribute("EndsArena"))
	local joinedAt = workspace:GetServerTimeNow()
	enter(a, "SingleLane", -1)
	waitFor(function() return lobby:GetAttribute("CountSingleLane") == 2 and lobby:GetAttribute("CountArena") == 0 end, 5, "Switching circles did not transfer membership")
	local deadline = lobby:GetAttribute("EndsSingleLane")
	check("valley starts a fresh countdown", typeof(deadline) == "number" and deadline >= joinedAt + Village.Countdown - Village.PollInterval
		and deadline <= workspace:GetServerTimeNow() + Village.Countdown and not lobby:GetAttribute("Started"))
	waitFor(function() return state.phase == "SelectingHeroes" end, Village.Countdown + 5, "Selection phase missing")
	check("draft respects deadline", typeof(deadline) == "number" and workspace:GetServerTimeNow() >= deadline and lobby:GetAttribute("Started") == true)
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
