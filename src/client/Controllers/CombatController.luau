--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.CombatConfig)
local Debug = require(Shared.Config.DebugConfig)
local AttackRules = require(Shared.Combat.BasicAttackRules)
local Protocol = require(Shared.Combat.CombatProtocol)
local Animations = require(script.Parent.AnimationController)
local VFX = require(script.Parent.VFXController)
local Rounds = require(script.Parent.RoundController)
local Lesson = require(script.Parent.TrainingLesson)

type Pending = { id: number, step: number, sentAt: number, startAt: number, played: boolean,
	endsAt: number, aim: Protocol.Aim, character: Model, onShort: (() -> ())? }
local CombatController = {}
local attackRemote: RemoteEvent? = nil
local snapshot: Protocol.Snapshot? = nil
local pending: Pending? = nil
local requestSerial = 0
local localNextAttackAt = 0
local localStep = 0
local retryAfter = 0
-- Releasing an order never releases a committed swing. Pending input in
-- the early-input buffer must not plant the hero before the windup either.
local swingEndsAt = 0
local swingAim: Protocol.Aim? = nil
local notice, noticeUntil = "", 0

-- Transient feedback belongs to this local life. It never decides a hit.
function CombatController.NotifyMelee(text: string)
	notice, noticeUntil = text, os.clock() + .65
end

function CombatController.MeleeNotice(): string?
	return if os.clock() < noticeUntil then notice else nil
end

-- A tap releases its movement order immediately. Keep the exact same
-- target through prediction, buffering and the accepted follow-through.
function CombatController.SwingTarget(): Model?
	local now = workspace:GetServerTimeNow()
	local intent = pending
	local aim = if swingAim and now < swingEndsAt then swingAim elseif intent then intent.aim else nil
	return if aim and aim.mode == "Auto" then aim.target else nil
end

local function clearFootwork()
	swingEndsAt, swingAim = 0, nil
end
local currentProfile = Config.Profiles[Config.DefaultProfile]
local seenStarted: { [Model]: number } = setmetatable({}, { __mode = "k" })
local seenHits: { [Model]: {id:number,targets:{[Model]:boolean}} } = setmetatable({}, { __mode = "k" })
local abilityConnection: RBXScriptConnection? = nil

function CombatController.NextRequestId(): number
	requestSerial += 1
	assert(requestSerial <= Config.MaxRequestId, "Combat request ID limit reached")
	return requestSerial
end

local function reset()
	clearFootwork()
	noticeUntil = 0
	Animations.Stop()
	snapshot, pending = nil, nil
	localNextAttackAt, localStep, retryAfter = 0, 0, 0
	currentProfile = Config.Profiles[Config.DefaultProfile]
end

local function reconcile(incoming: Protocol.Snapshot): boolean
	if incoming.character ~= Players.LocalPlayer.Character then return false end
	if snapshot and incoming.revision < snapshot.revision then return false end
	snapshot = incoming
	local profiles: { read [string]: Config.AttackProfile } = Config.Profiles
	currentProfile = profiles[incoming.profileId] or Config.Profiles[Config.DefaultProfile]
	localNextAttackAt = incoming.nextAttackAt
	localStep = incoming.step
	if incoming.mode ~= "Attacking" then clearFootwork() end
	if incoming.mode == "Stunned" or incoming.mode == "Dead" then
		Animations.Stop()
		pending = nil
	end
	return true
end

