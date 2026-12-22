-- Install in ServerScriptService in an isolated Studio copy before Play.
-- Start a solo valley match. Stand in for a 2v2 roster only at the eligibility
-- check. Exercise the actual startup, clock, spawn, death and reward handlers.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
local shared = game.ReplicatedStorage:WaitForChild("Shared")
local rules = require(shared.Game.JungleRules)
local eligible = rules.valleyBoss
assert(not eligible(1,1) and not eligible(1,5) and eligible(2,2) and eligible(5,5))
rules.valleyBoss = function()
	rules.valleyBoss = eligible
	return eligible(2,2)
end
local replicated = game.ReplicatedStorage:WaitForChild("SurvivalState")
repeat task.wait(.15) until replicated:GetAttribute("Phase")=="InProgress"
assert(workspace.Map:GetAttribute("ValleyBossEnabled") and rules.valleyBoss==eligible)
local services = game.ServerScriptService.Server.Services
local state = require(services.MatchService).GetState()
local camps = require(services.JungleService).GetAll()
local boss = assert(camps[5])
task.wait(.6)
assert(boss.kind=="CaveSerpent" and boss.logic.mode=="Dead" and not boss.model)
assert(math.abs(boss.marker:GetAttribute("SpawnAt") - state.startedAt - 360)<.01)
local now = workspace:GetServerTimeNow()
state.startedAt = now - 359
boss.logic.respawnAt = now + 1
task.wait(.4)
assert(not boss.model)
task.wait(1.2)
assert(boss.model and #boss.members==1 and boss.members[1].hp.MaxHealth==3200)
local player = game.Players:GetPlayers()[1]
local hero = player.Character
local root = hero.HumanoidRootPart
root.Anchored = true
root.CFrame = CFrame.new(boss.home+Vector3.new(0,0,-8))
task.wait(.7)
assert(boss.logic.mode=="Idle")
print("PASS Valley boss: team slot, six-minute spawn, idle")
task.wait(2)
assert(require(services.DamageService).Apply(hero,boss.members[1].hp,50000)>0)
task.wait(1.7)
local t = workspace:GetServerTimeNow()
assert(math.abs(boss.marker:GetAttribute("SpawnAt")-t-240)<3)
assert(math.abs(workspace:GetAttribute("Renewal"..player:GetAttribute("TeamId"))-t-45)<3)
root.Anchored = false
print("PASS Valley boss: renewal and respawn timer")
