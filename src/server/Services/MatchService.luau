--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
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
local Strike = require(script.Parent.NpcStrike)
local Spawner = require(script.Parent.MinionSpawnerService)
local Progression = require(script.Parent.HeroProgressionService)
local Stats = require(script.Parent.CharacterStatsService)
local Rewards = require(script.Parent.RewardService)
local Shop = require(script.Parent.ItemShopService)
local Towers = require(script.Parent.TowerService)
local Structures = require(script.Parent.StructureService)
local TowerConfig = require(Shared.Config.TowerConfig)
local Ability = require(script.Parent.AbilityService)
local Fighters = require(script.Parent.FighterStateService)
local Jungle = require(script.Parent.JungleService)
local JungleRules = require(Shared.Game.JungleRules)
local Body = require(script.Parent.NpcBody)
local Guards = require(script.Parent.GuardService)
local DefenseSight = require(script.Parent.DefenseSight)
local Pacing = require(Shared.Game.MatchPacingRules)
local Visuals = require(Shared.Config.VFXConfig)
local Grid=require(script.Parent.UnitGrid)
local Stream=require(script.Parent.NpcStream)
local Arena=require(script.Parent.ArenaService)
local TrainingBots = require(script.Parent.TrainingBots)
local MatchService = {}

-- No reliable camera origin for spectators or during respawn. Let their client cull.
local function viewerPosition(player: Player): Vector3?
	local character = player.Character
	if not character or player:GetAttribute("Spectating") or character:GetAttribute("NejiForward") then return nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local hp = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hp or hp.Health <= 0 then return nil end
	return root.Position
end

-- A single AI step can resolve a whole wave of hits. Only cosmetic shots may be dropped.
local function connectShots(remote: UnreliableRemoteEvent, match: Rules.State)
	local pending: {{any}} = {}
	local function flush(epoch: number)
		local hits = pending
		pending = {}
		if epoch ~= match.roundId or match.phase ~= "InProgress" then return end
		for _, player in Players:GetPlayers() do
			local eye = viewerPosition(player)
			local batch: {{any}} = {}
			for _, hit in hits do
				if eye and not Visuals.nearShot(eye, hit[1], hit[2], Visuals.MinionViewDistance + Visuals.ShotCameraMargin) then continue end
				table.insert(batch, hit)
				if #batch == Visuals.ShotBatchSize then
					Metrics.calls+=1; remote:FireClient(player, epoch, batch)
					batch = {}
				end
			end
			if #batch > 0 then Metrics.calls+=1; remote:FireClient(player, epoch, batch) end
		end
	end
	AI.Shot.Event:Connect(function(origin: Vector3, target: Vector3, model: Model, epoch: number)
		if epoch ~= match.roundId then return end
		table.insert(pending, {origin, target, model} :: {any})
		if #pending == 1 then task.defer(flush, epoch) end
	end)
