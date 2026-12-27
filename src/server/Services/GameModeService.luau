--!strict
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.GameModeConfig)
local Shared = game:GetService("ReplicatedStorage").Shared
local Map = require(Shared.Config.MapConfig)
local Towers = require(Shared.Config.TowerConfig)
local Valley = require(Shared.Game.ValleyPlan)
local Battlefields = require(Shared.Config.Battlefields)
local GameModeService = {}
-- The lobby can change freely. Commit the layout only once the round starts.
type TowerPositions = {[string]: {[string]: {{number}}}}
type Layout = {
	id: string, lanes: {string}, tiers: number,
	routes: {[string]: {Vector3}}, towers: TowerPositions,
}
local classic: Layout = {
	id = "Classic", lanes = Map.LaneOrder, tiers = #Towers.Tiers,
	routes = Map.Routes, towers = Towers.Positions :: TowerPositions,
}
-- Mid is the shared lane identifier used by waves and siege logic. Both
-- its waypoints and its tower positions come from the single-lane plan.
local route: {Vector3} = {}
for _, point in Valley.Route do table.insert(route, Vector3.new(point[1],4,point[2])) end
local single: Layout = {
	id = "SingleLane", lanes = {"Mid"}, tiers = 1,
	routes = {Mid = route},
	towers = {Blue = {Mid = {Valley.Towers.Blue}}, Red = {Mid = {Valley.Towers.Red}}},
}
local stadium: Layout = {id="Arena",lanes={},tiers=0,routes={},towers={}}
local layout: Layout = if Battlefields.DefaultMode == "SingleLane" then single else classic
function GameModeService.SetLayout(mode: string)
	if mode=="Arena" then layout=stadium;return end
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
