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

type Intent = { heroes: boolean, continuing: boolean, pin: Model?, heading: Vector3?, cursor: Model? }
type Aim = { intent: Intent, start: Vector3, facing: Vector3, tracking: boolean, ping: number, step: Vector3?, from: Vector3, targetLife: any }
local aims: {[State.Attack]: Aim} = setmetatable({}, {__mode = "k"}) :: any
type Session = { buffered: Intent?, bucket: RequestLimiter.Bucket, lastRequestId: number, lastRejectAt: number }
local KuramaSwipe=require(script.Parent.KuramaSwipeService)
local KuramaShape=require(Shared.Config.KuramaAvatarConfig)
type Sweep={id:number,phase:number,origin:CFrame,seen:{[Humanoid]:boolean}}
local sweeps:{[Model]:Sweep}=setmetatable({}, {__mode="k"})
local CombatService = { AttackStarted = Instance.new("BindableEvent") }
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

local function canTarget(fighter: Fighters.Fighter, target: Model): boolean
	return Damage.CanDamage(fighter.character, target) or Sleep.CanWakeAlly(fighter.character, target)
end

local function commitDirection(fighter: Fighters.Fighter, origin: CFrame, target: Model?, contact: Vector3?): Vector3?
	local endpoint: Vector3? = nil
	local root = fighter.root
	local facing = origin.LookVector * Vector3.new(1,0,1)
	if facing.Magnitude < .001 then return nil end
	facing = facing.Unit
	local part = if target then target:FindFirstChild("HumanoidRootPart") else nil
	if target and part and part:IsA("BasePart") and not Structures.isStructure(target:GetAttribute("EntityKind"))
		and not target:GetAttribute("NativeAoda") and not Sleep.CanWakeAlly(fighter.character, target) then
		local position = contact or part.Position
		local point = origin:PointToObjectSpace(position)
		if AttackRules.inAssistCone(point.X, -point.Z, point.Y, fighter.profile.MaxTargetDistance) then
			local delta = (position - root.Position) * Vector3.new(1,0,1)
			local localVelocity = origin:VectorToObjectSpace(part.AssemblyLinearVelocity)
			local active = fighter.logic.active
			local windup = if active then active.hitAt - active.startedAt else 0
			local standard = fighter.profile.MaxTargetDistance <= 6
			local edge = -point.Z * math.tan(math.rad(if standard then AttackRules.AssistAngle else 30))
			local lateral = math.clamp(point.X + math.clamp(localVelocity.X * windup, -1.25, 1.25), -edge, edge)
			local aim = origin:VectorToWorldSpace(Vector3.new(lateral, 0, point.Z)) * Vector3.new(1,0,1)
			if aim.Magnitude > .001 then facing = aim.Unit end
			local distance = math.clamp(delta.Magnitude - 3.7, 0, if standard then AttackRules.MaxStep else 1.75)
			if distance > .01 and fighter.humanoid.WalkSpeed > 0 and fighter.humanoid.FloorMaterial ~= Enum.Material.Air then
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = {fighter.character}
				params.RespectCanCollide = true
				params.CollisionGroup = root.CollisionGroup
				local wall = Workspace:Blockcast(root.CFrame, root.Size, facing * distance, params)
				if wall then distance = math.clamp(wall.Distance - .12, 0, distance) end
				local endAt = root.Position + facing * distance
				if Workspace:Raycast(endAt, -Vector3.yAxis * (fighter.humanoid.HipHeight + root.Size.Y/2 + .65), params) then
					endpoint = endAt
				end
			end
		end
	end
	fighter.swingDirection = facing
	fighter.character:SetAttribute("CombatSwingDirection", facing)
	return endpoint
end

-- Track only the chosen opponent, within both the initial view and the
-- committed swing. A dash behind the attacker cannot rotate the hitbox.
local function track(fighter: Fighters.Fighter, aim: Aim)
	local target = fighter.swingTarget
	local part = if target then target:FindFirstChild("HumanoidRootPart") else nil
	if not target or not part or not part:IsA("BasePart") or not Damage.CanDamage(fighter.character, target) then return end
	local delta = (part.Position - fighter.root.Position) * Vector3.new(1, 0, 1)
	if delta.Magnitude < .01 or delta.Magnitude > AttackRules.assistReach(fighter.profile.MaxTargetDistance) then return end
	local direction = delta.Unit
	if direction:Dot(aim.start) < math.cos(math.rad(AttackRules.AssistAngle))
		or direction:Dot(aim.facing) < math.cos(math.rad(AttackRules.TrackingAngle)) then return end
	if fighter.swingDirection and direction:Dot(fighter.swingDirection) > .9994 then return end
	fighter.swingDirection = direction
	fighter.character:SetAttribute("CombatSwingDirection", direction)
end

