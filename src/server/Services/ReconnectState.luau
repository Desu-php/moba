--!strict
-- A reservation never leaves this match server. RejoinDirectory distributes
-- only routing credentials. TeamService owns expiry and consumes the slot.
local Players = game:GetService("Players")
local Shared = game.ReplicatedStorage.Shared
local Profiles = require(Shared.Game.ProgressionRules)
local Resources = require(Shared.Abilities.NarutoResources)
local Sage = require(Shared.Abilities.SageState)
local Form = require(Shared.Abilities.NarutoKuramaState)
local Rules = require(Shared.Game.ReconnectRules)
local Roster = require(Shared.Game.MatchRoster)
local Teams = require(script.Parent.TeamService)
local Directory = require(script.Parent.RejoinDirectory)
local Progression = require(script.Parent.HeroProgressionService)
local Economy = require(script.Parent.EconomyService)
local Stats = require(script.Parent.CharacterStatsService)
local Fighters = require(script.Parent.FighterStateService)
local Effects = require(script.Parent.EquipmentEffects)
local Naruto = require(script.Parent.NarutoAbilityService)
local Kurama = require(script.Parent.NarutoKuramaService)
local Arena = require(script.Parent.ArenaService)
local Ability = require(script.Parent.AbilityService)
local Hitboxes = require(script.Parent.HitboxService)

type Life = {
	roundId: number, health: number?, maximum: number?, mana: number?, maxMana: number?,
	pivot: CFrame?, windows: {[string]: number}, effects: {[string]: any},
	control: Fighters.Recovery?, gear: Effects.Memory?, sage: Sage.Cast?, kurama: Form.Cast?, kcm: boolean, heroEffects: any,
}
export type Snapshot = {
	matchId: string, roundId: number, userId: number, heroId: string, teamId: string, name: string,
	profile: Profiles.Profile, gold: number, expiresAt: number, respawnAt: number?, life: Life?, rebirth: number?, consumed: boolean, previousFilter: string?,
}
local Reconnect = {}
local fallback: {[Player]: Life} = {}
local rigs: {[Player]: Model} = {}
local pending: {[Player]: Snapshot} = {}
local connections: {[Player]: {RBXScriptConnection}} = {}
local started = false

local function captureLife(player: Player, model: Model, roundId: number, arena: boolean): Life?
	local hp = model:FindFirstChildOfClass("Humanoid")
	if not hp or model:GetAttribute("RoundId") ~= roundId or model:GetAttribute("Restoring") then return nil end
	local now = workspace:GetServerTimeNow()
	local attrs = model:GetAttributes()
	local session = Naruto.Get(player)
	local pool = if session and session.character == model then session.pool else nil
	local sage = if session then session.sage.active else nil
	if player:GetAttribute("HeroId") == "OrangeNinja" then
		-- Some ability states commit before their next scheduled HUD update.
		for id, deadline in Naruto.Ready(player) do
			if deadline > now then attrs["Ready_"..id] = deadline end
		end
	end
	local frame = model:GetPivot()
	return {
		roundId = roundId, health = hp.Health, maximum = hp.MaxHealth,
		mana = if pool then pool.mana elseif typeof(attrs.Mana) == "number" then attrs.Mana else nil,
		maxMana = if pool then pool.maximum elseif typeof(attrs.MaxMana) == "number" then attrs.MaxMana else nil,
		pivot = if not attrs.ObitoRealm and not attrs.KakashiDimension and Hitboxes.IsFiniteCFrame(frame)
			and frame.Y > workspace.FallenPartsDestroyHeight then frame else nil,
		windows = Rules.cooldowns(attrs, now), effects = Rules.effects(attrs, now, arena),
		control = Fighters.Capture(model), gear = if arena then nil else Effects.capture(model),
		sage = if sage then table.clone(sage) else nil, kurama = Kurama.Capture(player),
		kcm = attrs.KcmActive == true or attrs.ResumeKcm == true,
		heroEffects = Ability.CaptureEffects(player, model),
	}
end

local function watch(player: Player)
	if connections[player] then return end
	rigs[player] = player.Character
	connections[player] = {
		player.CharacterAdded:Connect(function(model)
			rigs[player] = model
			fallback[player] = nil
			local ticket = pending[player]
			if ticket and ticket.roundId == player:GetAttribute("RoundId") then
				model:SetAttribute("Restoring", true)
				model:SetAttribute("CombatDisabled", true)
			end
		end),
		player.CharacterRemoving:Connect(function(model)
			-- CharacterRemoving and PlayerRemoving may be delivered in either order.
			if rigs[player] ~= model then return end
			rigs[player] = nil
			local state = Teams.GetState()
			-- Player.Parent may already be nil when deferred events are delivered.
			if not state or state.phase ~= "InProgress" or not Roster.teamOf(Teams.Roster(),player.UserId) then return end
			fallback[player] = captureLife(player, model, state.roundId, Teams.MatchMode() == "Arena")
		end),
	}
end

function Reconnect.start()
	if started then return end
	started = true
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		for _, c in connections[player] or {} do c:Disconnect() end
		connections[player] = nil
		-- Teams.Disconnect consumes the fallback synchronously in this dispatch.
		task.defer(function() fallback[player] = nil; pending[player] = nil; rigs[player] = nil end)
	end)
	for _, player in Players:GetPlayers() do watch(player) end
end

