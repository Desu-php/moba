--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local KunaiSlow=require(script.Parent.KunaiSlow)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.CombatConfig)
local Debug = require(Shared.Config.DebugConfig)
local Protocol = require(Shared.Combat.CombatProtocol)
local State = require(Shared.Combat.CombatState)
local Fighters = require(script.Parent.FighterStateService)
local Query = require(Shared.Combat.MeleeQuery)
local History = require(script.Parent.MeleeHistory)
local Knockback = require(script.Parent.KnockbackService)
local AttackRules = require(Shared.Combat.BasicAttackRules)
local RequestLimiter = require(script.Parent.RequestLimiter)
local Damage = require(script.Parent.DamageService)
local Sleep = require(script.Parent.NarutoSleepService)
local Stats = require(script.Parent.CharacterStatsService)
local Structures = require(Shared.Game.StructureRules)
local Teams = require(script.Parent.TeamService)
local RoundProtocol = require(Shared.Game.RoundProtocol)

local Strike = require(script.Parent.MeleeStrike)
-- Buffer and attack objects are the lifetime of their target snapshots. A
-- stun, respawn or profile change clears those objects in FighterStateService.
local inputs: {[State.Buffer]: Strike.Intent} = setmetatable({}, {__mode="k"}) :: any
local strikes: {[State.Attack]: Strike.Strike} = setmetatable({}, {__mode="k"}) :: any
type Session = { bucket: RequestLimiter.Bucket, lastRequestId: number, lastRejectAt: number }
local KuramaSwipe=require(script.Parent.KuramaSwipeService)
local KuramaShape=require(Shared.Config.KuramaAvatarConfig)
type Sweep={id:number,phase:number,origin:CFrame,seen:{[Humanoid]:boolean}}
local sweeps:{[Model]:Sweep}=setmetatable({}, {__mode="k"})
-- AttackStarted: a swing committed, with its locked target if any.
-- AttackLanded: the swing connected with a target, by damage or by a
-- prepared technique that replaced it. On-hit procs belong here.
local CombatService = { AttackStarted = Instance.new("BindableEvent"), AttackLanded = Instance.new("BindableEvent") }
-- A prepared melee technique may replace the ordinary strike after the server
-- has verified contact. It must never consume itself merely on attack intent.
local heroHits:{[string]:(Fighters.Fighter,Model,number)->()}={}
local heroContacts:{[string]:(Fighters.Fighter,Model)->boolean}={}
local heroGuards:{[string]:(Fighters.Fighter)->boolean}={}
function CombatService.SetHeroHandlers(id:string,contact:(Fighters.Fighter,Model)->boolean,guard:(Fighters.Fighter)->boolean,hit:((Fighters.Fighter,Model,number)->())?)
 heroContacts[id]=contact;heroGuards[id]=guard;heroHits[id]=hit
end
local contactHandler: ((Fighters.Fighter, Model) -> boolean)? = nil
local attackGuard: ((Fighters.Fighter) -> boolean)? = nil
function CombatService.SetAttackGuard(guard: (Fighters.Fighter) -> boolean) attackGuard=guard end
function CombatService.SetContactHandler(handler: (Fighters.Fighter, Model) -> boolean)
	contactHandler = handler
end
local sessions: { [Player]: Session } = {}
local eventRemote: RemoteEvent? = nil
local started = false

-- Only the owning client reconciles State. Other views read replicated attributes.
local function sendOwnerState(fighter: Fighters.Fighter)
	local remote, player = eventRemote, fighter.player
	if remote and player and player.Parent == Players and player.Character == fighter.character then
		Metrics.calls+=1; remote:FireClient(player, { kind = "State", snapshot = Fighters.Snapshot(fighter) })
	end
end

