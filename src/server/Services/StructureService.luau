--!strict
-- Registry and protection only: no dependencies on damage, combat, or tower scheduling.
local Rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Game.StructureRules)
local Shared = game:GetService("ReplicatedStorage").Shared
local MapConfig = require(Shared.Config.MapConfig)
local TowerConfig = require(Shared.Config.TowerConfig)
export type Structure = { model: Model, humanoid: Humanoid, root: BasePart, teamId: string, lane: string, kind: string }
local Service = {}
local records: { [Model]: Structure } = {}
-- Index authored towers by team and lane. Health is always read live, including
-- between two attacks in the same AI tick and while resetting the map.
local lanesByTeam: {[string]: {[string]: {Structure}}} = {}
local empty: {Structure} = {}
local function laneTowers(teamId: string, lane: string): {Structure}
	local lanes = lanesByTeam[teamId]
	return if lanes then lanes[lane] or empty else empty
end
function Service.Register(model: Model): Structure
	if records[model] then return records[model] end
	local humanoid = model:FindFirstChildOfClass("Humanoid"); local root = model:FindFirstChild("HumanoidRootPart")
	assert(humanoid and root and root:IsA("BasePart") and Rules.isStructure(model:GetAttribute("EntityKind")), "Invalid structure")
	local record: Structure = { model = model, humanoid = humanoid, root = root, teamId = tostring(model:GetAttribute("TeamId")),
		lane = tostring(model:GetAttribute("Lane") or ""), kind = tostring(model:GetAttribute("EntityKind")) }
	if record.kind == "Tower" then
		local lanes = lanesByTeam[record.teamId]
		if not lanes then lanes = {}; lanesByTeam[record.teamId] = lanes end
		local towers = lanes[record.lane]
		if not towers then towers = {}; lanes[record.lane] = towers end
		table.insert(towers, record)
		table.sort(towers, function(a, b)
			return (a.model:GetAttribute("TowerTier") or 1) < (b.model:GetAttribute("TowerTier") or 1)
		end)
	end
	records[model] = record; return record
end
function Service.GetAll(): { [Model]: Structure } return records end
function Service.Alive(record: Structure): boolean
	return record.model:IsDescendantOf(workspace) and record.root:IsDescendantOf(record.model)
		and record.humanoid.Parent == record.model and record.humanoid.Health > 0 and record.model:GetAttribute("IsDestroyed") ~= true
end
function Service.Remaining(teamId: string): number
	local count = 0
	for _, record in records do if record.kind == "Tower" and record.teamId == teamId and Service.Alive(record) then count += 1 end end
	return count
end
function Service.FrontTower(teamId: string, lane: string): Structure?
	for _, tower in laneTowers(teamId, lane) do
		if Service.Alive(tower) then return tower end
	end
	return nil
end
function Service.BlockingTier(model: Model): number?
	if model:GetAttribute("EntityKind") ~= "Tower" then return nil end
	local tier = (model:GetAttribute("TowerTier") or 1) :: number
	if tier <= 1 then return nil end
	local front = Service.FrontTower(tostring(model:GetAttribute("TeamId")), tostring(model:GetAttribute("Lane")))
	if not front then return nil end
	local level = (front.model:GetAttribute("TowerTier") or 1) :: number
	return if level < tier then level else nil
end
function Service.LaneRemaining(teamId: string, lane: string): number
	local towers = laneTowers(teamId, lane)
	local registered, alive = #towers, 0
	for _, record in towers do
		if Service.Alive(record) then alive += 1 end
	end
	-- Missing/unregistered towers must never expose a core during setup/reset.
	return alive + math.max(0, #TowerConfig.Tiers - registered)
end
function Service.BaseBlockers(teamId: string): number
	local lanes = {}
	for _, lane in MapConfig.LaneOrder do table.insert(lanes, Service.LaneRemaining(teamId, lane)) end
	return Rules.baseBlockers(lanes)
end
function Service.CanReceive(model: Model): boolean
	local kind = model:GetAttribute("EntityKind")
	if kind == "Tower" then return Rules.canReceive(kind,0,if Service.BlockingTier(model) then 1 else 0) end
	if kind ~= "Base" then return true end
	return Rules.canReceive(kind, Service.BaseBlockers(tostring(model:GetAttribute("TeamId"))))
end
function Service.Remove(model: Model)
	local record = records[model]
	if record and record.kind == "Tower" then
		local towers = laneTowers(record.teamId, record.lane)
		local index = table.find(towers, record)
		if index then table.remove(towers, index) end
	end
	records[model] = nil
end
return Service
