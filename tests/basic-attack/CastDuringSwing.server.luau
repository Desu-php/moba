-- Solo Studio Play only. Start a match, then run in ServerScriptService.
assert(game:GetService("RunService"):IsStudio() and workspace:GetAttribute("DeveloperSoloMode"))
local S = game.ServerScriptService.Server.Services
local Combat = require(S.CombatService)
local Ability = require(S.AbilityService)
local Fighters = require(S.FighterStateService)
local Teams = require(S.TeamService)
local Progress = require(S.HeroProgressionService)
local Dev = require(S.DeveloperCommandService)
local p = game.Players:GetPlayers()[1]
assert(#game.Players:GetPlayers() == 1 and Teams.GetState().phase == "InProgress")
local cases = {
	{"Sasuke", "KirinPrepare"},
	{"Kakashi", "KakashiMangekyo"},
	{"Obito", "ObitoFire", true},
	{"Madara", "DragonFlames", true},
	{"Itachi", "ItachiFire", true},
	{"Nagato", "ShinraTensei"},
	{"Guy", "GuyNunchaku"},
	{"Neji", "NejiEye"},
	{"Zabuza", "ZabuzaMist"},
	{"OrangeNinja", "Rasengan"},
	{"OrangeNinja", "KCM"},
}
local results = {}
local passed = 0
local function test(i, case, target)
	local hero, ability, aimed = table.unpack(case)
	p:SetAttribute("HeroId", hero)
	Progress.Publish(p)
	Teams.RequestHeroSpawn(p)
	local timeout = os.clock() + 12
	repeat task.wait(.1) until Teams.IsSpawnReady(p) or os.clock() > timeout
	assert(Teams.IsSpawnReady(p), "respawn")
	task.wait(.45)
	assert(Dev.Execute(p, "level 30"))
	assert(Dev.Execute(p, "refresh"))
	local m = p.Character
	assert(m:GetAttribute("HeroId") == hero)
	local f = Fighters.GetOrCreate(m)
	local body = Instance.new("Part")
	body.Name = "HumanoidRootPart"
	body.Anchored = true
	body.CanCollide = false
	body.Position = f.root.Position + Vector3.new(0, 0, -3.5)
	body.Parent = target
	local hp = Instance.new("Humanoid")
	hp.MaxHealth = 10000
	hp.Health = hp.MaxHealth
	hp.Parent = target
	target.PrimaryPart = body
	target:SetAttribute("EntityKind", "Minion")
	target:SetAttribute("RoundId", m:GetAttribute("RoundId"))
	target:SetAttribute("TeamId", if m:GetAttribute("TeamId") == "Blue" then "Red" else "Blue")
	target.Parent = workspace
	Fighters.GetOrCreate(target)
	local start = Combat.TryAttack(p, 4000100 + i, m, Vector3.new(0, 0, -1), "Auto", target)
	assert(start == "Started" and f.swingTarget == target, "autoattack " .. start)
	local nextM1 = f.logic.nextAttackAt
	assert(f.logic.mode == "Attacking" and workspace:GetServerTimeNow() < f.logic.active.hitAt, "missed windup")
	local requestId = 4000100 + i
	local ok, reason
	if aimed then
		local root = m.HumanoidRootPart
		ok, reason = Ability.TryCast(p, requestId, m, ability, root.Position + root.CFrame.LookVector * 12)
	else
		ok, reason = Ability.TryCast(p, requestId, m, ability)
	end
	assert(ok, ability .. " " .. reason)
	assert(f.logic.nextAttackAt == nextM1, "M1 reset")
end
for i, case in cases do
	local target = Instance.new("Model")
	local ok, why = pcall(test, i, case, target)
	target:Destroy()
	if ok then passed += 1 end
	table.insert(results, case[1] .. " " .. case[2] .. " " .. (if ok then "PASS" else tostring(why)))
	workspace:SetAttribute("SwingCastResults", table.concat(results, "\n"))
	task.wait(.65)
end
assert(passed == #cases, table.concat(results, "\n"))
print("PASS casting during autoattacks", passed)
