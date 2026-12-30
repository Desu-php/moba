--!strict
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local Physics = game:GetService("PhysicsService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.GameModeConfig)
local Windows = require(Shared.Config.RoundConfig)
local Battlefields = require(Shared.Config.Battlefields)
local HeroMovement = require(Shared.Combat.HeroMovement)
local Rules = require(Shared.Game.MatchState)
local Roster = require(Shared.Game.MatchRoster)
local Pacing = require(Shared.Game.MatchPacingRules)
local Mode = require(script.Parent.GameModeService)
type ArenaSpawn = (Player, Model, boolean) -> ()
local arenaSpawn: ArenaSpawn
local A=require(Shared.Game.ArenaRules)
local TeamService = {observe=function(_p:Player, _key:string, _value:any?) end}
local neutral: { [Model]: boolean } = setmetatable({}, { __mode = "k" })
function TeamService.RegisterNeutral(model: Model) neutral[model] = true end
function TeamService.RemoveNeutral(model: Model) neutral[model] = nil end
function TeamService.IsNeutral(model: Model): boolean return neutral[model] == true end
local JungleRules = require(Shared.Game.JungleRules)
local state: Rules.State? = nil
local map: Folder? = nil
local teams: { [string]: Team } = {}
local roster: Roster.State? = nil
-- Arrival order is only used for Studio's direct start and lobby host.
-- Visitors have no combat seat until the queue supplies a complete group.
local visitors: {Player} = {}
local lobby: Folder? = nil
local expectedPlayers = 0
function TeamService.ExpectedPlayers(): number return expectedPlayers end
local Village = require(script.Parent.VillageService)
local Directory = require(script.Parent.RejoinDirectory)
type Recovery = {capture: (Player, number, number) -> any, restore: (Player, any, number) -> boolean}
local recovery: Recovery
function TeamService.BindRound(adapter: Recovery, placeArena: ArenaSpawn)
	recovery, arenaSpawn = adapter, placeArena
end
local snapshots: {[number]: any} = {}

function TeamService.Roster(): Roster.State return assert(roster) end

function TeamService.Snapshot(user: number): any
	return snapshots[user]
end

-- Snapshot synchronously, before this same handler detaches the seat.
-- Profile and ability services defer cleanup until PlayerRemoving dispatch ends.
function TeamService.Disconnect(player: Player)
	if workspace:GetAttribute("TrainingSize") ~= nil then return end
	local current, members = state, roster
	if not current or not members or not Roster.teamOf(members,player.UserId)
		or not members.locked or current.phase == "Finished" or not Mode.RequiresHeroSelection() then return end
	if current.phase ~= "InProgress" and player:GetAttribute("HeroChosenRound") ~= current.roundId then return end
	local expires = workspace:GetServerTimeNow() + Windows.ReconnectSeconds
	if current.phase == "InProgress" then
		snapshots[player.UserId] = recovery.capture(player,current.roundId,expires)
	end
	Roster.leave(members,player.UserId,expires)
	Directory.reserve(player.UserId,current.roundId,members.mode,expires)
end

local function publishLobby()
	local members, remote = roster, lobby
	if not members or not remote then return end
	remote:SetAttribute("Mode", members.mode)
	remote:SetAttribute("Started", members.locked)
	remote:SetAttribute("Host", if members.locked or not visitors[1] then Roster.host(members) else visitors[1].UserId)
end

function TeamService.MatchMode(): string
	-- Studio fixtures that bypass the lobby exercise the three-lane arena.
	if not Mode.RequiresHeroSelection() then return "Classic" end
	return if roster then roster.mode else Battlefields.DefaultMode
end

function TeamService.LobbyStarted(): boolean
	return roster ~= nil and roster.locked
end

local connections: { [Player]: { RBXScriptConnection } } = {}
local deaths: { [Player]: RBXScriptConnection } = {}
local descendants: { [Player]: RBXScriptConnection } = {}
local pending: { [Player]: number } = {}
local loading: { [Player]: number } = {}
local resetRound = 1
function TeamService.GetId(model: Model): string?
	local player = Players:GetPlayerFromCharacter(model)
	local id = if player then player:GetAttribute("TeamId") else model:GetAttribute("TeamId")
	return if typeof(id) == "string" then id else nil
end
function TeamService.IsActive(id: string?): boolean
	local current = state
	return current ~= nil and id ~= nil and current.teams[id] ~= nil and current.teams[id].active
end
function TeamService.IsEnemy(first: Model, second: Model): boolean
	local current = state
	if not current then return first ~= second end -- Isolated M1 regression scene.
	if neutral[first] or neutral[second] then
		return JungleRules.hostile(neutral[first] == true, neutral[second] == true, TeamService.IsActive(TeamService.GetId(first)), TeamService.IsActive(TeamService.GetId(second)))
	end
	return Rules.enemy(current, TeamService.GetId(first), TeamService.GetId(second))
end
function TeamService.GetActiveTeams(): { string }
	return if state then Rules.active(state) else {}
end
function TeamService.GetState(): Rules.State? return state end
function TeamService.IsParticipant(player: Player): boolean
	local current, members = state, roster
	return current ~= nil and members ~= nil and Roster.teamOf(members, player.UserId) ~= nil
		and player.Parent == Players and player:GetAttribute("Spectating") ~= true
end
function TeamService.Count(): number
	if #visitors > 0 and not TeamService.LobbyStarted() then return #visitors end
	return if roster then Roster.connectedCount(roster) else 0
end
function TeamService.Ready(minimumPerTeam: number): boolean
	return roster ~= nil and Roster.ready(roster, minimumPerTeam)
end
function TeamService.LockRoster()
	if roster then Roster.lock(roster) end
end
function TeamService.RequestHeroSpawn(player: Player)
	if not TeamService.IsParticipant(player) then return end
	player:SetAttribute("HeroSpawnReady", false)
	if player.Character then player.Character:SetAttribute("CombatDisabled", true) end
	pending[player] = workspace:GetServerTimeNow()
end
function TeamService.IsSpawnReady(player: Player): boolean
	local model = player.Character
	local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
	return pending[player] == nil and loading[player] == nil and player:GetAttribute("HeroSpawnReady") == true
		and model ~= nil and model:GetAttribute("HeroId") == player:GetAttribute("HeroId") and humanoid ~= nil and humanoid.Health > 0
end
local function placeAtSpawn(player: Player, character: Model)
	if Mode.Layout().id=="Arena" then
		local root=character:FindFirstChild("HumanoidRootPart")
		arenaSpawn(player,character,root~=nil and root:GetAttribute("LobbyFrozen")==true)
		return
	end
	local respawn = player.RespawnLocation
	if respawn then character:PivotTo(respawn.CFrame + Vector3.new(0, 4, 0)) end
end
local function individual(p:Player,match:Rules.State)
	local id=A.team(p.UserId)
	match.teams[id]={active=true,count=1}
	p.Neutral=true
	p:SetAttribute("TeamId",id)
	local m=p.Character
	if m then m:SetAttribute("TeamId",id);m:SetAttribute("Arena",true) end
end
function TeamService.BeginCombat()
	for _, player in Players:GetPlayers() do
		local model = player.Character
		if model and TeamService.IsParticipant(player) then
			if Mode.Layout().id=="Arena" then individual(player,assert(state)) end
			local root = model:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and root:GetAttribute("LobbyFrozen") then
				-- SingleLane moves the fountains after heroes load in the lobby.
				if Mode.Layout().id ~= "Classic" then placeAtSpawn(player, model) end
				root.Anchored = false; root:SetAttribute("LobbyFrozen", nil)
			end
			model:SetAttribute("CombatDisabled", false)
		end
	end
end
local function syncCounts()
	local current, members = state, roster
	if not current or not members then return end
	local counts = Roster.counts(members)
	for id, team in current.teams do team.count = counts[id] or 0 end
end
local function invalidateCharacter(player: Player)
	pending[player] = nil
	local character = player.Character
	if character then
		character:SetAttribute("CombatDisabled", true)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.Health = 0 end
	end
end
local function canSpawn(player: Player): boolean
	local current = state
	if player:GetAttribute("InVillage") then return player.Parent == Players end
	local id = player:GetAttribute("TeamId")
	return player.Parent == Players and current ~= nil and current.phase ~= "Finished"
		and TeamService.IsParticipant(player) and typeof(id) == "string" and TeamService.IsActive(id)
end
local function characterAdded(player: Player, character: Model)
	local current = state; if not current then return end
	player:SetAttribute("HeroSpawnReady", false)
	character:SetAttribute("CombatDisabled", true)
	local epoch = loading[player] or current.roundId
	character:SetAttribute("RoundId", epoch)
	if deaths[player] then deaths[player]:Disconnect(); deaths[player] = nil end
	if descendants[player] then descendants[player]:Disconnect() end
	local function collision(item: Instance)
		if item:IsA("BasePart") and item.CollisionGroup == "Default" then
			item.CollisionGroup = if player:GetAttribute("InVillage") then "VillageVisitors" else "SurvivalHeroes"
		end
	end
	for _, item in character:GetDescendants() do collision(item) end
	descendants[player] = character.DescendantAdded:Connect(collision)
	local id = player:GetAttribute("TeamId")
	if Mode.Layout().id=="Arena" and not player:GetAttribute("InVillage") then character:SetAttribute("Arena",true) end
	character:SetAttribute("TeamId", id); character:SetAttribute("EntityKind", "Hero")
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if player.Character ~= character or player.Parent ~= Players then return end
		if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then return end
		HeroMovement.bind(humanoid)
		if epoch ~= current.roundId or not canSpawn(player) then invalidateCharacter(player); return end
		if player:GetAttribute("InVillage") then
			Village.place(player,character,assert(player.RespawnLocation))
		else
			placeAtSpawn(player, character)
			local frozen = Mode.RequiresHeroSelection() and current.phase ~= "InProgress"
			if frozen then root.Anchored = true; root:SetAttribute("LobbyFrozen", true) end
			character:SetAttribute("CombatDisabled", frozen or character:GetAttribute("Restoring") == true)
		end
		player:SetAttribute("HeroSpawnReady", true)
		TeamService.observe(player,"Spawn",nil)
		player:SetAttribute("RespawnAt", nil)
		deaths[player] = humanoid.Died:Connect(function()
			player:SetAttribute("HeroSpawnReady", false)
			if epoch == current.roundId and player.Character == character and canSpawn(player) then
				local now = workspace:GetServerTimeNow()
				local elapsed = Pacing.elapsed(current.phase, current.startedAt, now)
				pending[player] = now + (if player:GetAttribute("InVillage") then 1 elseif Mode.Layout().id=="Arena" then A.respawn(A.Duration-elapsed) else Pacing.respawn(elapsed))
				player:SetAttribute("RespawnAt", pending[player])
			end
		end)
	end)