function Reconnect.reset()
	table.clear(fallback)
	table.clear(pending)
	table.clear(rigs)
end

function Reconnect.capture(player: Player, roundId: number, expiresAt: number): Snapshot?
	local state = Teams.GetState()
	local data = Progression.Get(player)
	if not state or state.phase ~= "InProgress" or state.roundId ~= roundId or not data then return nil end
	local model = player.Character or rigs[player]
	local arena = Teams.MatchMode() == "Arena"
	local prior = pending[player]
	local life = if prior then prior.life else fallback[player]
	if not prior and not life and model then life = captureLife(player, model, roundId, arena) end
	if life and life.roundId ~= roundId then life = nil end
	local deadline = if prior then prior.respawnAt else player:GetAttribute("RespawnAt") :: number?
	local now = workspace:GetServerTimeNow()
	if arena then
		-- drop() transfers the item and its recovery to the ground and unsets
		-- Owned/ReadyAt. Snapshot the profile only after this atomic operation.
		Arena.leave(player, if life and life.pivot then life.pivot.Position else nil)
	end
	return {
		matchId = Directory.id(), roundId = roundId, userId = player.UserId, name = player.DisplayName,
		teamId = tostring(player:GetAttribute("TeamId")), heroId = tostring(player:GetAttribute("HeroId")),
		profile = Rules.profile(data), gold = Economy.GetGold(player), expiresAt = expiresAt, life = life, consumed = false,
		previousFilter = player:GetAttribute("PreviousFilter") :: string?,
		rebirth = player:GetAttribute("NarakaRebirthReady") :: number?,
		respawnAt = Rules.respawnAt(deadline, if life then life.health else nil, now, state.startedAt, arena),
	}
end

function Reconnect.restore(player: Player, ticket: Snapshot, roundId: number): boolean
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or state.roundId ~= roundId or ticket.roundId ~= roundId
		or workspace:GetServerTimeNow() >= ticket.expiresAt
		or ticket.matchId ~= Directory.id() or ticket.userId ~= player.UserId or ticket.consumed
		or ticket.teamId ~= player:GetAttribute("TeamId") or ticket.heroId ~= player:GetAttribute("HeroId")
		or not Teams.IsParticipant(player) or not Progression.GetFolder(player) then return false end
	local profile = Rules.profile(ticket.profile)
	if Teams.MatchMode() == "Arena" then Arena.restore(player, profile) end
	Progression.Restore(player, profile, ticket.gold)
	player:SetAttribute("PreviousFilter",ticket.previousFilter)
	ticket.consumed = true
	if ticket.rebirth then
		player:SetAttribute("NarakaRound",roundId)
		player:SetAttribute("NarakaRebirthReady",ticket.rebirth)
	end
	if ticket.life then pending[player] = ticket end
	return true
end

-- Same Heartbeat as spawning. Wait for the actual stat and combat owners of
-- this specific rig, not an arbitrary delay or CharacterAdded callback order.
function Reconnect.update()
	for player, ticket in pending do
		local state = Teams.GetState()
		if player.Parent ~= Players or not state or state.phase ~= "InProgress" or state.roundId ~= ticket.roundId then
			pending[player] = nil
			continue
		end
		local model = player.Character
		if not model or not model:GetAttribute("Restoring") or model:GetAttribute("RoundId") ~= ticket.roundId
			or not player:GetAttribute("HeroSpawnReady") or not Stats.Equipment(model) then continue end
		local session = Naruto.Get(player)
		local fighter = Fighters.GetOrCreate(model)
		if not fighter or not session or session.character ~= model then continue end
		local life = assert(ticket.life)
		local now = workspace:GetServerTimeNow()
		local alive = ticket.respawnAt == nil and (life.health or 0) > 0
		local windows = Rules.cooldowns(life.windows, now)
		Ability.ResumeCooldowns(player,model,windows)
		if ticket.heroId == "OrangeNinja" then
			if alive and life.kcm then model:SetAttribute("ResumeKcm", true) end
			Naruto.Resume(player, windows, if alive then life.sage else nil)
			Kurama.Resume(player, if alive then life.kurama else nil)
		end
		if alive then
			if life.pivot then model:PivotTo(life.pivot) end
			-- Arena.place normally grants spawn protection; a living reconnect
			-- retains only the shield time it had when it left.
			model:SetAttribute("ArenaShield", nil)
			local timers = {}
			for key, value in Rules.effects(life.effects, now, Teams.MatchMode()=="Arena") do
				model:SetAttribute(key, value)
				if key:sub(-5)=="Until" then timers[key] = value end
			end
			fighter.resumedEffects = timers
			if life.gear then Effects.resume(model, life.gear, Fighters.GetAll()) end
			Ability.ResumeEffects(player, fighter, life.heroEffects)
			Stats.RecalculateStats(player)
			local hp, pool = fighter.humanoid, session.pool
			hp.Health = Resources.rescale(assert(life.health), assert(life.maximum), hp.MaxHealth)
			if life.mana and life.maxMana then
				pool.mana = Resources.rescale(life.mana, life.maxMana, pool.maximum)
				pool.at = now
				model:SetAttribute("Mana", pool.mana)
			end
			if life.control then Fighters.Resume(fighter, life.control, now) end
		end
		pending[player] = nil
		model:SetAttribute("Restoring", nil)
		model:SetAttribute("CombatDisabled", false)
		Fighters.RefreshWalkSpeed(model)
	end
end

return Reconnect