local function announceStart(fighter: Fighters.Fighter, intent: Intent)
	local attack, remote = fighter.logic.active, eventRemote
	if not attack or not remote then return end
	Fighters.Publish(fighter)
	fighter.attackLifeId = fighter.character:GetAttribute("LifeId")
	fighter.attackRoundId = fighter.character:GetAttribute("RoundId")
	fighter.attackProfileId = fighter.profileId
	fighter.wakeOnlyAttackId=nil
	local assisted = fighter.profile.MeleeStyle ~= ""
	local standard = assisted and fighter.profile.MaxTargetDistance <= 6
	local previous = if standard then intent.continuing else attack.step > 1
	local preferred = if previous then fighter.swingTarget else nil
	-- A click can reach the server before the matching physics rotation.
	-- Only the heading is sampled at input time, even for a buffered swing.
	local origin = if intent.heading then CFrame.lookAlong(fighter.root.Position, intent.heading) else fighter.root.CFrame
	local start = origin.LookVector
	local candidates: {Humanoid}
	local contact: Vector3? = nil
	if assisted then
		local target, point = Query.Acquire(fighter.character, fighter.root, fighter.profile, function(model)
			if standard and intent.heroes then
				return model:GetAttribute("EntityKind") == "Hero" and (not intent.pin or model == intent.pin)
					and Damage.CanDamage(fighter.character, model)
			end
			return canTarget(fighter, model)
		end, Damage.IsGuardedBy, preferred, origin, intent.cursor)
		contact = point
		candidates = if target then {target} else {}
	else
		candidates = Query.GetTargets(fighter.character, fighter.root, fighter.profile, function(target)
			return canTarget(fighter, target)
		end, Damage.IsGuardedBy, origin, false, nil, intent.cursor)
	end
	local first = candidates[1]
	local model = if first then first.Parent :: Model else nil
	local singleHover = fighter.profile.MaxTargets == 1 and model == intent.cursor
	fighter.swingTarget = if assisted or singleHover then model else nil
	fighter.swingDirection = if not assisted then intent.heading else nil
	fighter.character:SetAttribute("CombatSwingDirection", fighter.swingDirection)
	local approachEnd = if assisted then commitDirection(fighter, origin, model, contact) else nil
	if standard then
		local tracking = model ~= nil and contact == nil and not Structures.isStructure(model:GetAttribute("EntityKind"))
			and not model:GetAttribute("CombatBodyRadius") and not Sleep.CanWakeAlly(fighter.character, model)
		aims[attack] = {
			intent = intent, start = start, facing = fighter.swingDirection or start, tracking = tracking,
			ping = if fighter.player then fighter.player:GetNetworkPing() else 0,
			step = approachEnd, from = fighter.root.Position, targetLife = if model then model:GetAttribute("LifeId") else nil,
		}
	end
	local focus = fighter.character:FindFirstChild("MeleeFocus") :: ObjectValue?
	if not focus and assisted then
		focus = Instance.new("ObjectValue")
		focus.Name = "MeleeFocus"
		focus.Parent = fighter.character
	end
	if focus then focus.Value = fighter.swingTarget end
	local wakeOnly = model ~= nil and Sleep.TryWakeAlly(fighter.character, model)
	if wakeOnly then fighter.wakeOnlyAttackId = attack.id end
	for _, hp in candidates do
		local target = hp.Parent
		if target and target:IsA("Model") and Damage.CanDamage(fighter.character, target) then
			Damage.NotifyAttackAttempt(fighter.character, target)
		end
	end
    if not wakeOnly then CombatService.AttackStarted:Fire(fighter,model) end
	Metrics.calls+=1; remote:FireAllClients({ kind = "Started", snapshot = Fighters.Snapshot(fighter), attack = attack, approachEnd = approachEnd })
	if Debug.LogCombat then
		print(string.format("[Combat] %s M1-%d request=%d", fighter.character.Name, attack.step, attack.requestId))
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

