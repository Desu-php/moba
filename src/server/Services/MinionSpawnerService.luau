--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.MinionConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Mode = require(Shared.Config.GameModeConfig)
local AI = require(script.Parent.MinionAIService)
local Factory = require(script.Parent.MinionFactory)
local Teams = require(script.Parent.TeamService)
local Builder = require(script.Parent.MapBuilder)
local Structures = require(script.Parent.StructureService)
local Pacing = require(Shared.Game.MatchPacingRules)
local Spawner = {}
local map: Folder? = nil
local container: Folder? = nil
function Spawner.Start(arena: Folder)
	if container then return end
	map = arena
	local existing = workspace:FindFirstChild("NPCs")
	assert(not existing or existing:IsA("Folder"), "Workspace.NPCs must be a Folder")
	local root = (existing or Instance.new("Folder")) :: Folder; root.Name = "NPCs"; root.Parent = workspace
	local owned = root:FindFirstChild("SurvivalMinions")
	assert(not owned, "SurvivalMinions container already exists")
	local created = Instance.new("Folder"); created.Name = "SurvivalMinions"; created.Parent = root; container = created
end
function Spawner.Spawn(teamId: string, lane: string, kind: string, slot: number): Model?
	local arena, parent = map, container
	if not arena or not parent or not Teams.IsActive(teamId) then return nil end
	local state = Teams.GetState(); if not state or state.phase ~= "InProgress" then return nil end
	local elapsed = Pacing.elapsed(state.phase, state.startedAt, workspace:GetServerTimeNow())
	if AI.GetCount() >= Config.activeLimit(elapsed) then return nil end
	local types: { [string]: Config.Stats } = Config.Types
	local template = types[kind]; assert(template, "Unknown minion type")
	local breached = false
	for _, enemy in Teams.GetActiveTeams() do
		if enemy ~= teamId and Structures.LaneRemaining(enemy, lane) == 0 then breached = true end
	end
	local health, damage = Pacing.minionMultipliers(elapsed, breached)
	local stats = table.clone(template)
	stats.MaxHealth *= health; stats.Damage *= damage
	local settings = MapConfig.Teams :: { [string]: { Base: Vector3, Hero: Vector3, Reverse: boolean } }
	local layout = settings[teamId]; assert(layout, "Missing route direction")
	local route = Builder.Route(arena, lane, layout.Reverse)
	local points = arena:FindFirstChild("SpawnPoints"); assert(points)
	local teamPoints = points:FindFirstChild(teamId); assert(teamPoints)
	local marker = teamPoints:FindFirstChild(lane)
	assert(marker and marker:IsA("BasePart"), "Minion spawn missing")
	local color = Color3.new(1, 1, 1)
	for _, definition in Mode.Teams do if definition.Id == teamId then color = definition.Color end end
	local direction=(route[2]-route[1])*Vector3.new(1,0,1)
	local lateral=Vector3.new(-direction.Z,0,direction.X).Unit
	local offset=((slot-1)%3-1)*Config.SpawnSpacing
	local position = marker.Position + lateral*offset - direction.Unit*math.floor((slot-1)/3)*Config.SpawnSpacing
	local model = Factory.Create(kind, teamId, color, position, stats); model.Parent = parent
	model:SetAttribute("LaneOffset",offset)
	model:SetAttribute("EmpoweredLane", breached)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if breached and humanoid then humanoid.DisplayName = teamId .. " Elite " .. kind end
	AI.Register(model, teamId, kind, lane, route, stats)
	return model
end
function Spawner.Wave(number: number)
	local ids = Teams.GetActiveTeams()
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" then return end
	local elapsed = Pacing.elapsed(state.phase, state.startedAt, workspace:GetServerTimeNow())
	-- Rotate team ordering when the shared cap leaves only a partial wave.
	local cap = Config.activeLimit(elapsed)
	for slot, kind in Config.waveAt(elapsed) do
		for laneIndex = 1, #MapConfig.LaneOrder do
			local lane = MapConfig.LaneOrder[(laneIndex + number - 2) % #MapConfig.LaneOrder + 1]
			for offset = 1, #ids do
				if AI.GetCount() >= cap then return end
				local index = ((offset + number - 2) % #ids) + 1
				Spawner.Spawn(ids[index], lane, kind, slot)
			end
		end
	end
end
return Spawner
