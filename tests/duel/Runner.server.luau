--!strict
-- Start this fixture using Studio Server & Clients with exactly two clients.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Match = require(services.MatchService)
local Teams = require(services.TeamService)
local Heroes = require(services.HeroService)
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
local ok, failure = xpcall(function()
	waitFor(function()
		local players = Players:GetPlayers()
		return #players == 2 and ready[players[1]] == true and ready[players[2]] == true and Match.GetState() ~= nil
	end,120,"Use Server & Clients with two clients")
	local state = Match.GetState(); assert(state)
	local players = Players:GetPlayers(); local a,b = players[1],players[2]
	local lobby = RS:WaitForChild("SurvivalState"):WaitForChild("HostLobby")
	if a.UserId ~= lobby:GetAttribute("Host") then a,b = b,a end
	check("host is assigned to first Blue seat", lobby:GetAttribute("Slot1") == a.UserId)
	check("default valley replicated", lobby:GetAttribute("Mode") == "SingleLane" and Teams.MatchMode() == "SingleLane")
	check("guest cannot pick a different battlefield", not Teams.SetLobbyMode(b, "Classic"))
	check("host can pick three lanes", Teams.SetLobbyMode(a, "Classic") and lobby:GetAttribute("Mode") == "Classic")
	check("host can return to valley", Teams.SetLobbyMode(a, "SingleLane") and lobby:GetAttribute("Mode") == "SingleLane")
	driver:FireClient(b,"Start")
	driver:FireClient(b,"Close",2)
	task.wait(1)
	check("guest cannot launch or close seats", state.phase=="WaitingForPlayers" and lobby:GetAttribute("Slot2")==nil)
	pick(b,"Sasuke",false)
	driver:FireClient(a,"Close",2)
	waitFor(function() return lobby:GetAttribute("Slot2")==false end,5,"Host failed to close empty slot")
	driver:FireClient(a,"Open",2)
	waitFor(function() return lobby:GetAttribute("Slot2")==nil end,5,"Host failed to reopen empty slot")
	driver:FireClient(a,"Start")
	waitFor(function() return state.phase == "SelectingHeroes" end,10,"Selection phase missing")
	check("battlefield locked at start", not Teams.SetLobbyMode(a, "Classic") and Teams.MatchMode() == "SingleLane")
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
if not ok then workspace:SetAttribute("DuelQAResult", "FAIL " .. tostring(failure)); error(failure) end