local function reject(player: Player, requestId: number, character: Model?, reason: string)
	local remote = eventRemote
	if not remote then return end
	local fighter = if character then Fighters.Get(character) else nil
	Metrics.calls+=1; remote:FireClient(player, {
		kind = "Rejected", requestId = requestId, character = character, reason = reason,
		snapshot = if fighter then Fighters.Snapshot(fighter) else nil,
	})
end

local function announceStart(fighter: Fighters.Fighter, strike: Strike.Strike)
	if fighter.character:GetAttribute("ArenaShield") then fighter.character:SetAttribute("ArenaShield",nil) end
	local attack = assert(fighter.logic.active)
	local remote = assert(eventRemote)
	local character = fighter.character
	local first = strike.targets[1]
	local model = if first then first.Parent :: Model else nil
	strikes[attack] = strike
	fighter.attackLifeId = character:GetAttribute("LifeId")
	fighter.attackRoundId = character:GetAttribute("RoundId")
	fighter.attackProfileId = fighter.profileId
	fighter.swingTarget = if strike.locked then strike.locked.model else nil
	local direction = Strike.direction(fighter, strike)
	fighter.swingDirection = direction
	character:SetAttribute("CombatSwingDirection", direction)
	local focus = character:FindFirstChild("MeleeFocus") :: ObjectValue?
	if not focus and fighter.profile.MeleeStyle ~= "" then
		focus = Instance.new("ObjectValue")
		focus.Name = "MeleeFocus"
		focus.Parent = character
	end
	if focus then focus.Value = fighter.swingTarget end

	-- Wake is a committed friendly interaction and spends the entire swing.
	local wakeOnly = model ~= nil and Sleep.TryWakeAlly(character, model)
	fighter.wakeOnlyAttackId = if wakeOnly then attack.id else nil
	Fighters.Publish(fighter)
	for _, hp in strike.targets do
		local target = hp.Parent
		if target and target:IsA("Model") and Damage.CanDamage(character, target) then
			Damage.NotifyAttackAttempt(character, target)
		end
	end
	if not wakeOnly then CombatService.AttackStarted:Fire(fighter, model) end
	Metrics.calls += 1
	remote:FireAllClients({kind="Started", snapshot=Fighters.Snapshot(fighter), attack=attack})
	if Debug.LogCombat then
		print(string.format("[Combat] %s M1-%d request=%d", character.Name, attack.step, attack.requestId))
	end
end

local function canAttack(fighter: Fighters.Fighter): boolean
	return fighter.character:IsDescendantOf(Workspace)
		and (not attackGuard or attackGuard(fighter))
        and (not heroGuards[tostring(fighter.character:GetAttribute("HeroId"))] or heroGuards[tostring(fighter.character:GetAttribute("HeroId"))](fighter))
		and Damage.CanUseBasicAttack(fighter.character)
		and Damage.CanAct(fighter.character) and not fighter.character:GetAttribute("NagatoSheltered")
		and ((fighter.character:GetAttribute("SoulChannelUntil") or 0) :: number) <= Workspace:GetServerTimeNow()
		and not (fighter.sleep and fighter.sleep.active)
		and ((fighter.character:GetAttribute("NarutoPausedUntil") or 0) :: number) <= Workspace:GetServerTimeNow()
		and (fighter.character:GetAttribute("AbilityId") == nil or fighter.character:GetAttribute("AbilityId") == "")
		and fighter.humanoid.Health > 0
		and fighter.humanoid:GetState() ~= Enum.HumanoidStateType.Dead
		and fighter.root:IsDescendantOf(fighter.character)
		and not fighter.root.Anchored
		and Query.IsFiniteCFrame(fighter.root.CFrame)
end

function CombatService.CanThrow(character: Model): boolean
 local fighter = Fighters.GetOrCreate(character)
 return fighter ~= nil and canAttack(fighter)
end