local function attackSpeed(fighter: Fighters.Fighter): number
	local stats = Stats.GetForModel(fighter.character)
	local poison=(fighter.character:GetAttribute("SnakePoisonUntil") or 0) :: number
	local mini=(fighter.character:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number
	return ((fighter.character:GetAttribute("MistAttackRate") or 1) :: number)*(if fighter.character:GetAttribute("ZabuzaDemon") then 1.4 else 1)*(if ((fighter.character:GetAttribute("GuyFlurryUntil") or 0) :: number)>Workspace:GetServerTimeNow() then 4 else 1)*KunaiSlow.multiplier(fighter.character,Workspace:GetServerTimeNow())*AttackRules.speed(fighter.profile, if stats then stats.Agility else 0,if stats then stats.Tempo else 0)*(if ((fighter.character:GetAttribute("ChibakuSlowUntil") or 0) :: number)>Workspace:GetServerTimeNow() then .6 else 1)*(if mini>Workspace:GetServerTimeNow() then .6 else 1)*(if poison>Workspace:GetServerTimeNow() then (fighter.character:GetAttribute("SnakePoisonAttack") or 1) :: number else 1)
end
-- Only the server determines hit, reach, position, damage and timing.
function CombatService.TryAttack(player: Player, ...: any): string
	if player.Parent ~= Players then return "Rejected" end
	local now = Workspace:GetServerTimeNow()
	local session = sessions[player]
	if not session then
		session = {
			buffered = nil :: Intent?, bucket = RequestLimiter.new(Config.RemoteLimit.Burst, Config.RemoteLimit.RequestsPerSecond, now),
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
	local intent: Intent = {
		continuing = mode == "Hold" or mode == "HoldHeroes",
		heroes = mode == "Pin" or mode == "Heroes" or mode == "HoldHeroes",
		pin = if aim and mode == "Pin" then aim.target else nil,
		cursor = if aim and mode ~= "Pin" then aim.target else nil,
		heading = if aim then aim.heading else nil,
	}
	Fighters.Update(fighter, now)
	local result, reason = State.Request(fighter.logic, fighter.profile, now, requestId, attackSpeed(fighter))
	if result == "Started" then
		announceStart(fighter, intent)
	elseif result == "Buffered" then
		session.buffered = intent
		local remote = eventRemote
		if remote then Metrics.calls+=1; remote:FireClient(player, { kind = "Buffered", requestId = requestId, snapshot = Fighters.Snapshot(fighter) }) end
	else
		reject(player, requestId, character, reason or "Unavailable")
	end
	return result
end

-- The owner can still be replicating the approved step at impact. Only
-- account for its untravelled portion, never add a second lunge to a run.
local function swingOrigin(fighter: Fighters.Fighter, aim: Aim?, direction: Vector3): CFrame
	local root = fighter.root
	local position = root.Position
	local frame = CFrame.lookAlong(position, direction)
	if not aim or not aim.step or fighter.humanoid.WalkSpeed <= 0 or fighter.humanoid.FloorMaterial == Enum.Material.Air then return frame end
	local traveled = position - aim.from
	local remaining = (aim.step - position):Dot(aim.facing)
	if remaining <= .01 or traveled:Dot(aim.facing) < -.05 or (traveled - aim.facing * traveled:Dot(aim.facing)).Magnitude > .5 then return frame end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {fighter.character}
	params.CollisionGroup = root.CollisionGroup
	params.RespectCanCollide = true
	local move = aim.facing * math.min(remaining, AttackRules.MaxStep)
	if Workspace:Blockcast(root.CFrame, root.Size, move, params)
		or not Workspace:Raycast(position + move, -Vector3.yAxis * (fighter.humanoid.HipHeight + root.Size.Y/2 + .65), params) then return frame end
	return frame + move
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
	local aim = aims[attack]
	local locked = fighter.swingTarget
	local direction = fighter.swingDirection
	local origin = if direction then swingOrigin(fighter, aim, direction) else nil
	local targets, box, size, contacts = Query.GetTargets(fighter.character, fighter.root, profile, function(target)
		-- A target crossing behind the original facing must evade even if
		-- the rotated edge of the swing still overlaps a limb.
		if aim and aim.tracking and locked == target then
			local part = target:FindFirstChild("HumanoidRootPart")
			if not part or not part:IsA("BasePart") or (part.Position - fighter.root.Position):Dot(aim.start) <= 0 then return false end
		end
		if aim and aim.intent.heroes and (target:GetAttribute("EntityKind") ~= "Hero"
			or (aim.intent.pin and aim.intent.pin ~= target)) then return false end
		return (locked == nil or locked == target) and Damage.CanDamage(fighter.character, target)
	end, Damage.IsGuardedBy, origin)
	if swept then
		targets = swept
	elseif #targets == 0 and aim and aim.tracking and locked and origin and locked:GetAttribute("EntityKind") == "Hero"
		and locked:GetAttribute("LifeId") == aim.targetLife and Damage.CanDamage(fighter.character, locked) then
		local hp = History.contact(fighter.character, locked, origin, profile, aim.start, Workspace:GetServerTimeNow(), aim.ping)
		if hp then table.insert(targets, hp) end
	end
	if profile.ContactWindow > 0 then
		if #targets == 0 then return end
		attack.hitClaimed = true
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
		if handler and handler(fighter, character) then continue end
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
		local aim = if active then aims[active] else nil
		local window = fighter.profile.ContactWindow
		if active and aim and aim.tracking and not active.hitClaimed and now <= active.hitAt + window then
			track(fighter, aim)
		end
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
		local requestId, valid = State.TakeBuffer(fighter.logic, now)
		if requestId then
			if valid and canAttack(fighter) then
				local result = State.Request(fighter.logic, fighter.profile, now, requestId, attackSpeed(fighter))
				if result == "Started" then
					local session = if fighter.player then sessions[fighter.player] else nil
					local intent = if session then session.buffered else nil
					if session then session.buffered = nil end
					announceStart(fighter, intent or {heroes = false, continuing = false, pin = nil})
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
