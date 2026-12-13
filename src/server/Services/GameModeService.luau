--!strict
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.GameModeConfig)
local Shared = game:GetService("ReplicatedStorage").Shared
local Map = require(Shared.Config.MapConfig)
local Towers = require(Shared.Config.TowerConfig)
local GameModeService = {}
-- The lobby can change freely. Commit the layout only once the round starts.
local classic = { lanes = Map.LaneOrder, tiers = #Towers.Tiers, jungle = true }
local single = { lanes = {"Mid"}, tiers = 1, jungle = false }
local layout = classic
function GameModeService.SetLayout(mode: string)
	assert(mode == "Classic" or mode == "SingleLane")
	layout = if mode == "SingleLane" then single else classic
end
function GameModeService.Layout()
	return layout
end
function GameModeService.TeamCapacity(): number
	local override = workspace:GetAttribute("TestTeamCapacity")
	if game:GetService("RunService"):IsStudio() and typeof(override) == "number" then return math.clamp(math.floor(override), 1, 5) end
	return Config.TeamCapacity
end
function GameModeService.RequiresHeroSelection(): boolean
	return not (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("SkipHeroSelection") == true)
end
function GameModeService.MinimumPerTeam(): number
	if game:GetService("RunService"):IsStudio() then
		return math.clamp(Config.StudioMinimumPerTeam, 1, Config.TeamCapacity)
	end
	return Config.TeamCapacity
end
function GameModeService.MinimumPlayers(): number
	if GameModeService.RequiresHeroSelection() or GameModeService.IsSoloTest() then return 1 end
	return #Config.Teams * GameModeService.MinimumPerTeam()
end
function GameModeService.IsSoloTest(): boolean
	return game:GetService("RunService"):IsStudio() and (Config.DebugSoloMode or workspace:GetAttribute("DeveloperSoloMode")==true)
end
function GameModeService.TeamIds(): { string }
	local ids = {}; for _, team in Config.Teams do table.insert(ids, team.Id) end; return ids
end
return GameModeService