local function attackSpeed(): number
 local stats = Players.LocalPlayer:FindFirstChild("HeroState")
 local agility = if stats then stats:GetAttribute("Agility") else 0
 local model=Players.LocalPlayer.Character
 local slow=if model then (model:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number else 0
 return (if model and ((model:GetAttribute("GuyFlurryUntil") or 0) :: number)>workspace:GetServerTimeNow() then 4 else 1)*AttackRules.speed(currentProfile, if typeof(agility) == "number" then agility else 0,if stats then (stats:GetAttribute("Tempo") or 0) :: number else 0)*(if slow>workspace:GetServerTimeNow() then .6 else 1)
end
local function playPrediction(intent: Pending)
	if intent.played then return end
	intent.played = true
	local _, duration, windup = AttackRules.timing(currentProfile, AttackRules.strike(currentProfile.MeleeStyle, intent.step), attackSpeed())
	intent.endsAt = intent.startAt + duration
	-- Only accepted swings advance the sequence. Reconcile with the server id.
	local serial = if snapshot then snapshot.attackSerial else (intent.character:GetAttribute("CombatAttackSerial") or 0) :: number
	Animations.Play(intent.id, intent.step, currentProfile, intent.startAt, duration, serial + 1, intent.startAt + windup)
	VFX.Swing(intent.character, intent.step)
end

local function onEvent(message: Protocol.Event)
	local incoming = message.snapshot
	if incoming and not Rounds.Accepts(incoming.roundId) then return end
	local character = if incoming then incoming.character else message.character
	if message.kind == "Rejected" then
		if incoming then reconcile(incoming) end
		if pending and pending.id == message.requestId and character == pending.character then
			local onShort = pending.onShort
			if pending.played then Animations.Stop(pending.id) end
			retryAfter = workspace:GetServerTimeNow()+.085
			pending = nil
			localNextAttackAt = if snapshot then snapshot.nextAttackAt else workspace:GetServerTimeNow()
			if message.reason == "OutOfReach" then
				if onShort then onShort() else CombatController.NotifyMelee("Вне дальности") end
			end
		end
		return
	end
	if not incoming or not character then return end
	local localCharacter = character == Players.LocalPlayer.Character
	if localCharacter and not reconcile(incoming) then return end

	if message.kind == "Buffered" then
		-- Keep one pending intent. It is played at the due time, never at the early click.
		if pending and pending.id == message.requestId then pending.startAt = incoming.nextAttackAt end
	elseif message.kind == "Started" then
		local attack = message.attack
		if not attack or (seenStarted[character] or 0) >= attack.id then return end
		seenStarted[character] = attack.id
		if localCharacter then
			Lesson.observe("Attack")
			local predicted = pending
			noticeUntil = 0
			-- Use the server clock. A delayed Started packet cannot extend the swing.
			swingEndsAt = attack.endsAt
			swingAim = if predicted and predicted.id == attack.requestId then predicted.aim else nil
			local alreadyPlayed = predicted and predicted.id == attack.requestId and predicted.played and predicted.step == attack.step
			Animations.Play(attack.requestId, attack.step, currentProfile, attack.startedAt, attack.endsAt - attack.startedAt, attack.id, attack.hitAt)
			if not alreadyPlayed and workspace:GetServerTimeNow() < attack.endsAt then VFX.Swing(character, attack.step) end
			if predicted and predicted.id == attack.requestId then pending = nil end
		else
			VFX.Swing(character, attack.step)
		end
		if Debug.LogCombat then print(string.format("[Combat] confirmed %s M1-%d", character.Name, attack.step)) end
	elseif message.kind == "Hit" then
		local attackId, step, hits = message.attackId, message.step, message.hits
		if not attackId or not step or not hits then return end
		local seen=seenHits[character]
		if seen and seen.id>attackId then return end
		if not seen or seen.id~=attackId then seen={id=attackId,targets={}};seenHits[character]=seen end
		if localCharacter and message.missed and attackId == seenStarted[character] then
			CombatController.NotifyMelee("Промах")
		end
		local profileId = character:GetAttribute("CombatProfileId")
		local heavy = profileId == "Kurama" or (step == 3 and (profileId == "RockLee" or profileId == "MightGuy"))
		for _, hit in hits do
			if not seen.targets[hit.character] and hit.character.Parent then
				seen.targets[hit.character]=true;VFX.Hit(hit.character, hit.position, heavy)
			end
		end
		if localCharacter and #hits > 0 then VFX.Shake(heavy) end
		if message.hitboxCFrame and message.hitboxSize then VFX.DebugBox(message.hitboxCFrame, message.hitboxSize) end
	end
end

-- Only a playing swing owns facing. The local windup covers the network
-- round trip, then the server's absolute end time owns the entire recovery.
function CombatController.SwingFacing(actor: Model): Vector3?
	local now = workspace:GetServerTimeNow()
	local intent = pending
	local predicted = intent and intent.character == actor and intent.played and now < intent.endsAt
	if not predicted and now >= swingEndsAt then return nil end
	local aim = if predicted and intent then intent.aim else swingAim
	local target = if aim then aim.target else nil
	local direction = if aim then aim.heading else Vector3.zero
	if not predicted and snapshot and actor:GetAttribute("CombatAttackSerial") == snapshot.attackSerial then
		local heading = actor:GetAttribute("CombatSwingDirection")
		if typeof(heading) == "Vector3" then direction = heading end
		local focus = actor:FindFirstChild("MeleeFocus")
		if focus and focus:IsA("ObjectValue") then target = focus.Value :: Model? end
	end
	if target and target.Parent then
		local root = actor:FindFirstChild("HumanoidRootPart")
		local body = target:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and body and body:IsA("BasePart") then
			local delta = (body.Position - root.Position) * Vector3.new(1,0,1)
			if delta.Magnitude > .05 then return delta.Unit end
		end
	end
	return direction
end

-- First presses may use the server's single early-input slot. A held
-- order samples a fresh position on recovery. No captured target is replayed.
function CombatController.Ready(repeated: boolean): boolean
	if pending then return false end
	local now = workspace:GetServerTimeNow()
	local advance = if repeated then 0 else currentProfile.InputBufferWindow
	return now >= retryAfter and now >= localNextAttackAt - advance
end

function CombatController.TryAttack(aim: Protocol.Aim, repeated: boolean, onShort: (() -> ())?): boolean
	if not CombatController.Ready(repeated) then return false end
	local remote = attackRemote
	local character = Players.LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not remote or not character or not humanoid or humanoid.Health <= 0 then return false end
	if character:GetAttribute("CombatDisabled") == true or character:GetAttribute("ObitoPhase") then return false end
	if character:GetAttribute("AbilityId") and character:GetAttribute("AbilityId") ~= "" then return false end
	local match = ReplicatedStorage:FindFirstChild("SurvivalState")
	if match and match:GetAttribute("Phase") ~= "InProgress" then return false end
	local now = workspace:GetServerTimeNow()
	if ((character:GetAttribute("KuramaBombPreparingUntil") or 0) :: number)>now then return false end
 if ((character:GetAttribute("NarutoComboPreparingUntil") or 0) :: number)>now or ((character:GetAttribute("NarutoExtraPreparingUntil") or 0) :: number)>now then return false end
	if character:GetAttribute("HeroId")=="Sasuke" and ((character:GetAttribute("SasukeCastUntil") or 0) :: number)>now then return false end
	local rasenganPhase=character:GetAttribute("RasenganPhase")
	if rasenganPhase=="Consumed" or (character:GetAttribute("RasenganHeld")==true and now<((character:GetAttribute("RasenganReadyAt") or 0) :: number)) then return false end
	local authoritative = snapshot
	-- Form changes publish their profile even before the next combat-event snapshot.
	currentProfile = Config.Profiles[tostring(character:GetAttribute("CombatProfileId"))] or currentProfile
	if authoritative and (authoritative.mode == "Dead" or (authoritative.mode == "Stunned" and now < authoritative.stunUntil)) then return false end
	if not authoritative and character:GetAttribute("CombatState") == "Stunned" then return false end
	local dueAt = math.max(now, localNextAttackAt)
	local step = AttackRules.nextStep(currentProfile.MeleeStyle, localStep, localNextAttackAt, dueAt)
	local intent: Pending = {
		id = CombatController.NextRequestId(), step = step, sentAt = now,
		startAt = dueAt, played = false, endsAt = 0, aim = aim, onShort = onShort, character = character,
	}
	pending = intent
	noticeUntil = 0
	-- The server replays the attacker's view for a locked target, so a swing
	-- sent in reach here is normally accepted. Animate it at once.
	if dueAt <= now then
		playPrediction(intent)
		localStep = step
		localNextAttackAt = now + AttackRules.timing(currentProfile, AttackRules.strike(currentProfile.MeleeStyle, step), attackSpeed())
	end
	local args: {any} = {intent.id,character,aim.heading,aim.mode}
	if aim.target then table.insert(args,aim.target) end
	if match then table.insert(args, Rounds.Current()) end
	remote:FireServer(table.unpack(args))
	return true
end

function CombatController.GetDiagnostics()
	return { pendingRequestId = if pending then pending.id else 0, queued = pending ~= nil and pending.startAt > workspace:GetServerTimeNow() }
end

function CombatController.Start()
	if attackRemote then return end
	Rounds.Watch(function() reset(); table.clear(seenStarted); table.clear(seenHits) end)
	local folder = ReplicatedStorage:WaitForChild(Protocol.FolderName, Config.CharacterReadyTimeout)
	assert(folder, "CombatRemotes missing: check Server/Main")
	local request = folder:WaitForChild(Protocol.BasicAttackName, Config.CharacterReadyTimeout)
	local events = folder:WaitForChild(Protocol.EventName, Config.CharacterReadyTimeout)
	assert(request and request:IsA("RemoteEvent") and events and events:IsA("RemoteEvent"), "Combat protocol v2 remotes missing")
	attackRemote = request
	VFX.Start()
	Animations.Start(function()
		local character = Players.LocalPlayer.Character
		if character then VFX.Swing(character, localStep) end
	end)
	Players.LocalPlayer.CharacterAdded:Connect(reset)
	Players.LocalPlayer.CharacterRemoving:Connect(reset)
	local function bindAbilities(character: Model)
		if abilityConnection then abilityConnection:Disconnect() end
		abilityConnection = character:GetAttributeChangedSignal("AbilityId"):Connect(function()
			if character ~= Players.LocalPlayer.Character then return end
			if character:GetAttribute("AbilityId") ~= "" then Animations.Stop(); pending = nil end
		end)
	end
	Players.LocalPlayer.CharacterAdded:Connect(bindAbilities)
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		if abilityConnection then abilityConnection:Disconnect(); abilityConnection = nil end
	end)
	if Players.LocalPlayer.Character then bindAbilities(Players.LocalPlayer.Character) end
	events.OnClientEvent:Connect(onEvent)
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		local intent = pending
		if intent then
			if intent.character ~= Players.LocalPlayer.Character or now - intent.sentAt > Config.PredictionTimeout then
				Animations.Stop(intent.id)
				pending = nil
				localNextAttackAt = if snapshot then snapshot.nextAttackAt else now
			elseif not intent.played and now >= intent.startAt then
				playPrediction(intent)
			end

		end
	end)
end

return CombatController
