--!strict
local Players = game:GetService("Players")
local Config = game:GetService("ReplicatedStorage").Shared.Config
local ReconnectSeconds = require(Config.RoundConfig).ReconnectSeconds
local DefenseRange = require(Config.TowerConfig).SingleLaneRange
local Teams = require(script.Parent.TeamService)
local Structures = require(script.Parent.StructureService)
local Life = require(script.Parent.CombatLifeService)
local Rules = require(script.Parent.RoundContribution)
local Service = { completed = Rules.completed }
local log = Rules.new()

local function defending(team: string, target: Model): boolean
	local root = target:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end
	-- In SingleLane this registry holds just two towers and two thrones.
	for _, structure in Structures.GetAll() do
		if structure.teamId == team and Structures.Alive(structure)
			and (structure.root.Position-root.Position).Magnitude <= DefenseRange then return true end
	end
	return false
end

-- RoundResults has already verified the epoch, phase and positive damage.
function Service.record(attacker: Model, target: Model, dealt: number, id: number, direct: boolean)
	if workspace:GetAttribute("TrainingSize") ~= nil then return end
	local mode = Teams.MatchMode()
	local lane = mode == "SingleLane"
	local kind = target:GetAttribute("EntityKind")
	if not lane and (mode ~= "Arena" or kind ~= "Hero") then return end
	local members = Teams.Roster().members
	local seat = members[id]
	-- Damage.Applied also includes friendly fire from persistent hazards.
	if not seat or not seat.connected or not Teams.IsEnemy(attacker,target) then return end
	local enemy: number? = nil
	local objective: string? = nil
	local canDefend = false
	if kind == "Hero" then
		local victim = Players:GetPlayerFromCharacter(target)
		if not victim or victim.UserId == id or not members[victim.UserId] then return end
		enemy = victim.UserId
		canDefend = lane
	elseif kind == "Tower" or kind == "Base" then
		objective = kind..":"..tostring(target:GetAttribute("TowerTier") or 0)
	elseif kind == "Minion" then
		if Teams.IsNeutral(target) then
			if ((target:GetAttribute("CampTier") or 0) :: number) >= 4 then
				objective = "Boss:"..tostring(target:GetAttribute("NeutralCampId"))
			end
		else
			canDefend = true
		end
	else
		return
	end
	local now = workspace:GetServerTimeNow()
	local defense = canDefend and Rules.canDefend(log,id,now) and defending(seat.teamId,target)
	local pos = if direct then attacker:GetPivot().Position else Vector3.zero
	Rules.hit(log,id,now,direct,pos.X,pos.Z,enemy,dealt,objective,defense)
end

-- Subscribe once for the server's lifetime. The combat ledger has already
-- deduplicated respawn lives and attributed summon kills to their owners.
Life.Died.Event:Connect(function(event: Life.Death)
	if event.kind ~= "Hero" or not event.victimUserId or workspace:GetAttribute("TrainingSize") ~= nil then return end
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or state.roundId ~= event.roundId then return end
	local mode = Teams.MatchMode()
	if mode ~= "Arena" and mode ~= "SingleLane" then return end
	local members = Teams.Roster().members
	local killer = if event.killer then event.killer.userId else nil
	if members[event.victimUserId] then
		Rules.death(log,if killer and members[killer] then killer else nil,event.victimUserId,event.at)
	end
end)

function Service.evaluate(mode: string, reason: string): {[number]: Rules.Score}
	local state = assert(Teams.GetState())
	local seats: {[number]: Rules.Seat} = {}
	for id, member in Teams.Roster().members do
		seats[id] = {teamId=member.teamId, connected=member.connected}
	end
	return Rules.evaluate(log,seats,mode,reason,state.startedAt,state.finishedAt,ReconnectSeconds,
		workspace:GetAttribute("TrainingSize") ~= nil)
end

function Service.clear()
	table.clear(log)
end

return table.freeze(Service)
