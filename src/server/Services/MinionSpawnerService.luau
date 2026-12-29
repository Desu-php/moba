--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.MinionConfig)
local GameMode = require(script.Parent.GameModeService)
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
local routes: {[string]: {Vector3}} = {}
type Wave = {
	number: number, roundId: number, at: number, elapsed: number, lanes: {string},
	ids: {string}, kinds: {string}, slot: number, breached: {[string]: boolean},
}
local pending: Wave? = nil
function Spawner.Reset()
	pending = nil
	table.clear(routes)
	AI.Reset()
end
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
local function spawn(teamId: string, lane: string, kind: string, slot: number, wave: Wave?): Model?
	local arena, parent = map, container
	if not arena or not parent or not Teams.IsActive(teamId) then return nil end
	local state = Teams.GetState(); if not state or state.phase ~= "InProgress" then return nil end
	local elapsed = if wave then wave.elapsed else Pacing.elapsed(state.phase, state.startedAt, workspace:GetServerTimeNow())
	if not wave and (pending or not table.find(GameMode.Layout().lanes, lane) or AI.GetCount() >= Config.MaxActiveNPCs) then return nil end
	local types: { [string]: Config.Stats } = Config.Types
	local template = types[kind]; assert(template, "Unknown minion type")
	local key = teamId .. ":" .. lane
	local breached = wave ~= nil and wave.breached[key] == true
	if not wave then
		for _, enemy in Teams.GetActiveTeams() do
			if enemy ~= teamId and Structures.LaneRemaining(enemy, lane) == 0 then breached = true end
		end
	end
	local stats = table.clone(template)
	stats.Damage *= Pacing.minionDamageMultiplier(elapsed, breached)
	local settings = MapConfig.Teams :: { [string]: { Base: Vector3, Hero: Vector3, Reverse: boolean } }
	local layout = settings[teamId]; assert(layout, "Missing route direction")
	local route = routes[key]
	if not route then
		route = table.freeze(Builder.Route(arena, lane, layout.Reverse))
		routes[key] = route
	end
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
	local model = Factory.Create(kind, teamId, color, position, stats)
	model:SetAttribute("WaveElapsed", elapsed)
	model:SetAttribute("LaneOffset",offset)
	model:SetAttribute("EmpoweredLane", breached)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if breached and humanoid then humanoid.DisplayName = teamId .. " Elite " .. kind end
	model.Parent = parent
	AI.Register(model, teamId, kind, lane, route, stats, if wave then wave.at else nil)
	return model
end
function Spawner.Spawn(teamId: string, lane: string, kind: string, slot: number): Model?
	return spawn(teamId, lane, kind, slot, nil)
end

-- Reserve the entire rollout together. If the server is crowded, delay it
-- until both teams can spawn all four units on every active lane.
function Spawner.HasRoom(): boolean
	return not pending and AI.GetCount() + #Teams.GetActiveTeams() * #GameMode.Layout().lanes * #Config.WaveComposition <= Config.MaxActiveNPCs
end
function Spawner.Wave(number: number, now: number?)
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or not Spawner.HasRoom() then return end
	local at = now or workspace:GetServerTimeNow()
	local elapsed = Pacing.elapsed(state.phase, state.startedAt, at)
	local lanes = GameMode.Layout().lanes
	local ids = Teams.GetActiveTeams()
	local breached: {[string]: boolean} = {}
	for _, teamId in ids do
		for _, lane in lanes do
			for _, enemy in ids do
				if enemy ~= teamId and Structures.LaneRemaining(enemy, lane) == 0 then breached[teamId .. ":" .. lane] = true end
			end
		end
	end
	pending = {number = number, roundId = state.roundId, at = at, elapsed = elapsed, lanes = lanes,
		ids = ids, kinds = Config.waveAt(elapsed), slot = 1, breached = breached}
end

-- One formation slot on every lane for both teams per heartbeat. All slots
-- share the original AI start clock.
function Spawner.Step(): boolean
	local wave = pending
	if not wave then return false end
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or state.roundId ~= wave.roundId then
		pending = nil
		return false
	end
	local ids, lanes = wave.ids, wave.lanes
	for laneIndex = 1, #lanes do
		local lane = lanes[(laneIndex + wave.number - 2) % #lanes + 1]
		for offset = 1, #ids do
			local index = (offset + wave.number - 2) % #ids + 1
			spawn(ids[index], lane, wave.kinds[wave.slot], wave.slot, wave)
		end
	end
	wave.slot += 1
	if wave.slot > #wave.kinds then pending = nil end
	return pending ~= nil
end
return Spawner
