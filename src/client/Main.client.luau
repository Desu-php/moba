--!strict

if workspace:GetAttribute("CombatOnlyTest") ~= true then
	local diagnostics=require(script.Parent.Controllers.ClientDiagnostics)
	task.spawn(diagnostics.start)
	task.spawn(function()
		local lobby=require(script.Parent.Controllers.HostLobbyController)
		lobby.observe=diagnostics.report
		lobby.Start()
	end)
	task.spawn(function()
		require(script.Parent.Controllers.TrainingGuide).observe=diagnostics.report
		require(script.Parent.Controllers.MatchResults).observe=diagnostics.report
	end)
	task.spawn(function() require(script.Parent.Controllers.QueueRunner).Start() end)
end

local CombatController = require(script.Parent.Controllers.CombatController)
local InputController = require(script.Parent.Controllers.InputController)

require(script.Parent.Controllers.CameraController).Start()
CombatController.Start()
require(script.Parent.Controllers.StunIndicatorController).Start()
InputController.Start()
require(script.Parent.Controllers.BasicAimController).Start()
require(script.Parent.Controllers.RosterCostume).Start()
require(script.Parent.Controllers.HeroAppearanceTransition).Start()
require(script.Parent.Controllers.MadaraMotion).Start()
if not (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("CombatOnlyTest") == true) then
	task.spawn(function() require(script.Parent.Controllers.EnemyVitalsController).Start() end)
	task.spawn(function() require(script.Parent.Controllers.FogOfWar).Start() end)
	task.spawn(function() require(script.Parent.Controllers.TacticalMap).Start() end)
	task.spawn(function() require(script.Parent.Controllers.LevelUpController).Start() end)
	task.spawn(function() require(script.Parent.Controllers.LastHitGoldController).Start() end)
	task.spawn(function() require(script.Parent.Controllers.DeveloperConsoleController).Start() end)
	task.spawn(function() require(script.Parent.Controllers.HeroSelectionController).Start() end)
 task.spawn(function() require(script.Parent.Controllers.SasukeVFXController).Start() end)
 require(script.Parent.Controllers.SurvivalHUDController).Start()
	require(script.Parent.Controllers.HeroHUDController).Start()
	require(script.Parent.Controllers.AbilityHUDController).Start()
	require(script.Parent.Controllers.TowerVFXController).Start()
	require(script.Parent.Controllers.MinionMotionController).Start()
	task.spawn(require(script.Parent.Controllers.ForestView))
	require(script.Parent.Controllers.KakashiHoundMotion).Start()
 require(script.Parent.Controllers.GamakichiVisualController).Start()
 require(script.Parent.Controllers.AodaVisualController).Start()
end
print("[Anime Battlegrounds] Client ready; left mouse button attacks")