end
local state: Rules.State? = nil
local folder: Folder? = nil
local nextSnapshot, nextDiagnostics = 0, 0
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
			item:SetAttribute("TowersRemaining", remaining); item:SetAttribute("TowersTotal", #Mode.Layout().lanes * Mode.Layout().tiers)
			local protected = not Structures.CanReceive(base.model)
			item:SetAttribute("BaseProtected", protected); base.model:SetAttribute("ProtectedByTowers", protected)
		end
	end
end
local function eliminate(id: string, roundId: number)
	local current = state; if not current then return end
	if roundId ~= current.roundId or Mode.Layout().id=="Arena" then return end
	if not Rules.eliminate(current, id, workspace:GetServerTimeNow()) then return end
	Teams.Eliminate(id); AI.RemoveTeam(id)
	if current.phase == "Finished" then
		Strike.reset()
		TrainingBots.stop()
		DefenseSight.Stop()
		Guards.Stop()
		Damage.SetEnabled(false); Jungle.Stop(); AI.SetRunning(false); Towers.CancelAll(); Ability.Reset(); Fighters.Reset(); Teams.Finish()
		print("[Match] Winner: " .. (current.winner or "Draw"))
		print(string.format("[MatchPacing] duration=%.1fs waves=%d winner=%s", current.finishedAt - current.startedAt, current.wave, current.winner or "Draw"))
	end
	MatchService.Publish()
end
function MatchService.Start(arrivals: {Player}?)
	if state then return end
	Damage.SetEnabled(false)
	local arena = Builder.Build(true)
	local effects = workspace:FindFirstChild("Effects")
	assert(not effects or effects:IsA("Folder"), "Workspace.Effects must be a Folder")
	if not effects then local created = Instance.new("Folder"); created.Name = "Effects"; created.Parent = workspace end
	local initial = Rules.new(Mode.TeamIds()); state = initial
	Progression.Start(); Stats.Start()
	Teams.Start(initial, arena, arrivals); Bases.Start(arena); Spawner.Start(arena)
	Fountains.Start(arena)
	Shop.Start()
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
	local shots = Instance.new("UnreliableRemoteEvent"); shots.Name = "MinionShot"; shots.Parent = replicated
	local towerEvents = Instance.new("RemoteEvent"); towerEvents.Name = "TowerEvent"; towerEvents.Parent = replicated
	connectShots(shots, initial)
	Stream.start(replicated)
	local function sendTowerEvent(kind: string, model: Model, origin: Vector3, destination: Vector3, teamId: string, lane: string, roundId: number, ...: Model | number)
		if roundId ~= initial.roundId then return end
		if kind == "Destroyed" then
			Metrics.calls+=1; towerEvents:FireAllClients(kind, model, origin, destination, teamId, lane, roundId)
			MatchService.Publish()
			return
		end
		for _, player in Players:GetPlayers() do
			local eye = viewerPosition(player)
			if not eye or Visuals.nearShot(eye, origin, destination, TowerConfig.Visual.ViewDistance + Visuals.ShotCameraMargin) then
				Metrics.calls+=1; towerEvents:FireClient(player, kind, model, origin, destination, teamId, lane, roundId, ...)
			end
		end
	end
	Towers.Event.Event:Connect(sendTowerEvent)
	towerEvents.OnServerEvent:Connect(Towers.Order)
	require(script.Parent.CombatService).AttackStarted.Event:Connect(function(fighter, victim)
		if victim then Towers.Defend(fighter.character,victim) end
	end)
	Teams.AttachLobby(replicated)
	folder = replicated
	Bases.Destroyed.Event:Connect(eliminate)
	MatchService.Publish()
	replicated.Parent = ReplicatedStorage
	-- One phase per heartbeat under normal load. Both teams on a lane always
	-- resolve together. After a stall, skip elapsed cycles instead of replaying
	-- attacks; process each due phase at most once with current server time.
	local function buildBattlefield()
		Mode.SetLayout(Teams.MatchMode())
		if Mode.Layout().id=="Arena" then
			local players={}
			for _,p in Players:GetPlayers() do
				if Teams.IsParticipant(p) then
					table.insert(players,p)
					Progression.ArenaLevel(p)
				end
			end
			Arena.start(arena,replicated,initial,players,Progression,Stats,require(script.Parent.EquipmentEffects))
			replicated:SetAttribute("MatchMode","Arena")
			return
		end
		local valley = Mode.Layout().id == "SingleLane"
		if valley then
			-- Freeze eligibility with the starting roster, before clients draw the map.
			arena:SetAttribute("ValleyBossEnabled", JungleRules.valleyBoss(initial.teams.Blue.count, initial.teams.Red.count))
		end
		Builder.Complete(arena)
		Towers.Start(arena)
		Jungle.Start(arena, valley)
		replicated:SetAttribute("MatchMode", Teams.MatchMode())
	end
	if not Mode.RequiresHeroSelection() then buildBattlefield() end
	local phases = #Mode.Layout().lanes + 1
	local spacing = MinionConfig.UpdateInterval / phases
	local cycleStart, phase = 0, phases + 1
	local totalMs, peakMs = 0, 0
	local nextMetrics=0
	local clockStart, peakStep = os.clock(), 0
	local again=Instance.new("RemoteEvent")
	again.Name="ArenaReturn"
	again.Parent=replicated
	local votes:{[Player]:boolean}={}
	local function resetArena(replay:boolean)
		if initial.phase~="Finished" or Mode.Layout().id~="Arena" then return end
		TrainingBots.stop()
		Arena.clear()
		Mode.SetLayout(require(Shared.Config.Battlefields).DefaultMode)
		initial.roundId+=1
		initial.phase="WaitingForPlayers"
		initial.startedAt,initial.finishedAt,initial.preparationEnds=0,0,0
		initial.teams=Rules.new(initial.order).teams
		initial.winner=nil
		replicated:SetAttribute("MatchMode",nil)
		replicated:SetAttribute("ReplayVotes",nil)
		table.clear(votes)
		Bases.Reset(initial.roundId)
		Teams.Reset(initial.roundId,replay)
		MatchService.ResetProgression()
		if not Teams.LobbyStarted() then require(script.Parent.VillageService).returnToHub() end
		MatchService.Publish()
	end
	again.OnServerEvent:Connect(function(p:Player,replay:any,epoch:any)
		if typeof(replay)~="boolean" or epoch~=initial.roundId or initial.phase~="Finished" or Mode.Layout().id~="Arena" or not Teams.IsParticipant(p) then return end
		if not replay and p==Teams.Host() then resetArena(false);return end
		votes[p]=replay
		local count=0
		for _,member in Players:GetPlayers() do if votes[member] then count+=1 end end
		replicated:SetAttribute("ReplayVotes",count)
		if count>=2 and count==Teams.Count() then resetArena(true) end
	end)
	RunService.Heartbeat:Connect(function(dt)
		Metrics.frame(dt)
		peakStep = math.max(peakStep, dt)
		local current = state; if not current then return end
		local now = workspace:GetServerTimeNow()
		if Mode.Layout().id=="Arena" and current.phase=="Finished" and now>=current.finishedAt+25 then resetArena(false) end
		Teams.Update(now)
		local ready = if Mode.RequiresHeroSelection() then Teams.LobbyStarted()
			elseif Mode.IsSoloTest() then Teams.Count() >= 1 else Teams.Ready(Mode.MinimumPerTeam())
		local eligible = if ready then Teams.Count() else 0
		local shortArena = Teams.MatchMode()=="Arena" and eligible<2 and current.phase~="InProgress" and not workspace:GetAttribute("TrainingSize")
		if Teams.LobbyStarted() and current.phase~="InProgress" and current.phase~="Finished"
			and (shortArena or eligible < Teams.ExpectedPlayers()) then
			-- A full team at dispatch must still be full when the draft closes.
			Teams.Reopen()
			MatchService.Publish()
			eligible=0
		end
		local heroesReady = not Mode.RequiresHeroSelection() or Heroes.AllReady()
		if Rules.advance(current, now, eligible, Mode.MinimumPlayers(), Config.PreparationTime, MinionConfig.FirstWaveDelay, heroesReady) then
			if current.phase == "InProgress" then
				Teams.LockRoster()
				if Mode.RequiresHeroSelection() then buildBattlefield() end
				local layout = Mode.Layout()
				phases = #layout.lanes + 1
				spacing = MinionConfig.UpdateInterval / phases
				phase, cycleStart = phases + 1, 0
				Teams.BeginCombat()
				Damage.SetEnabled(true)
				if workspace:GetAttribute("TrainingSize") then
					local human = Teams.Host()
					if human then TrainingBots.start(layout.id,human) end
				end
				AI.SetRunning(layout.id~="Arena")
				if layout.id == "SingleLane" then Guards.Start(arena, current.roundId) end
				if layout.id~="Arena" then DefenseSight.Start(arena) end
			end
			MatchService.Publish()
		end
		if current.phase=="InProgress" and workspace:GetAttribute("TrainingSize") then TrainingBots.step(now) end
		if Mode.Layout().id=="Arena" then
			if current.phase=="InProgress" then
				if Arena.step(now) then
					Arena.finish(current)
					TrainingBots.stop()
					Damage.SetEnabled(false)
					Strike.reset()
					Ability.Reset()
					Fighters.Reset()
					Teams.Finish()
					MatchService.Publish()
				else
					Strike.update(now)
				end
			end
			Stream.update(now)
			if now>=nextMetrics then nextMetrics=now+1;Metrics.publish(replicated,Grid.count()) end
			return
		end
		-- Contact uses current positions even between two lane navigation phases.
		if current.phase == "InProgress" then
			Body.ensureBase(now)
			DefenseSight.Update(now)
			Strike.update(now)
			if Mode.Layout().id == "SingleLane" then Guards.Update(now) end
		end
		local waveDue = now >= current.nextWaveAt and current.phase == "InProgress" and Spawner.HasRoom()
			and Rules.waveDue(current, now, MinionConfig.WaveInterval)
		if waveDue then Spawner.Wave(current.wave, now) end
		debug.profilebegin("NPC.Spawn")
		Spawner.Step()
		debug.profileend()
		if waveDue then MatchService.Publish() end
		if phase > phases and now >= cycleStart + MinionConfig.UpdateInterval then
			cycleStart, phase, totalMs, peakMs = now, 1, 0, 0
		end
		if phase <= phases and now >= cycleStart + (phase - 1) * spacing then
			local before = os.clock()
			local steps = 0
			repeat
				steps += 1
				local lane = Mode.Layout().lanes[phase]
				if lane then
					debug.profilebegin("NPC.Lane")
					AI.Update(now, lane)
					debug.profileend()
				elseif current.phase == "InProgress" then
					debug.profilebegin("NPC.Jungle")
					Jungle.Update(now)
					debug.profileend()
				end
				phase += 1
			until steps >= 2 or phase > phases or now < cycleStart + (phase - 1) * spacing
			do
				local ms = (os.clock() - before) * 1000
				Metrics.ai=math.max(Metrics.ai,ms)
				totalMs += ms
				peakMs = math.max(peakMs, ms)
				if phase > phases and (RunService:IsStudio() or MinionConfig.DebugPerformance) then
					script:SetAttribute("PeakAIFrameMs", peakMs)
					workspace:SetAttribute("SurvivalAIUpdateMs", totalMs)
				end
			end
		end
		Stream.update(now)
		if now>=nextMetrics then
			nextMetrics=now+1
			Metrics.publish(replicated,Grid.count())
		end
		if now >= nextSnapshot then
			nextSnapshot = now + Config.SnapshotInterval
			MatchService.Publish()
			-- Relative seconds retain sub-frame precision. One stamp per existing snapshot.
			replicated:SetAttribute("MatchTiming", Vector2.new(os.clock() - clockStart, peakStep))
			peakStep = 0
		end
		Rewards.Update(now)
		Fountains.Update(now, sendTowerEvent)
		if now >= nextTower then nextTower = now + TowerConfig.UpdateInterval; debug.profilebegin("NPC.Towers"); Towers.Update(now); debug.profileend() end
		if MinionConfig.DebugPerformance and now >= nextDiagnostics then
			nextDiagnostics = now + MinionConfig.DiagnosticInterval
			print(string.format("[Minions] active=%d cap=%d updateMs=%.2f", AI.GetCount(), MinionConfig.activeLimit(Pacing.elapsed(current.phase, current.startedAt, now)), workspace:GetAttribute("SurvivalAIUpdateMs") :: number))
		end
	end)
end
return MatchService
