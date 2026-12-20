--!nocheck
-- Isolated Studio fixture. Fast-forward the server match clock, never the production timer.
assert(game:GetService("RunService"):IsStudio())
local S = game.ServerScriptService.Server.Services
local Shared = game.ReplicatedStorage.Shared
local Match = require(S.MatchService)
local Structures = require(S.StructureService)
local Damage = require(S.DamageService)
local AI = require(S.MinionAIService)
local Spawner = require(S.MinionSpawnerService)
local Pacing = require(Shared.Game.MatchPacingRules)
local Minions = require(Shared.Config.MinionConfig)
local count = 0
local function check(name, ok) assert(ok, name); count += 1; print("[MatchPacingQA] PASS: " .. name) end
local function waitFor(predicate, seconds, message)
	local deadline = os.clock() + seconds
	repeat if predicate() then return end; task.wait(.03) until os.clock() >= deadline
	error(message)
end
local ok, err = xpcall(function()
	waitFor(function() return Match.GetState() and Match.GetState().phase == "InProgress" and #game.Players:GetPlayers() == 1 end, 40, "Start solo Play")
	local player = game.Players:GetPlayers()[1]
	waitFor(function() return player.Character and player.Character:FindFirstChildOfClass("Humanoid") end, 10, "Hero missing")
	local character = player.Character
	for _, child in character:GetChildren() do if child:IsA("ForceField") then child:Destroy() end end
	local state = Match.GetState()
	local own = character:GetAttribute("TeamId")
	local enemy = if own == "Blue" then "Red" else "Blue"
	local core = require(S.BaseService).Get(enemy)
	require(S.JungleService).Stop(); AI.Reset(); AI.SetRunning(false)
	state.nextWaveAt = workspace:GetServerTimeNow() + 10000
	local towerConfig = require(Shared.Config.TowerConfig)
	towerConfig.Range = 0; require(S.TowerService).CancelAll()
	state.startedAt = workspace:GetServerTimeNow() - 1501
	check("protected core rejects overtime damage", Damage.Apply(character, core.humanoid, 100) == 0)
	local outer = workspace.Map.Towers[enemy .. "_Mid"]
	check("overtime does not bypass unsupported siege protection", Damage.Apply(character, outer.Humanoid, 10) == 10 * towerConfig.UnsupportedDamage)
	local enemyUnit = Spawner.Spawn(enemy, "Mid", "Melee", 1)
	check("siege does not multiply damage to units", Damage.Apply(character, enemyUnit.Humanoid, 10) == 10)
	local enemyDamage = Pacing.minionDamageMultiplier(1501, false)
	check("late minion keeps melee health and scales AI damage", enemyUnit.Humanoid.MaxHealth == 360 and math.abs(AI.GetAll()[enemyUnit].stats.Damage - 8 * enemyDamage) < .001)
	for tier = 1, 3 do
		local tower = workspace.Map.Towers[enemy .. "_Mid" .. (if tier == 1 then "" else "_T" .. tier)]
		check("lane tower accepts ordered lethal hit", Damage.Apply(character, tower.Humanoid, 10000) > 0)
		check("core shield follows complete lane", Structures.CanReceive(core.model) == (tier == 3))
	end
	Match.Publish()
	check("six side towers do not protect core", Structures.Remaining(enemy) == 6 and not game.ReplicatedStorage.SurvivalState[enemy]:GetAttribute("BaseProtected") and not core.model:GetAttribute("ProtectedByTowers"))
	local elite = Spawner.Spawn(own, "Mid", "Melee", 2)
	local normal = Spawner.Spawn(own, "Top", "Melee", 2)
	check("breached lane keeps normal melee HP", elite:GetAttribute("EmpoweredLane") and not normal:GetAttribute("EmpoweredLane") and elite.Humanoid.MaxHealth == 360 and normal.Humanoid.MaxHealth == 360)
	check("breach increases attack damage only", math.abs(AI.GetAll()[elite].stats.Damage / AI.GetAll()[normal].stats.Damage - 1.5) < .001)
	check("spawns never mutate shared stat template", Minions.Types.Melee.MaxHealth == 360 and Minions.Types.Melee.Damage == 8)
	check("exposed core takes siege damage", Damage.Apply(character, core.humanoid, 10) == 20)
	local now = workspace:GetServerTimeNow()
	character.Humanoid.Health = 0
	waitFor(function() return typeof(player:GetAttribute("RespawnAt")) == "number" end, 2, "No respawn deadline")
	local delay = player:GetAttribute("RespawnAt") - now
	check("late death schedules a 31 second push window", delay >= 31 and delay < 33)
	check("minions can end match through one cleared lane", Damage.Apply(elite, core.humanoid, 10000) > 0)
	waitFor(function() return state.phase == "Finished" end, 2, "No winner")
	check("correct winner and cleared respawn timer", state.winner == own and player:GetAttribute("RespawnAt") == nil)
	check("finished match rejects spawns", Spawner.Spawn(own, "Mid", "Melee", 1) == nil)
	check("finished match rejects damage", Damage.Apply(elite, normal.Humanoid, 10) == 0)
	workspace:SetAttribute("MatchPacingStatus", "PASS")
	print("[MatchPacingQA] ALL PASS: " .. count)
end, debug.traceback)
if not ok then workspace:SetAttribute("MatchPacingStatus", "FAIL"); warn("[MatchPacingQA] " .. err) end
