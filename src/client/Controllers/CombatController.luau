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

type Pending = { id: number, step: number, sentAt: number, startAt: number, played: boolean, automatic: boolean, target: Model?, character: Model, onShort: (() -> ())? }
local CombatController = {}
local attackRemote: RemoteEvent? = nil
local snapshot: Protocol.Snapshot? = nil
local pending: Pending? = nil
local requestSerial = 0
local localNextAttackAt = 0
local localStep = 0
local retryAfter = 0
local plantUntil, approachingUntil = 0, 0
local function clearFootwork()
	plantUntil, approachingUntil = 0, 0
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
	if incoming.mode == "Stunned" or incoming.mode == "Dead" then
		clearFootwork()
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
	-- Only accepted swings advance the sequence. Reconcile with the server id.
	local serial = if snapshot then snapshot.attackSerial else (intent.character:GetAttribute("CombatAttackSerial") or 0) :: number
	Animations.Play(intent.id, intent.step, currentProfile, intent.startAt, duration, serial + 1, intent.startAt + windup)
	VFX.Swing(intent.character, intent.step)
end

-- Spend only the server-approved step, without replacing or cancelling the
-- left stick's normal movement. A fixed world endpoint goes stale in a chase.
local function approach(model: Model, step: Vector3, attack: Protocol.Attack, exact: Model?)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hp = model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hp then return end
	local distance = math.min(step.Magnitude, AttackRules.MaxStep)
	if distance <= .01 then return end
	local direction = step.Unit
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {model}
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	local endAt = math.min(attack.endsAt, attack.hitAt + currentProfile.ContactWindow)
	-- A reliable confirmation can arrive before the focus marker. Spend
	-- the same bounded step early enough for its movement to replicate.
	local speed = distance / math.max(.06, (attack.hitAt - workspace:GetServerTimeNow()) * .5)
	while distance > .01 do
		local dt = RunService.PreSimulation:Wait()
		if Players.LocalPlayer.Character ~= model or not root.Parent or not hp.Parent or hp.Health <= 0
			or workspace:GetServerTimeNow() >= endAt or model:GetAttribute("CombatDisabled")
			or root.Anchored or hp.WalkSpeed <= 0 or hp.FloorMaterial == Enum.Material.Air
			or hp.Sit or hp.PlatformStand then return end
		-- The reliable event can arrive a frame before the replicated focus.
		local serial = (model:GetAttribute("CombatAttackSerial") or 0) :: number
		if serial > attack.id or (serial == attack.id and model:GetAttribute("CombatState") ~= "Attacking") then return end
		if model:GetAttribute("CombatState") == "Stunned" or (model:GetAttribute("AbilityId") or "") ~= "" then return end
		local target: Instance? = exact
		if not target then
			if serial < attack.id then continue end
			local focus = model:FindFirstChild("MeleeFocus")
			target = if focus and focus:IsA("ObjectValue") then focus.Value else nil
		end
		if not target then continue end
		local body = target:FindFirstChild("HumanoidRootPart")
		local victim = target:FindFirstChildOfClass("Humanoid")
		if not body or not body:IsA("BasePart") or not victim or victim.Health <= 0 then return end
		local gap = body.Position - root.Position
		local motion = hp.MoveDirection
		local alignment = if motion.Magnitude > .01 then motion.Unit:Dot(direction) else nil
		local allowance = AttackRules.stepAllowance(distance, alignment, gap:Dot(direction), gap.Y, currentProfile.MaxTargetDistance)
		local amount = math.min(allowance, speed * math.min(dt, 1/30))
		if amount <= .001 then return end
		local move = direction * amount
		if workspace:Blockcast(root.CFrame, root.Size, move, params)
			or not workspace:Raycast(root.Position + move, -Vector3.yAxis * (hp.HipHeight + root.Size.Y/2 + .65), params) then return end
		root.CFrame += move
		distance -= amount
	end
	-- The step ended before the strike. Plant for just the remaining
	-- windup, provided this is still the same swing.
	if approachingUntil == attack.hitAt then
		approachingUntil, plantUntil = 0, attack.hitAt
	end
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
			if onShort and message.reason == "OutOfReach" then onShort() end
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
			local predicted = pending
			clearFootwork()
			if message.approachStep then
				-- A validated final step is still movement into reach. Do not
				-- brake before the local character has taken it.
				approachingUntil = attack.hitAt
				local exact = if predicted and predicted.id == attack.requestId and predicted.automatic then predicted.target else nil
				task.spawn(approach, character, message.approachStep, attack, exact)
			elseif currentProfile.MeleeStyle ~= "" and currentProfile.MaxTargets == 1 then
				-- Use the server clock. A delayed Started packet cannot add
				-- another windup or immobilise the player during recovery.
				plantUntil = attack.hitAt
			end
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

function CombatController.WindingUp(): boolean
	if plantUntil == 0 then return false end
	if workspace:GetServerTimeNow() < plantUntil then return true end
	plantUntil = 0
	return false
end

function CombatController.Approaching(): boolean
	return pending ~= nil or workspace:GetServerTimeNow() < approachingUntil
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
		startAt = dueAt, played = false, onShort = onShort, target = aim.target, automatic = aim.mode == "Auto" or aim.mode == "Pin", character = character,
	}
	pending = intent
	-- The target may already appear closer here than on the server. Do not
	-- play a string of cancelled punches during the last steps of a chase.
	if not intent.automatic and dueAt <= now then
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
			if character:GetAttribute("AbilityId") ~= "" then clearFootwork(); Animations.Stop(); pending = nil end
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
			elseif not intent.automatic and not intent.played and now >= intent.startAt then
				playPrediction(intent)
			end

		end
	end)
end

return CombatController