local Equipment=require(script.Parent.EquipmentEffects)
local function attackSpeed(fighter: Fighters.Fighter): number
	local stats = Stats.GetForModel(fighter.character)
	local poison=(fighter.character:GetAttribute("SnakePoisonUntil") or 0) :: number
	local mini=(fighter.character:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number
	return (if require(game.ReplicatedStorage.Shared.Game.ArenaRules).active(fighter.character,4,Workspace:GetServerTimeNow()) then 1.25 else 1)*((fighter.character:GetAttribute("MistAttackRate") or 1) :: number)*(if fighter.character:GetAttribute("ZabuzaDemon") then 1.4 else 1)*(if ((fighter.character:GetAttribute("GuyFlurryUntil") or 0) :: number)>Workspace:GetServerTimeNow() then 4 else 1)*KunaiSlow.multiplier(fighter.character,Workspace:GetServerTimeNow())*AttackRules.speed(fighter.profile, if stats then stats.Agility else 0,if stats then Equipment.tempo(fighter.character,fighter.humanoid,stats.Tempo,Workspace:GetServerTimeNow()) else 0)*(if ((fighter.character:GetAttribute("ChibakuSlowUntil") or 0) :: number)>Workspace:GetServerTimeNow() then .6 else 1)*(if mini>Workspace:GetServerTimeNow() then .6 else 1)*(if poison>Workspace:GetServerTimeNow() then (fighter.character:GetAttribute("SnakePoisonAttack") or 1) :: number else 1)
end

-- Validate the clock first, then resolve the selected actor and reserve the
-- actual swing. A missed target before commitment never consumes recovery.
local function requestAttack(fighter: Fighters.Fighter, intent: Strike.Intent, now: number, requestId: number): (string, string?)
	local state, profile = fighter.logic, fighter.profile
	local gate, reason = State.Gate(state, profile, now)
	if gate == "Rejected" then return gate, reason end
	local strike: Strike.Strike? = nil
	if gate == "Ready" then
		local step = AttackRules.nextStep(profile.MeleeStyle, state.step, state.nextAttackAt, now)
		strike = Strike.select(fighter, intent, step)
		if not strike then return "Rejected", "OutOfReach" end
	end
	local result, failure = State.Request(state, profile, now, requestId, attackSpeed(fighter))
	if result == "Buffered" then
		inputs[assert(state.buffered)] = intent
	elseif result == "Started" then
		announceStart(fighter, assert(strike))
	end
	return result, failure
end

-- Bots supply an intent only. Contact, damage and recovery use the hero swing.
function CombatService.BotAttack(fighter: Fighters.Fighter, target: Model, now: number): boolean
	if fighter.player or not fighter.character:GetAttribute("TrainingBotId") or not canAttack(fighter)
		or State.Gate(fighter.logic, fighter.profile, now) ~= "Ready" then return false end
	local delta = (target:GetPivot().Position - fighter.root.Position) * Vector3.new(1,0,1)
	local heading = if delta.Magnitude > .01 then delta.Unit else fighter.root.CFrame.LookVector
	local aim: Protocol.Aim = {heading=heading, target=target, mode="Auto"}
	local intent = Strike.capture(fighter, aim)
	if not intent or requestAttack(fighter, intent, now, fighter.logic.attackSerial+1) ~= "Started" then return false end
	fighter.humanoid:Move(Vector3.zero)
	fighter.root.CFrame = CFrame.lookAlong(fighter.root.Position, heading)
	return true
end

-- Only the server determines hit, reach, position, damage and timing.
function CombatService.TryAttack(player: Player, ...: any): string
	if player.Parent ~= Players then return "Rejected" end
	local now = Workspace:GetServerTimeNow()
	local session = sessions[player]
	if not session then
		session = {
			bucket = RequestLimiter.new(Config.RemoteLimit.Burst, Config.RemoteLimit.RequestsPerSecond, now),
			lastRequestId = 0, lastRejectAt = 0,
		}
		sessions[player] = session
	end
	local allowed = RequestLimiter.Consume(session.bucket, now)
	local requestId, characterValue, heading, mode, target = ...
	local validId = typeof(requestId) == "number" and requestId == requestId
		and requestId >= 1 and requestId <= Config.MaxRequestId and requestId % 1 == 0
	if not validId then return "Rejected" end
	if not allowed then
		if now - session.lastRejectAt >= Config.RemoteLimit.RejectReplyInterval then
			session.lastRejectAt = now
			reject(player, requestId, player.Character, "RateLimited")
		end
		return "Rejected"
	end
	local count = select("#", ...)
	local aim = if count == 4 or count == 5 then Protocol.decodeAim(heading, mode, target) else nil
	if (count ~= 2 and not aim) or typeof(characterValue) ~= "Instance" then
		reject(player, requestId, player.Character, "Malformed")
		return "Rejected"
	end
	local character = characterValue :: Instance
	if not character:IsA("Model") or character ~= player.Character then
		reject(player, requestId, player.Character, "Malformed")
		return "Rejected"
	end
	if requestId <= session.lastRequestId then
		reject(player, requestId, character, "Replay")
		return "Rejected"
	end
	session.lastRequestId = requestId
	local fighter = Fighters.GetOrCreate(character)
	if not fighter or not canAttack(fighter) then
		reject(player, requestId, character, "Unavailable")
		return "Rejected"
	end
	Fighters.Update(fighter, now)
	local intent = Strike.capture(fighter, aim)
	if not intent then
		reject(player, requestId, character, "OutOfReach")
		return "Rejected"
	end
	local result, reason = requestAttack(fighter, intent, now, requestId)
	if result == "Rejected" and reason == "OutOfReach" and Strike.awaitApproach(fighter, intent) then
		-- Use the existing single input slot and the same request id. Only
		-- the normal reach check on expiry can start the attack or spend its
		-- cooldown. Heartbeat never requeues a failed attempt.
		local buffer = {requestId=requestId, dueAt=now + Config.ViewDelay/2, expiresAt=now + Config.ViewDelay}
		fighter.logic.buffered = buffer
		inputs[buffer] = intent
		return "Buffered"
	end
	if result == "Buffered" then
		local remote = eventRemote
		if remote then Metrics.calls+=1; remote:FireClient(player, { kind = "Buffered", requestId = requestId, snapshot = Fighters.Snapshot(fighter) }) end
	elseif result == "Rejected" then
		reject(player, requestId, character, reason or "Unavailable")
	end
	return result
end

local function resolveHit(fighter: Fighters.Fighter, attack: State.Attack, swept: {Humanoid}?, seen: {[Humanoid]:boolean}?)
	-- This committed swing already woke its one ally at attack-start. It must not
	-- retarget an enemy at impact or consume a held Rasengan/offensive proc.
	if fighter.wakeOnlyAttackId==attack.id then return end
	if Fighters.Get(fighter.character) ~= fighter
		or fighter.attackLifeId ~= fighter.character:GetAttribute("LifeId")
		or fighter.attackRoundId ~= fighter.character:GetAttribute("RoundId")
		or fighter.attackProfileId ~= fighter.profileId
		or not canAttack(fighter) then return end
	local profile = fighter.profile
	local strike = strikes[attack]
	if not strike then return end
	local targets: {Humanoid}
	local box, size = fighter.root.CFrame, Vector3.zero
	local contacts: {[Humanoid]: Vector3} = {}
	if swept then
		-- The animated paw already performed its own geometry and sight tests.
		targets = swept
	else
		targets, box, size, contacts = Strike.contact(fighter, strike, Workspace:GetServerTimeNow())
		if profile.ContactWindow > 0 and not strike.tracked then
			if #targets == 0 then return end
			attack.hitClaimed = true
		end
	end
	local hits = {}
	local stats = Stats.GetForModel(fighter.character)
	local multiplier = if stats then stats.AttackDamageMultiplier else 1
	for _, humanoid in targets do
  if seen and seen[humanoid] then continue end
  if seen then seen[humanoid]=true end
		local character = humanoid.Parent
		if not character or not character:IsA("Model") then continue end
		local isStructure = Structures.isStructure(character:GetAttribute("EntityKind"))
		if character:GetAttribute("EntityKind") == "WatchBell" then
			Damage.ApplyAttack(fighter.character,humanoid,1)
			continue
		end
		local victim = if isStructure then nil else Fighters.GetOrCreate(character)
		if not isStructure and not victim then continue end
		local handler = heroContacts[tostring(fighter.character:GetAttribute("HeroId"))] or contactHandler
		if handler and handler(fighter, character) then
			-- A prepared technique replaced this strike. It still connected.
			CombatService.AttackLanded:Fire(fighter, character)
			continue
		end
		local weaponRoll=AttackRules.roll(profile.DamageDice,profile.DamageSides,math.random)
		local move = AttackRules.strike(profile.MeleeStyle, attack.step)
		local power = if not move then 1 elseif isStructure then move.interval else move.power
		local damage = profile.Damage * multiplier + weaponRoll + (if stats then stats.AttackDamageBonus else 0)
		local demonCrit = if not isStructure and fighter.character:GetAttribute("ZabuzaDemon") then math.random()<.2 else false
		if demonCrit then power*=2.2 end
		local dealt = Damage.ApplyAttack(fighter.character, humanoid, damage * power, demonCrit)
		-- Only confirmed server damage is a hit.
		if dealt <= 0 then continue end
		local confirmed=heroHits[tostring(fighter.character:GetAttribute("HeroId"))]
		if confirmed and not isStructure then confirmed(fighter,character,dealt) end
		CombatService.AttackLanded:Fire(fighter, character)
		if move and not isStructure then
			character:SetAttribute("MeleeHitDirection", fighter.swingDirection)
			character:SetAttribute("MeleeHitAt", Workspace:GetServerTimeNow())
		end
		if move and move.key == "PowerKick" and victim and not victim.root.Anchored and humanoid.Health > 0 then
			local pushed = victim
			local facing = fighter.swingDirection or fighter.root.CFrame.LookVector
			Fighters.LeaseNetworkOwnership(pushed, Workspace:GetServerTimeNow() + .18)
			Knockback.Kick(fighter.character, pushed.root, facing, function()
				return Fighters.Get(character) == pushed and Damage.CanDamage(fighter.character, character)
			end)
		end
		if fighter.profileId=="Kurama" and not isStructure then
			local away=(character:GetPivot().Position-fighter.root.Position)*Vector3.new(1,0,1)
			character:SetAttribute("PawHitDirection",if away.Magnitude>.01 then away.Unit else fighter.root.CFrame.LookVector)
			character:SetAttribute("PawHitAt",Workspace:GetServerTimeNow())
		end
		local position = contacts[humanoid] or character:GetPivot().Position
		table.insert(hits, { character = character, position = position })
	end
	local remote = eventRemote
	if remote then
		Metrics.calls+=1; remote:FireAllClients({
			kind = "Hit", snapshot = Fighters.Snapshot(fighter), attackId = attack.id,
			step = attack.step, hits = hits,
			-- Only a failed contact on a committed single target is a miss.
			-- A prepared technique or an absorbed hit can leave hits empty too.
			missed = if strike.tracked and not swept and #targets == 0 then true else nil,
			hitboxCFrame = if Debug.DebugHitboxes then box else nil,
			hitboxSize = if Debug.DebugHitboxes then size else nil,
		})
	end
end

local function heartbeat()
	local now = Workspace:GetServerTimeNow()
	for character, fighter in Fighters.GetAll() do
		if not character:IsDescendantOf(Workspace) then
			Fighters.Remove(character)
			continue
		end
		if fighter.player or character:GetAttribute("EntityKind") == "Hero" then
			History.record(character, fighter.root, now)
		end
		Fighters.Update(fighter, now)
		local active = fighter.logic.active
		if not active and not fighter.logic.buffered and fighter.profileId~="Kurama" then continue end
		-- A locked swing resolves once at impact against its target. A free
		-- swing samples its physical volume through the contact window.
		local locked = if active then strikes[active] else nil
		local window = if locked and locked.tracked then 0 else fighter.profile.ContactWindow
		local attack = if window > 0 then State.ContactSample(fighter.logic, now, window) else State.ClaimHit(fighter.logic, now)
		if fighter.profileId=="Kurama" then
   local current=fighter.logic.active
   if current and fighter.logic.mode=="Attacking" then
    local sweep=sweeps[character]
    local frame=if fighter.swingDirection then CFrame.lookAlong(fighter.root.Position,fighter.swingDirection) else fighter.root.CFrame
    if not sweep or sweep.id~=current.id then sweep={id=current.id,phase=0,origin=frame,seen={}};sweeps[character]=sweep end
    local phase=math.clamp((now-current.startedAt)/(current.endsAt-current.startedAt),0,1)
    if phase>=KuramaShape.SwipeStart and sweep.phase<=KuramaShape.SwipeEnd then
     local targets=KuramaSwipe.Targets(character,frame,sweep.origin,sweep.phase,phase,current.id,now)
     if #targets>0 then resolveHit(fighter,current,targets,sweep.seen) end
    end
    sweep.phase=phase;sweep.origin=frame
   else sweeps[character]=nil end
  elseif attack then sweeps[character]=nil;resolveHit(fighter, attack) end
		local buffer = fighter.logic.buffered
		local requestId, valid = State.TakeBuffer(fighter.logic, now)
		if requestId and buffer then
			local intent = inputs[buffer]
			inputs[buffer] = nil
			if valid and intent and canAttack(fighter) then
				local result, reason = requestAttack(fighter, intent, now, requestId)
				if result == "Rejected" and fighter.player then
					reject(fighter.player, requestId, character, reason or "Unavailable")
				end
			elseif fighter.player then
				reject(fighter.player, requestId, character, "BufferExpired")
			end
		end
	end
end

-- Trusted server callers use TryAttack; network callers must carry the round.
function CombatService.HandleRequest(player: Player, ...: any): string
	local match = Teams.GetState()
	if not match then return CombatService.TryAttack(player, ...) end
	local args = table.pack(...)
	if not RoundProtocol.accepts(match.roundId, args[args.n]) then return "Rejected" end
	return CombatService.TryAttack(player, table.unpack(args, 1, args.n - 1))
end
function CombatService.Start()
	if started then return end
	local existingFolder = ReplicatedStorage:FindFirstChild(Protocol.FolderName)
	assert(not existingFolder or existingFolder:IsA("Folder"), "CombatRemotes must be a Folder")
	local folder = existingFolder or Instance.new("Folder")
	folder.Name = Protocol.FolderName
	local function makeRemote(name: string): RemoteEvent
		local existing = folder:FindFirstChild(name)
		assert(not existing or existing:IsA("RemoteEvent"), name .. " must be a RemoteEvent")
		local remote = (existing or Instance.new("RemoteEvent")) :: RemoteEvent
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	local request = makeRemote(Protocol.BasicAttackName)
	eventRemote = makeRemote(Protocol.EventName)
	request.OnServerEvent:Connect(function(player: Player, ...: any)
		CombatService.HandleRequest(player, ...)
	end)
	Players.PlayerRemoving:Connect(function(player: Player) sessions[player] = nil end)
	Fighters.Changed.Event:Connect(sendOwnerState)
	Fighters.Start()
	RunService.Heartbeat:Connect(function()
		debug.profilebegin("Combat.Fighters")
		local start=os.clock()
		heartbeat()
		Metrics.combat=math.max(Metrics.combat,(os.clock()-start)*1000)
		debug.profileend()
	end)
	started = true
	folder.Parent = ReplicatedStorage
end

return CombatService
