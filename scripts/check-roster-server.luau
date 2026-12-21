-- Studio solo Play, server. Run with an R15 hero present, then run
-- check-roster-client.luau on the client. Probes disappear on Stop.
assert(game:GetService("RunService"):IsStudio())
local rig = require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local dresser = require(game.ServerScriptService.Server.Services.HeroAppearanceService)
local origin = assert(game.Players:GetPlayers()[1].Character)
local prior = workspace:FindFirstChild("R15Review")
if prior then prior:Destroy() end
local scene = Instance.new("Folder")
scene.Name = "R15Review"
local anchor = origin:GetPivot().Position + Vector3.new(0,68,0)
scene:SetAttribute("Origin",anchor)
local poses = {"OrangeNinja","Sasuke","Nagato","Obito","Guy","Neji","Itachi","Zabuza","Sage","KCM","Rikudo","Madara"}
for i, key in poses do
	local actor = Instance.new("Model")
	actor.Name = key
	rig.copyBody(origin,actor)
	local hero = if i >= 9 and i <= 11 then "OrangeNinja" else key
	actor:SetAttribute("HeroId",hero)
	actor:SetAttribute("EntityKind","Cosmetic")
	actor:SetAttribute("SagePhase",if key == "Sage" then "Active" else "")
	actor:SetAttribute("KcmActive",key == "KCM" or key == "Rikudo")
	actor:SetAttribute("KcmRank",if key == "Rikudo" then 3 else 1)
	dresser.Dress(actor)
	local outfit = actor.HeroAppearance
	dresser.Dress(actor)
	assert(outfit == actor.HeroAppearance and #rig.Collect(actor) == 15,key)
	assert(#outfit:GetChildren()==0 and actor.Head.Transparency == 0,key)
	rig.cosmetic(actor)
	local hp = Instance.new("Humanoid")
	hp.RigType = Enum.HumanoidRigType.R15
	hp.RequiresNeck = false
	hp.EvaluateStateMachine = false
	hp.AutomaticScalingEnabled = false
	hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hp.Parent = actor
	local delta = Vector3.new((1.5-(i-1)%4)*6,3.5-math.floor((i-1)/4)*7.1,0)
	actor:PivotTo(CFrame.new(anchor+delta))
	actor.Parent = scene
end
scene.Parent = workspace
return "PASS R15 server templates: "..#scene:GetChildren()