end
local function add(player: Player)
	local current, arena = state, map
	assert(current and arena)
	player:SetAttribute("RoundId", current.roundId)
	if not connections[player] then connections[player] = {
		player.CharacterAdded:Connect(function(character) characterAdded(player, character) end),
		player.CharacterRemoving:Connect(function()
			player:SetAttribute("HeroSpawnReady", false)
			if deaths[player] then deaths[player]:Disconnect(); deaths[player] = nil end
			if descendants[player] then descendants[player]:Disconnect(); descendants[player] = nil end
		end),
	} end
	local members = roster; assert(members)
	local now = workspace:GetServerTimeNow()
	if Mode.RequiresHeroSelection() and not members.locked and current.phase == "WaitingForPlayers" then
		table.insert(visitors,player)
		player.Neutral = true
		player.Team = nil :: any
		player:SetAttribute("TeamId",nil)
		player:SetAttribute("Spectating",false)
		player:SetAttribute("Eliminated",false)
		Village.enter(player)
		pending[player] = now
		publishLobby()
		if player.Character then characterAdded(player, player.Character) end
		return
	end
	local reconnect = members.locked and Mode.RequiresHeroSelection()
	local allowed = not reconnect or Directory.accepts(player,current.roundId,now)
	local snapshot = snapshots[player.UserId]
	if reconnect and current.phase == "InProgress" and not snapshot then allowed = false end
	local member = members.members[player.UserId]
	local expires = if member then member.expires else nil
	local id: string? = if allowed and current.phase ~= "Finished" then Roster.join(members,player.UserId,now) else nil
	if not id and Mode.RequiresHeroSelection() then
		-- Stale transfers and unreserved arrivals never consume a seat.
		if reconnect then TeamService.observe(player,"ReturnOutcome","Rejected") end
		player:SetAttribute("Spectating",true)
		player.Neutral = true
		Village.exit(player,nil)
		pending[player] = now
		return
	end
	local eliminated = id ~= nil and not TeamService.IsActive(id :: string)
	if eliminated then id = nil end
	syncCounts()
	player.Neutral = true
	if id then
		player:SetAttribute("Spectating", false)
		player.Team = teams[id]; player.Neutral = false
		player:SetAttribute("TeamId", id); player:SetAttribute("Eliminated", false)
		local points = arena:FindFirstChild("SpawnPoints"); assert(points)
		local teamPoints = points:FindFirstChild(id); assert(teamPoints)
		local spawn = teamPoints:FindFirstChild("Hero")
		assert(spawn and spawn:IsA("SpawnLocation"), "Hero spawn missing for " .. id)
		player.RespawnLocation = spawn
		if Mode.Layout().id=="Arena" then individual(player,current) end
		if reconnect and snapshot then
			local restored = recovery.restore(player,snapshot,current.roundId)
			if not restored then
				-- Roster.join cleared the reservation. Roll it back without
				-- extending the window or consuming the original return route.
				TeamService.observe(player,"ReturnOutcome","RestoreFailed")
				Roster.leave(members,player.UserId,expires)
				syncCounts()
				player.Neutral = true
				player:SetAttribute("Spectating",true)
				player:SetAttribute("TeamId",nil)
				Village.exit(player,nil)
				pending[player] = now
				return
			end
			snapshots[player.UserId] = nil
			player:SetAttribute("RespawnAt",snapshot.respawnAt)
			pending[player] = snapshot.respawnAt or now
		else
			pending[player] = now
		end
		if reconnect then
			player:SetAttribute("ArrivalUsed",true)
			player:SetAttribute("DraftReadyRound",current.roundId)
			Directory.release(player.UserId)
			TeamService.observe(player,"ReturnOutcome","Restored")
		end
	else
		-- Roblox permits clearing these object references; the API definitions omit nil.
		player.Team = nil :: any; player.RespawnLocation = nil :: any
		player:SetAttribute("TeamId", nil)
		player:SetAttribute("Spectating", true)
		player:SetAttribute("Eliminated", eliminated)
		invalidateCharacter(player)
	end
	publishLobby()
	if player.Character then characterAdded(player, player.Character) end
