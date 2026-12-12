--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.GameModeConfig)
local MinionConfig = require(Shared.Config.MinionConfig)
local Rules = require(Shared.Game.MatchState)
local Mode = require(script.Parent.GameModeService)
local Builder = require(script.Parent.MapBuilder)
local Teams = require(script.Parent.TeamService)
local Heroes = require(script.Parent.HeroService)
local Bases = require(script.Parent.BaseService)
local Fountains = require(script.Parent.FountainService)
local Damage = require(script.Parent.DamageService)
local AI = require(script.Parent.MinionAIService)
local Spawner = require(script.Parent.MinionSpawnerService)
local Progression = require(script.Parent.HeroProgressionService)
local Stats = require(script.Parent.CharacterStatsService)
local Rewards = require(script.Parent.RewardService)
local Shop = require(script.Parent.ItemShopService)
local Towers = require(script.Parent.TowerService)
local Structures = require(script.Parent.StructureService)
local TowerConfig = require(Shared.Config.TowerConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Ability = require(script.Parent.AbilityService)
local Fighters = require(script.Parent.FighterStateService)
local Life = require(script.Parent.CombatLifeService)
local Jungle = require(script.Parent.JungleService)
local Pacing = require(Shared.Game.MatchPacingRules)
local MatchService = {}
local state: Rules.State? = nil
local folder: Folder? = nil
local nextAI, nextSnapshot, nextDiagnostics = 0, 0, 0
local nextTower = 0
function MatchService.GetState(): Rules.State? return state end
function MatchService.ResetProgression()
	assert(not state or state.phase ~= "InProgress", "Reset progression only between matches")
	Progression.ResetMatch(); Rewards.Reset(); Shop.ResetSessions()
	require(script.Parent.AbilityService).Reset()
end
function MatchService.Publish()
	local current, replicated = state, folder
	if not current or not replicated then return end
	replicated:SetAttribute("Phase", current.phase); replicated:SetAttribute("StartedAt", current.startedAt)
	replicated:SetAttribute("RoundId", current.roundId)
	replicated:SetAttribute("HeroSelectionRequired", Mode.RequiresHeroSelection())
	replicated:SetAttribute("TeamCapacity", Mode.TeamCapacity())
	replicated:SetAttribute("FinishedAt", current.finishedAt); replicated:SetAttribute("Winner", current.winner or "")
	local elapsed = Pacing.elapsed(current.phase, current.startedAt, workspace:GetServerTimeNow(), current.finishedAt)
	replicated:SetAttribute("CoreDamageMultiplier", Pacing.structureDamage(elapsed))
	replicated:SetAttribute("Wave", current.wave); replicated:SetAttribute("ActiveNPCs", AI.GetCount())
	replicated:SetAttribute("PreparationEnds", current.preparationEnds); replicated:SetAttribute("MinimumPlayers", Mode.MinimumPlayers())
	for id, team in current.teams do
		local item = replicated:FindFirstChild(id)
		local base = Bases.Get(id)
		if item and base then
			item:SetAttribute("Kills", Rewards.GetTeamKills(id))
			item:SetAttribute("PlayerCount", team.count); item:SetAttribute("Capacity", Mode.TeamCapacity())
			item:SetAttribute("Active", team.active); item:SetAttribute("Health", base.humanoid.Health)
			item:SetAttribute("MaxHealth", base.humanoid.MaxHealth)
			local remaining = Structures.Remaining(id)
			item:SetAttribute("TowersRemaining", remaining); item:SetAttribute("TowersTotal", #MapConfig.LaneOrder * #TowerConfig.Tiers)
			local protected = not Structures.CanReceive(base.model)
			item:SetAttribute("BaseProtected", protected); base.model:SetAttribute("ProtectedByTowers", protected)
		end
	end
end
local function eliminate(id: string, roundId: number)
	local current = state; if not current then return end
	if roundId ~= current.roundId then return end
	if not Rules.eliminate(current, id, workspace:GetServerTimeNow()) then return end
	Teams.Eliminate(id); AI.RemoveTeam(id)
	if current.phase == "Finished" then
		Damage.SetEnabled(false); Jungle.Stop(); AI.SetRunning(false); Towers.CancelAll(); Ability.Reset(); Fighters.Reset(); Teams.Finish()
		print("[Match] Winner: " .. (current.winner or "Draw"))
		print(string.format("[MatchPacing] duration=%.1fs waves=%d winner=%s", current.finishedAt - current.startedAt, current.wave, current.winner or "Draw"))
	end
	MatchService.Publish()
end
function MatchService.Start(arrivals: {Player}?)
	if state then return end
	Damage.SetEnabled(false)
	local arena = Builder.Build()
	local effects = workspace:FindFirstChild("Effects")
	assert(not effects or effects:IsA("Folder"), "Workspace.Effects must be a Folder")
	if not effects then local created = Instance.new("Folder"); created.Name = "Effects"; created.Parent = workspace end
	local initial = Rules.new(Mode.TeamIds()); state = initial
	Progression.Start(); Stats.Start()
	Teams.Start(initial, arena, arrivals); Bases.Start(arena); Spawner.Start(arena)
	Towers.Start(arena); Jungle.Start(arena); Fountains.Start(arena)
	Shop.Start(arena)
	local replicated = Instance.new("Folder"); replicated.Name = "SurvivalState"
	local heroKill = Instance.new("RemoteEvent"); heroKill.Name = "HeroKill"; heroKill.Parent = replicated
	local lastHitGold = Instance.new("RemoteEvent")
	lastHitGold.Name = "LastHitGold"
	lastHitGold.Parent = replicated
	Rewards.Start(heroKill, lastHitGold)
	for _, definition in Config.Teams do
		local item = Instance.new("Folder"); item.Name = definition.Id
		item:SetAttribute("DisplayName", definition.DisplayName)
		item:SetAttribute("Color", definition.Color); item.Parent = replicated
	end
	local shots = Instance.new("RemoteEvent"); shots.Name = "MinionShot"; shots.Parent = replicated
	local towerEvents = Instance.new("RemoteEvent"); towerEvents.Name = "TowerEvent"; towerEvents.Parent = replicated
	Towers.Event.Event:Connect(function(kind: string, model: Model, origin: Vector3, destination: Vector3, teamId: string, lane: string, roundId: number)
		if roundId ~= initial.roundId then return end
		towerEvents:FireAllClients(kind, model, origin, destination, teamId, lane, roundId)
		if kind == "Destroyed" then MatchService.Publish() end
	end)
	AI.Shot.Event:Connect(function(origin: Vector3, target: Vector3, kind: string, id: string, model: Model, roundId: number)
		if roundId ~= initial.roundId then return end
		shots:FireAllClients(origin, target, kind, id, model, roundId)
	end)
	Teams.AttachLobby(replicated)
	folder = replicated
	Bases.Destroyed.Event:Connect(eliminate)
	MatchService.Publish()
	replicated.Parent = ReplicatedStorage
	local clockStart, peakStep = os.clock(), 0
	RunService.Heartbeat:Connect(function(dt)
		peakStep = math.max(peakStep, dt)
		local current = state; if not current then return end
		local now = workspace:GetServerTimeNow()
		Teams.Update(now)
		local ready = if Mode.RequiresHeroSelection() then Teams.LobbyStarted()
			elseif Mode.IsSoloTest() then Teams.Count() >= 1 else Teams.Ready(Mode.MinimumPerTeam())
		local eligible = if ready then Teams.Count() else 0
		local heroesReady = not Mode.RequiresHeroSelection() or Heroes.AllReady()
		if Rules.advance(current, now, eligible, Mode.MinimumPlayers(), Config.PreparationTime, MinionConfig.FirstWaveDelay, heroesReady) then
			if current.phase == "InProgress" then Teams.LockRoster(); Teams.BeginCombat(); Damage.SetEnabled(true); AI.SetRunning(true) end
			MatchService.Publish()
		end
		if Rules.waveDue(current, now, MinionConfig.WaveInterval) then Spawner.Wave(current.wave); MatchService.Publish() end
		if now >= nextAI then
			nextAI = now + MinionConfig.UpdateInterval
			local before = os.clock(); AI.Update(now); Jungle.Update(now)
			workspace:SetAttribute("SurvivalAIUpdateMs", (os.clock() - before) * 1000)
		end
		if now >= nextSnapshot then
			nextSnapshot = now + Config.SnapshotInterval
			MatchService.Publish()
			-- Relative seconds retain sub-frame precision. One stamp per existing snapshot.
			replicated:SetAttribute("MatchTiming", Vector2.new(os.clock() - clockStart, peakStep))
			peakStep = 0
		end
		Rewards.Update(now)
		Fountains.Update(now, towerEvents)
		if now >= nextTower then nextTower = now + TowerConfig.UpdateInterval; Towers.Update(now) end
		if MinionConfig.DebugPerformance and now >= nextDiagnostics then
			nextDiagnostics = now + MinionConfig.DiagnosticInterval
			print(string.format("[Minions] active=%d cap=%d updateMs=%.2f", AI.GetCount(), MinionConfig.activeLimit(Pacing.elapsed(current.phase, current.startedAt, now)), workspace:GetAttribute("SurvivalAIUpdateMs") :: number))
		end
	end)
end
return MatchService
