--!strict

-- Keep connection order while the map and combat modules load.
local Players = game:GetService("Players")
local arrivals = Players:GetPlayers()
local joined = Players.PlayerAdded:Connect(function(player) table.insert(arrivals, player) end)
local CombatService = require(script.Parent.Services.CombatService)
local combatOnly = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("CombatOnlyTest") == true
if not combatOnly then
	require(script.Parent.Services.AccountService).start()
	require(script.Parent.Services.HeroService).Start()
	require(script.Parent.Services.MatchService).Start(arrivals)
end
joined:Disconnect()
table.clear(arrivals)
CombatService.Start()
if not combatOnly then require(script.Parent.Services.AbilityService).Start() end
if not combatOnly and game:GetService("RunService"):IsStudio() then require(script.Parent.Services.DeveloperCommandService).Start() end
print("[Anime Battlegrounds] Server ready")