end
-- A live destination receives only the group that stepped on this seal.
-- Local Studio shares the place with any bystanders, so rebuild the roster
-- from the exact same snapshot and leave everyone else outside the draft.
local function startGroup(mode: string, group: {Player}, training: number?, users: {number}?)
	local current, waiting = state, roster
	if not current or not waiting or waiting.locked or current.phase ~= "WaitingForPlayers" then return end
	local members = Roster.new(current.order, waiting.capacity)
	if users then
		-- Matchmaking interleaves sides. Joining in network arrival order
		-- would split a party when both members load before the opponents.
		if #users ~= #group then return end
		local arrivals: {[number]: Player} = {}
		for _, p in group do arrivals[p.UserId] = p end
		group = {}
		for i, user in users do
			local player = arrivals[user]
			if not player then return end
			group[i] = player
			arrivals[user] = nil
		end
	end
	-- Without a ticket the caller already supplies replay order or one trainee.
	for _, p in group do
		if p.Parent ~= Players or members.members[p.UserId] or not Roster.join(members,p.UserId) then return end
	end
	local host = group[1]
	if not host or not Roster.setMode(members,host.UserId,mode) then return end
	if members.mode=="Arena" and Roster.connectedCount(members)<2 and not training then return end
	workspace:SetAttribute("TrainingSize",training)
	roster = members
	expectedPlayers = #group
	Roster.lock(members)
	table.clear(visitors)
	if lobby then Village.stop() end
	for _, p in Players:GetPlayers() do
		local id = Roster.teamOf(members,p.UserId)
		if id then
			p.Team = teams[id]
			p.Neutral = false
			p:SetAttribute("TeamId",id)
			p:SetAttribute("Spectating",false)
			p:SetAttribute("Eliminated",false)
			p.RespawnLocation = (assert(map) :: any).SpawnPoints[id].Hero
			Village.lock(p)
			TeamService.observe(p,"Draft",{round=current.roundId,mode=mode,size=training or #group,bots=training~=nil})
		else
			p.Neutral = true
			p:SetAttribute("TeamId",nil)
			p:SetAttribute("Spectating",true)
			Village.release(p)
			p:SetAttribute("QueueStatus","Busy")
		end
	end
	syncCounts()
	publishLobby()
end

-- Studio commands and isolated QA scenes may start without a teleport ticket.
-- Use the same bounded match construction as the ordinary queue.
function TeamService.SetLobbyMode(player: Player, mode: unknown): boolean
	local members = roster
	if not game:GetService("RunService"):IsStudio() or not members or members.locked or visitors[1] ~= player then return false end
	for _, card in Battlefields.Cards do
		if card.Id == mode then
			members.mode = card.Id
			publishLobby()
			return true
		end
	end
	return false
end

function TeamService.StartLobby(player: Player): boolean
	local members = roster
	if not game:GetService("RunService"):IsStudio() or not members or members.locked or visitors[1] ~= player then return false end
	startGroup(members.mode,visitors,workspace:GetAttribute("TrainingSize") :: number?)
	return TeamService.LobbyStarted()
end

function TeamService.AttachLobby(parent: Folder)
	if not Mode.RequiresHeroSelection() then return end
	local folder = Instance.new("Folder")
	folder.Name = "HostLobby"
	lobby = folder
	Village.attach(folder,startGroup)
	publishLobby()
	folder.Parent = parent
end

function TeamService.Eliminate(id: string)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("TeamId") == id then
			player:SetAttribute("Eliminated", true); invalidateCharacter(player)
		end
	end
end
function TeamService.Finish()
	for player in pending do
		if not player:GetAttribute("InVillage") then pending[player] = nil end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InVillage") then continue end
		player:SetAttribute("RespawnAt", nil)
		local character = player.Character
		if character then
			character:SetAttribute("CombatDisabled", true)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid:Move(Vector3.zero); humanoid.WalkSpeed = 0; humanoid.JumpPower = 0; humanoid.JumpHeight = 0 end
		end
	end
end
-- Load the account's appearance only for a public village spawn. A failed
-- avatar request must not block joining or leave costume parts on the next rig.
local function spawnCharacter(player: Player)
	if player:GetAttribute("InVillage") and player.UserId > 0 and not player:GetAttribute("QueueStatus") then
		local ok, description = pcall(function() return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId) end)
		if player.Parent ~= Players or not player:GetAttribute("InVillage") then
			if ok then description:Destroy() end
			return
		end
		if ok then
			local applied = pcall(function() player:LoadCharacterWithHumanoidDescriptionAsync(description) end)
			description:Destroy()
			if applied then return end
		end
	end
	player:LoadCharacterAsync()
end

-- Player.Presence arrived after the repository's offline API definitions.
function TeamService.Loaded(player: Player): boolean
	return (player :: any).Presence == (Enum :: any).PlayerPresence.Connected
end

function TeamService.Update(now: number)
	local current = state; if not current then return end
	-- Fill vacated lobby slots deterministically. A locked round accepts only its
	-- original members on reconnect; new arrivals spectate for the remainder of this match.
	if not Mode.RequiresHeroSelection() and (current.phase == "WaitingForPlayers" or current.phase == "SelectingHeroes" or current.phase == "Preparing") then
		local waiting = Players:GetPlayers()
		table.sort(waiting, function(a: Player, b: Player) return a.UserId < b.UserId end)
		for _, player in waiting do
			if TeamService.Count() >= #current.order * Mode.TeamCapacity() then break end
			if player:GetAttribute("Spectating") == true then add(player) end
		end
	end
	if lobby and not TeamService.LobbyStarted() and current.phase == "WaitingForPlayers" then Village.update(now) end
	for player, due in pending do
		if now >= due and not loading[player] and TeamService.Loaded(player) then
			pending[player] = nil
			if not canSpawn(player) then continue end
			local epoch = current.roundId
			loading[player] = epoch
			task.spawn(function()
				local ok, message = pcall(function() spawnCharacter(player) end)
				loading[player] = nil
				if not ok then warn("[Teams] Character load failed: " .. tostring(message)) end
				if epoch ~= current.roundId then
					local model = player.Character
					if model and model:GetAttribute("RoundId") == epoch then model:Destroy(); player.Character = nil end
					if canSpawn(player) then pending[player] = workspace:GetServerTimeNow() end
				elseif not canSpawn(player) then invalidateCharacter(player)
				elseif not ok then pending[player] = workspace:GetServerTimeNow() + 2 end
			end)
		end
	end
end
function TeamService.Start(match: Rules.State, arena: Folder, arrivals: {Player}?)
	if state then return end; state = match; map = arena; resetRound = match.roundId
	roster = Roster.new(match.order, Mode.TeamCapacity())
	Players.CharacterAutoLoads = false
	if Mode.RequiresHeroSelection() then Village.init() end
	for _, name in { "SurvivalHeroes", "SurvivalMinions" } do
		if not Physics:IsCollisionGroupRegistered(name) then Physics:RegisterCollisionGroup(name) end
	end
	-- Lane units body-block heroes. SummonCollision configures pet and clone groups.
	Physics:CollisionGroupSetCollidable("SurvivalHeroes", "SurvivalMinions", true)
	for _, definition in Config.Teams do
		local existing = Teams:FindFirstChild(definition.Id)
		assert(not existing or existing:IsA("Team"), "Team name occupied")
		local team = (existing or Instance.new("Team")) :: Team
		team.Name = definition.Id; team.TeamColor = BrickColor.new(definition.Color); team.AutoAssignable = false
		team.Parent = Teams; teams[definition.Id] = team
	end
	Players.PlayerAdded:Connect(function(player)
		-- Roblox does not guarantee an ordering across service listeners.
		-- Hero choice, stats, and the profile must be bound before we consume a ticket.
		task.defer(function()
			if player.Parent == Players and not connections[player] then add(player) end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local index = table.find(visitors,player)
		if index then table.remove(visitors,index) end
		-- A rejected second arrival is a visitor. Its PlayerRemoving can run
		-- after the original account has already reclaimed its combat seat.
		local ownsSeat = connections[player] ~= nil and player:GetAttribute("Spectating") ~= true
		if ownsSeat then TeamService.Disconnect(player) end
		if ownsSeat and Mode.Layout().id=="Arena" then
			local side=match.teams[A.team(player.UserId)]
			if side then side.active=false end
		end
		local wasAssigned = ownsSeat and roster ~= nil and Roster.teamOf(roster, player.UserId) ~= nil
		if ownsSeat and roster then
			-- Reserved members were detached by Disconnect before profile teardown.
			if not Mode.RequiresHeroSelection() and match.phase == "InProgress" then
				Roster.leave(roster,player.UserId,math.huge)
			else
				Roster.leave(roster,player.UserId)
			end
		end
		publishLobby()
		if not Mode.RequiresHeroSelection() and wasAssigned and (match.phase == "Preparing" or match.phase == "SelectingHeroes") then
			match.phase = "WaitingForPlayers"; match.preparationEnds = 0
		end
		syncCounts()
		pending[player] = nil
		if deaths[player] then deaths[player]:Disconnect(); deaths[player] = nil end
		if descendants[player] then descendants[player]:Disconnect(); descendants[player] = nil end
		local active = connections[player]
		if active then for _, connection in active do connection:Disconnect() end end
		connections[player] = nil
	end)
	for _, player in arrivals or Players:GetPlayers() do
		if player.Parent == Players then add(player) end
	end
end
function TeamService.LeaveResults(player: Player, action: string)
	local members = assert(roster)
	local member = members.members[player.UserId]
	if not member or not member.connected then return end
	local mode, size = members.mode, expectedPlayers
	Roster.leave(members,player.UserId)
	player.Neutral = true
	player:SetAttribute("Spectating",true)
	player:SetAttribute("TeamId",nil)
	player:SetAttribute("ReplayVoted",nil)
	player:SetAttribute("HeroChosenRound",nil)
	if deaths[player] then deaths[player]:Disconnect(); deaths[player] = nil end
	if descendants[player] then descendants[player]:Disconnect(); descendants[player] = nil end
	local character = player.Character
	if character then character:Destroy(); player.Character = nil end
	Village.exit(player,{action=action,mode=mode,size=size,side=member.teamId})
	pending[player] = workspace:GetServerTimeNow()
	publishLobby()
end

function TeamService.Reset(roundId: number, replay: boolean?)
	local current = state; assert(current and current.roundId == roundId)
	if roundId <= resetRound then return end; resetRound = roundId
	local previous=roster
	local training = workspace:GetAttribute("TrainingSize") :: number?
	table.clear(snapshots)
	expectedPlayers = 0
	workspace:SetAttribute("TrainingSize",nil)
	local returning: {Player} = {}
	table.clear(visitors)
	table.clear(pending); roster = Roster.new(current.order, Mode.TeamCapacity())
	for _, team in current.teams do team.count = 0 end
	local players = Players:GetPlayers()
	table.sort(players, function(a: Player, b: Player)
		local first=previous and previous.members[a.UserId]
		local second=previous and previous.members[b.UserId]
		if first and second then return first.arrival<second.arrival end
		if first or second then return first~=nil end
		return a.UserId<b.UserId
	end)
	for _, player in players do
		player:SetAttribute("RespawnAt", nil)
		if deaths[player] then deaths[player]:Disconnect(); deaths[player] = nil end
		if descendants[player] then descendants[player]:Disconnect(); descendants[player] = nil end
		local character = player.Character
		if character then character:SetAttribute("CombatDisabled", true); character:Destroy(); player.Character = nil end
		player:SetAttribute("RoundId", roundId)
		player:SetAttribute("HeroChosenRound",nil)
		for _,key in {"DraftReadyRound","DraftHighlight","ReplayVoted","HeroSpawnReady"} do
			player:SetAttribute(key,nil)
		end
		if replay and previous and Roster.teamOf(previous,player.UserId) then table.insert(returning,player) end
		add(player)
	end
	if replay and previous and #returning > 0 then startGroup(previous.mode,returning,training) end
end
function TeamService.Host():Player?
	if visitors[1] and not TeamService.LobbyStarted() then return visitors[1] end
	local id=if roster then Roster.host(roster) else nil
	return if id then Players:GetPlayerByUserId(id) else nil
end
return TeamService
