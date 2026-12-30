--!strict
local Village = require(game:GetService("ReplicatedStorage").Shared.Config.VillageLobby)
local Equipment = require(script.Parent.EquipmentEffects)
local KunaiSlow=require(script.Parent.KunaiSlow)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.CombatConfig)
local State = require(Shared.Combat.CombatState)
local AbilityState = require(Shared.Combat.AbilityState)
local Life = require(script.Parent.CombatLifeService)
local Heroes = require(Shared.Config.HeroConfig)
local Structures = require(Shared.Game.StructureRules)
local Sleep = require(Shared.Abilities.SleepState)

type Movement = {
	walkSpeed: number, jumpPower: number, jumpHeight: number, autoRotate: boolean,
	ownershipAuto: boolean, owner: Player?, ownershipChanged: boolean,
}
type NetworkLease = { automatic: boolean, owner: Player?, untilAt: number }
export type Fighter = {
	character: Model, humanoid: Humanoid, root: BasePart, player: Player?,
	sleep: Sleep.Status?, logic: State.Fighter, profile: Config.AttackProfile, profileId: string,
	attackLifeId: any?, attackRoundId: any?, attackProfileId: string?, revision: number, connections: { RBXScriptConnection }, movement: Movement?, networkLease: NetworkLease?,
	wakeOnlyAttackId: number?, swingDirection: Vector3?, swingTarget: Model?,
	castLockUntil: number?, holdFrame: CFrame?, releaseHold: (() -> ())?,
	resumedEffects: {[string]:number}?,
}

local FighterStateService = { IndexRevision=0, Changed = Instance.new("BindableEvent") }
local Grid = require(script.Parent.UnitGrid)
local fighters: { [Model]: Fighter } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local started = false
local walkSpeeds: {[Model]: number}=setmetatable({}, {__mode="k"})
local function effectiveSpeed(model: Model,speed: number): number
 -- A swing suppresses voluntary walking only. Keep the base speed and
 -- movement modifiers live, without a stun or a network ownership change.
 local fighter = fighters[model]
 if fighter and (fighter.player or model:GetAttribute("TrainingBotId")) and fighter.logic.active then return 0 end
 if model:GetAttribute("VillageVisitor") then
  local root=model:FindFirstChild("HumanoidRootPart")
  return if root and root:IsA("BasePart") and root.Anchored then 0 else Village.WalkSpeed
 end
 if model:GetAttribute("CombatDisabled")==true or model:GetAttribute("KakashiDimension") then return 0 end
 if model:GetAttribute("KakashiBuried") then return 300/16 end
 if ((model:GetAttribute("BanshoRootUntil") or 0) :: number)>Workspace:GetServerTimeNow() then return 0 end
 if ((model:GetAttribute("CastRootUntil") or 0) :: number)>Workspace:GetServerTimeNow() then return 0 end
 if ((model:GetAttribute("KakashiRootUntil") or 0) :: number)>Workspace:GetServerTimeNow() then return 0 end
 local now=Workspace:GetServerTimeNow()
 speed*=((model:GetAttribute("MistMoveRate") or 1) :: number)
 if ((model:GetAttribute("WebUntil") or 0) :: number)>now then speed*=.65 end
 if ((model:GetAttribute("EmberUntil") or 0) :: number)>now then speed*=.9 end
 if ((model:GetAttribute("GuySlowUntil") or 0) :: number)>now then speed *= (model:GetAttribute("GuySlowFactor") or 1) :: number end
 if ((model:GetAttribute("BellSlowUntil") or 0) :: number)>now then speed *= .75 end
 if ((model:GetAttribute("MadaraPollenUntil") or 0) :: number)>now then speed*=.5
 elseif ((model:GetAttribute("MadaraRootsUntil") or 0) :: number)>now then speed*=.7 end
 local mini=model:GetAttribute("MiniRasenshurikenSlowUntil");if typeof(mini)=="number" and mini>Workspace:GetServerTimeNow() then speed*=.6 end
 local gearNow=Workspace:GetServerTimeNow()
 speed*=KunaiSlow.multiplier(model,gearNow)
 local sprint=if ((model:GetAttribute("TempestUntil") or 0) :: number)>gearNow then 1.45
  elseif ((model:GetAttribute("SmokeUntil") or 0) :: number)>gearNow then 1.3
  elseif ((model:GetAttribute("MarchUntil") or 0) :: number)>gearNow then 1.25 else 1
 speed*=sprint
 if model:GetAttribute("ArenaBuff")==2 and ((model:GetAttribute("ArenaBuffUntil") or 0) :: number)>now then speed*=1.2 end
 if math.max((model:GetAttribute("PulseUntil") or 0) :: number,(model:GetAttribute("BlinkSlowUntil") or 0) :: number)>gearNow then speed*=.65 end
 speed*=((model:GetAttribute("ChakraCloakMoveMultiplier") or 1) :: number)
 if ((model:GetAttribute("ObitoWoodSlowUntil") or 0) :: number)>Workspace:GetServerTimeNow() then speed*=.7 end
 local chibaku=model:GetAttribute("ChibakuSlowUntil");if typeof(chibaku)=="number" and chibaku>Workspace:GetServerTimeNow() then speed*=.6 end
 local gravity=model:GetAttribute("GravitySlowUntil");if typeof(gravity)=="number" and gravity>Workspace:GetServerTimeNow() then speed*=.6 end
 local rinnegan=model:GetAttribute("RinneganSlowUntil");if typeof(rinnegan)=="number" and rinnegan>Workspace:GetServerTimeNow() then speed*=.6 end
 local poison=model:GetAttribute("SnakePoisonUntil");if typeof(poison)=="number" and poison>Workspace:GetServerTimeNow() then speed*=((model:GetAttribute("SnakePoisonMove") or 1) :: number) end
 local ends=model:GetAttribute("OilUntil"); local multiplier=model:GetAttribute("OilMoveMultiplier")
 return if typeof(ends)=="number" and ends>Workspace:GetServerTimeNow() and typeof(multiplier)=="number" then speed*math.clamp(multiplier,0,1) else speed
end

local function restoreMovement(fighter: Fighter)
	if fighter.logic.holdUntil then return end
	if fighter.sleep and fighter.sleep.active then return end
	if fighter.castLockUntil and fighter.castLockUntil>Workspace:GetServerTimeNow() then return end
	local saved = fighter.movement
	if not saved then return end
	fighter.movement = nil
	local humanoid, root = fighter.humanoid, fighter.root
	if humanoid.Parent then
		humanoid.WalkSpeed = effectiveSpeed(fighter.character,walkSpeeds[fighter.character] or saved.walkSpeed)
		humanoid.JumpPower = if fighter.player then 0 else saved.jumpPower
		humanoid.JumpHeight = if fighter.player then 0 else saved.jumpHeight
		humanoid.AutoRotate = saved.autoRotate
	end
	if saved.ownershipChanged and not fighter.networkLease and root.Parent and root:CanSetNetworkOwnership() then
		if saved.ownershipAuto then
			root:SetNetworkOwnershipAuto()
		else
			root:SetNetworkOwner(if saved.owner and saved.owner.Parent == Players then saved.owner else nil)
		end
	end
end

-- Stun/Sleep and ranged displacement share one original ownership baseline.
function FighterStateService.LeaseNetworkOwnership(fighter: Fighter, untilAt: number)
 local root=fighter.root
 if untilAt~=untilAt or math.abs(untilAt)==math.huge or not root.Parent or not root:CanSetNetworkOwnership() then return end
 local lease=fighter.networkLease
 if not lease then
  local control=fighter.movement
  lease={automatic=if control then control.ownershipAuto else root:GetNetworkOwnershipAuto(),
   owner=if control then control.owner else root:GetNetworkOwner(),untilAt=untilAt}
  fighter.networkLease=lease
 else lease.untilAt=math.max(lease.untilAt,untilAt) end
 root:SetNetworkOwner(nil)
end
local function releaseNetworkLease(fighter: Fighter, now: number, force: boolean?)
 local lease=fighter.networkLease
 if not lease or (not force and now<lease.untilAt) then return end
 fighter.networkLease=nil
 local control=fighter.movement
 if control then
  control.ownershipAuto=lease.automatic; control.owner=lease.owner; control.ownershipChanged=true
 else
  local root=fighter.root
  if root.Parent and root:CanSetNetworkOwnership() then
   if lease.automatic then root:SetNetworkOwnershipAuto()
   else root:SetNetworkOwner(if lease.owner and lease.owner.Parent==Players then lease.owner else nil) end
  end
 end
end
function FighterStateService.ReleaseNetworkOwnership(fighter: Fighter)
 releaseNetworkLease(fighter,Workspace:GetServerTimeNow(),true)
end

function FighterStateService.Snapshot(fighter: Fighter)
	local logic = fighter.logic
	return {
		character = fighter.character, profileId = fighter.profileId, revision = fighter.revision,
		roundId = fighter.character:GetAttribute("RoundId"),
		step = logic.step, mode = logic.mode, lastAttackAt = logic.lastAttackAt,
		nextAttackAt = logic.nextAttackAt, stunUntil = math.max(logic.stunUntil, logic.holdUntil or 0), attackSerial = logic.attackSerial,
	}
end

function FighterStateService.Publish(fighter: Fighter)
	fighter.revision += 1
	-- All exits (normal end, death, control effects and form changes) pass
	-- through Publish. Restore the current speed, never an old item loadout.
	if fighter.player or fighter.character:GetAttribute("TrainingBotId") then
		local wasAttacking = fighter.character:GetAttribute("CombatState") == "Attacking"
		if wasAttacking ~= (fighter.logic.active ~= nil) then
			FighterStateService.RefreshWalkSpeed(fighter.character)
		end
	end
	fighter.character:SetAttribute("CombatState", fighter.logic.mode)
	fighter.character:SetAttribute("CombatStrikeStep", fighter.logic.step)
	fighter.character:SetAttribute("CombatNextAttackAt", fighter.logic.nextAttackAt)
	fighter.character:SetAttribute("CombatStunUntil", math.max(fighter.logic.stunUntil, fighter.logic.holdUntil or 0))
	local stunned = fighter.logic.mode == "Stunned"
	if stunned ~= fighter.character:HasTag("CombatStunned") then
		if stunned then fighter.character:AddTag("CombatStunned") else fighter.character:RemoveTag("CombatStunned") end
	end
	fighter.character:SetAttribute("CombatProfileId", fighter.profileId)
	fighter.character:SetAttribute("CombatLastAttackAt", fighter.logic.lastAttackAt)
	fighter.character:SetAttribute("CombatAttackEndsAt", if fighter.logic.active then fighter.logic.active.endsAt else 0)
	fighter.character:SetAttribute("CombatAttackHitAt", if fighter.logic.active then fighter.logic.active.hitAt else 0)
	fighter.character:SetAttribute("CombatAttackSerial", fighter.logic.attackSerial)
	FighterStateService.Changed:Fire(fighter)
end

-- Morphs cannot carry an unfinished swing or buffered input into another profile.
-- Preserve the existing cooldown and stun deadlines; switching forms is not an attack reset.
function FighterStateService.SetAttackProfile(fighter: Fighter, profileId: string, exactProfile: Config.AttackProfile?): boolean
	if fighters[fighter.character] ~= fighter then return false end
	local profile = exactProfile or Config.Profiles[profileId]
	if not profile then return false end
	fighter.logic.step = 0
	fighter.logic.active = nil
	fighter.logic.buffered = nil
	if fighter.logic.mode == "Attacking" then fighter.logic.mode = "Idle" end
	fighter.attackLifeId = nil; fighter.attackRoundId = nil; fighter.attackProfileId = nil
	fighter.wakeOnlyAttackId = nil
	fighter.profileId = profileId; fighter.profile = profile
	FighterStateService.Publish(fighter)
	return true
end

function FighterStateService.Remove(character: Model)
	local fighter = fighters[character]
	if not fighter then return end
	local planted = fighter.player ~= nil and fighter.logic.active ~= nil
	fighters[character] = nil
	FighterStateService.IndexRevision += 1
	if fighter.releaseHold then fighter.releaseHold() end
	character:RemoveTag("CombatStunned")
 releaseNetworkLease(fighter,Workspace:GetServerTimeNow(),true)
 fighter.sleep=nil;fighter.castLockUntil=nil; character:SetAttribute("SleepUntil",nil)
 character:SetAttribute("RinneganSlowUntil",nil);character:SetAttribute("SasukeGenjutsuUntil",nil)
	State.Kill(fighter.logic)
	for _, connection in fighter.connections do connection:Disconnect() end
	restoreMovement(fighter)
	if planted and character.Parent then FighterStateService.RefreshWalkSpeed(character) end
end

function FighterStateService.GetWalkSpeed(character: Model): number
 local fighter=fighters[character]; local hp=character:FindFirstChildOfClass("Humanoid")
 return walkSpeeds[character] or (if fighter and fighter.movement then fighter.movement.walkSpeed elseif hp then hp.WalkSpeed else 0)
end
function FighterStateService.Get(character: Model): Fighter?
	return fighters[character]
end
function FighterStateService.CanStartAbility(fighter: Fighter): boolean
	return AbilityState.allowsCast(fighter.logic.mode) and not (fighter.sleep and fighter.sleep.active)
end
function FighterStateService.Reset()
	for character in fighters do FighterStateService.Remove(character) end
end

function FighterStateService.SetWalkSpeed(character: Model, speed: number)
 walkSpeeds[character]=speed
	local fighter = fighters[character]
	if fighter and fighter.movement then
		fighter.movement.walkSpeed = speed
	else
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.WalkSpeed = effectiveSpeed(character,speed) end
	end
end
function FighterStateService.RefreshWalkSpeed(character:Model)
 -- A fresh NPC can receive its first slow during a stun. At that point
 -- Humanoid.WalkSpeed is temporarily zero and the lock holds its base speed.
 if character:FindFirstChildOfClass("Humanoid") then
  FighterStateService.SetWalkSpeed(character,FighterStateService.GetWalkSpeed(character))
 end
end

-- The guard volley and explosive kunai share one slow. Never shorten a
-- longer effect or refresh movement after a newer cast has taken over.
function FighterStateService.ApplyKunaiSlow(model: Model, duration: number)
	local untilAt = Workspace:GetServerTimeNow() + duration
	if ((model:GetAttribute("KunaiSlowUntil") or 0) :: number) >= untilAt then return end
	model:SetAttribute("KunaiSlowUntil", untilAt)
	FighterStateService.RefreshWalkSpeed(model)
	task.delay(duration, function()
		if model.Parent and model:GetAttribute("KunaiSlowUntil") == untilAt then
			model:SetAttribute("KunaiSlowUntil", nil)
			FighterStateService.RefreshWalkSpeed(model)
		end
	end)
end

function FighterStateService.GetOrCreate(character: Model): Fighter?
	if Structures.isStructure(character:GetAttribute("EntityKind")) then return nil end
	if fighters[character] then return fighters[character] end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not character:IsDescendantOf(Workspace) or not humanoid or not root or not root:IsA("BasePart") then return nil end
	-- Lane poses and forest skins are procedural. Neither loads animation tracks.
	if character:GetAttribute("EntityKind") ~= "Minion" and not character:GetAttribute("NpcSkin") and not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	local fighter: Fighter = {
		character = character, humanoid = humanoid, root = root, player = Players:GetPlayerFromCharacter(character),
		sleep = nil, logic = State.new(), profileId = Config.DefaultProfile, profile = Config.Profiles[Config.DefaultProfile],
		revision = 0, connections = {}, movement = nil, networkLease = nil,
	}
	local heroId = character:GetAttribute("HeroId")
	local hero = if typeof(heroId) == "string" then Heroes.Heroes[heroId] else nil
	if (fighter.player or character:GetAttribute("TrainingBotId")) and hero then
		fighter.profileId = hero.Profile
		fighter.profile = Config.Profiles[hero.Profile] or Config.Profiles[Config.DefaultProfile]
	end
	fighters[character] = fighter
	Grid.track(character, root, humanoid)
	FighterStateService.IndexRevision += 1
	Life.Register(character)
	table.insert(fighter.connections, humanoid.Died:Connect(function()
		State.Kill(fighter.logic)
		restoreMovement(fighter)
		FighterStateService.Publish(fighter)
	end))
	table.insert(fighter.connections, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(Workspace) then FighterStateService.Remove(character) end
	end))
	if humanoid.Health <= 0 then State.Kill(fighter.logic) end
	FighterStateService.Publish(fighter)
	return fighter
end

local function lockMovement(fighter: Fighter)
	local humanoid, root = fighter.humanoid, fighter.root
	if not fighter.movement then
		local canOwn = root:CanSetNetworkOwnership()
		fighter.movement = {
			walkSpeed = humanoid.WalkSpeed, jumpPower = humanoid.JumpPower,
			jumpHeight = humanoid.JumpHeight, autoRotate = humanoid.AutoRotate,
			ownershipAuto = if fighter.networkLease then fighter.networkLease.automatic elseif canOwn then root:GetNetworkOwnershipAuto() else true,
			owner = if fighter.networkLease then fighter.networkLease.owner elseif canOwn then root:GetNetworkOwner() else nil, ownershipChanged = canOwn,
		}
		if canOwn then root:SetNetworkOwner(nil) end
	end
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.Jump = false
	humanoid.AutoRotate = false
	if not root.Anchored then
		local vertical = root.AssemblyLinearVelocity.Y
		if vertical ~= vertical or math.abs(vertical) == math.huge then vertical = 0 end
		root.AssemblyLinearVelocity = Vector3.new(0, math.clamp(vertical, -fighter.profile.MaxKnockbackSpeed, fighter.profile.MaxKnockbackSpeed), 0)
	end
end
function FighterStateService.LockCast(fighter: Fighter, untilAt: number)
 fighter.castLockUntil=untilAt
 if untilAt>Workspace:GetServerTimeNow() then lockMovement(fighter)
 elseif fighter.logic.mode~="Stunned" then restoreMovement(fighter) end
end
function FighterStateService.Sleep(fighter: Fighter, now: number, duration: number?, attackBonus: boolean?)
 if fighter.humanoid.Health<=0 then return end
 fighter.logic.step=0
 Equipment.control(fighter.character)
 -- Overlapping dreams wake together. Keep the status identity for active drains.
 local prior=fighter.sleep
 local status=if prior and Sleep.isActive(prior,now) then prior else Sleep.new(now)
 fighter.sleep=status
 local deadline=now+(duration or 3)
 status.untilAt=math.max(status.untilAt,deadline)
 if attackBonus then
  local previous=(fighter.character:GetAttribute("SasukeGenjutsuUntil") or 0) :: number
  fighter.character:SetAttribute("SasukeGenjutsuUntil",math.max(previous,deadline))
 end
 fighter.logic.active=nil; fighter.logic.buffered=nil
 if fighter.logic.mode=="Attacking" then fighter.logic.mode="Idle" end
 fighter.character:SetAttribute("SleepUntil",status.untilAt)
 lockMovement(fighter); FighterStateService.Publish(fighter)
end
function FighterStateService.WakeSleep(fighter: Fighter)
 local status=fighter.sleep; if not status then return end
 Sleep.wake(status,true,0); fighter.sleep=nil
 if status.wakeSlowDuration and fighter.humanoid.Health>0 then
  fighter.character:SetAttribute("RinneganSlowUntil",Workspace:GetServerTimeNow()+status.wakeSlowDuration)
 end
 fighter.character:SetAttribute("SleepUntil",nil);fighter.character:SetAttribute("SasukeGenjutsuUntil",nil)
 if fighter.logic.mode~="Stunned" then restoreMovement(fighter) end
 FighterStateService.Publish(fighter)
end
local controls:{[Model]:{last:number,count:number}}=setmetatable({},{__mode="k"}) :: any
export type Recovery = {
 nextAttackAt:number, stunUntil:number, sleep:Sleep.Status?, castLockUntil:number?,
 controls:{last:number,count:number}?,
}
function FighterStateService.Capture(model:Model):Recovery?
 local fighter=fighters[model]
 if not fighter then return nil end
 local logic=fighter.logic
 return {
  nextAttackAt=logic.nextAttackAt,stunUntil=math.max(logic.stunUntil,logic.holdUntil or 0),
  sleep=if fighter.sleep then table.clone(fighter.sleep) else nil,castLockUntil=fighter.castLockUntil,
  controls=if controls[model] then table.clone(controls[model]) else nil,
 }
end
function FighterStateService.Resume(fighter:Fighter,saved:Recovery,now:number)
 -- Restore absolute deadlines without proccing equipment or applying stun resistance twice.
 controls[fighter.character]=saved.controls
 fighter.logic.nextAttackAt=math.max(fighter.logic.nextAttackAt,saved.nextAttackAt)
 if saved.stunUntil>now then
  State.Stun(fighter.logic,now,saved.stunUntil-now,true)
  lockMovement(fighter)
 end
 if saved.sleep and Sleep.isActive(saved.sleep,now) then
  fighter.sleep=table.clone(saved.sleep)
  fighter.character:SetAttribute("SleepUntil",saved.sleep.untilAt)
  lockMovement(fighter)
 end
 if saved.castLockUntil and saved.castLockUntil>now then FighterStateService.LockCast(fighter,saved.castLockUntil) end
 FighterStateService.Publish(fighter)
end
local function applyStun(fighter: Fighter, duration: number, interrupt: boolean)
	if fighter.humanoid.Health <= 0 or fighter.logic.mode == "Dead" then return end
	local now = Workspace:GetServerTimeNow()
	if fighter.character:GetAttribute("Arena") and duration>0 then
		local m=fighter.character
		if ((m:GetAttribute("ArenaShield") or 0) :: number)>now then return end
		local record=controls[m]
		if not record or now-record.last>=5 then record={last=now,count=0};controls[m]=record end
		if record.count>=3 then return end
		record.count+=1
		duration*=require(game.ReplicatedStorage.Shared.Game.ArenaRules).stun(record.count)
		record.last=math.max(record.last,now+duration)
	end
	local resistance=(fighter.character:GetAttribute("ItemTenacity") or 0) :: number
 State.Stun(fighter.logic, now, duration*(1-resistance*.01), interrupt)
	lockMovement(fighter)
	FighterStateService.Publish(fighter)
end

-- A channel owns its hold separately from ordinary stuns and their recovery.
function FighterStateService.HoldForChannel(fighter: Fighter, untilAt: number): () -> ()
	local logic = fighter.logic
	local root = fighter.root
	assert(not logic.holdUntil, "target already held")
	local wasAnchored = root.Anchored
	Equipment.control(fighter.character)
	logic.holdUntil = untilAt
	fighter.holdFrame = root.CFrame
	fighter.character:SetAttribute("SoulHeld", true)
	applyStun(fighter, 0, true)
	root.Anchored = true
	local released = false
	local function release()
		if released then return end
		released = true
		fighter.releaseHold = nil
		logic.holdUntil = nil
		fighter.holdFrame = nil
		fighter.character:SetAttribute("SoulHeld", nil)
		if root.Parent then root.Anchored = wasAnchored end
		State.Update(logic, Workspace:GetServerTimeNow())
		if logic.mode ~= "Stunned" then restoreMovement(fighter) end
		if fighters[fighter.character] == fighter then FighterStateService.Publish(fighter) end
	end
	fighter.releaseHold = release
	return release
end

function FighterStateService.Stun(fighter: Fighter, duration: number, interrupt: boolean)
	applyStun(fighter, math.clamp(duration, 0, fighter.profile.MaxStunDuration), interrupt)
end
function FighterStateService.StunSpell(fighter: Fighter, duration: number)
	if duration ~= duration or duration <= 0 or duration == math.huge then return end
	applyStun(fighter, duration, false)
end

function FighterStateService.CanCleanse(fighter: Fighter, now: number): boolean
 if fighter.logic.holdUntil or fighter.root.Anchored or (fighter.sleep and fighter.sleep.active) then return false end
 return fighter.logic.stunUntil>now or ((fighter.character:GetAttribute("KakashiRootUntil") or 0) :: number)>now
end

function FighterStateService.Cleanse(fighter: Fighter, now: number)
 local logic=fighter.logic
 fighter.character:SetAttribute("KakashiRootUntil",nil)
 if logic.mode=="Stunned" then
  if logic.nextAttackAt==logic.stunUntil then logic.nextAttackAt=now end
  logic.stunUntil=now
  State.Update(logic,now)
  restoreMovement(fighter)
 end
 FighterStateService.RefreshWalkSpeed(fighter.character)
 FighterStateService.Publish(fighter)
end

function FighterStateService.Update(fighter: Fighter, now: number)
 releaseNetworkLease(fighter,now)
 local effects=fighter.resumedEffects
 if effects then
  local changed=false
  for key,deadline in effects do
   if deadline>now then continue end
   effects[key]=nil
   if fighter.character:GetAttribute(key)==deadline then changed=true end
  end
  if not next(effects) then fighter.resumedEffects=nil end
  if changed then FighterStateService.RefreshWalkSpeed(fighter.character) end
 end
 local frame = fighter.holdFrame
 if frame and fighter.humanoid.Health > 0 and fighter.root.Parent and fighter.root.CFrame ~= frame then
  fighter.root.CFrame = frame
 end
 if fighter.castLockUntil then
  if now>=fighter.castLockUntil or fighter.humanoid.Health<=0 then
   fighter.castLockUntil=nil;if fighter.logic.mode~="Stunned" then restoreMovement(fighter) end
  else lockMovement(fighter) end
 end
 local chibaku=fighter.character:GetAttribute("ChibakuSlowUntil")
 if typeof(chibaku)=="number" and now>=chibaku then
  fighter.character:SetAttribute("ChibakuSlowUntil",nil);FighterStateService.SetWalkSpeed(fighter.character,FighterStateService.GetWalkSpeed(fighter.character))
 end
 local slow=fighter.character:GetAttribute("RinneganSlowUntil")
 if typeof(slow)=="number" and (now>=slow or fighter.humanoid.Health<=0) then
  fighter.character:SetAttribute("RinneganSlowUntil",nil)
  FighterStateService.SetWalkSpeed(fighter.character,FighterStateService.GetWalkSpeed(fighter.character))
 end
 if fighter.sleep and (fighter.humanoid.Health<=0 or Sleep.update(fighter.sleep,now)) then FighterStateService.WakeSleep(fighter) end
	if fighter.humanoid.Health <= 0 then
		if fighter.logic.mode ~= "Dead" then
			State.Kill(fighter.logic)
			restoreMovement(fighter)
			FighterStateService.Publish(fighter)
		end
		return
	end
	if fighter.sleep and fighter.sleep.active then lockMovement(fighter) end
	if State.Update(fighter.logic, now) then
		if fighter.logic.mode ~= "Stunned" then restoreMovement(fighter) end
		FighterStateService.Publish(fighter)
	end
end

function FighterStateService.GetAll(): { [Model]: Fighter }
	return fighters
end

local function bindPlayer(player: Player)
	if playerConnections[player] then return end
	local function bindCharacter(character: Model)
		task.spawn(function()
			local humanoid = character:WaitForChild("Humanoid", Config.CharacterReadyTimeout)
			local root = character:WaitForChild("HumanoidRootPart", Config.CharacterReadyTimeout)
			local deadline = os.clock() + Config.CharacterReadyTimeout
			while player.Character == character and player.Parent == Players and not character:IsDescendantOf(Workspace) and os.clock() < deadline do
				game:GetService("RunService").Heartbeat:Wait()
			end
			if humanoid and root and player.Parent == Players and player.Character == character then
				FighterStateService.GetOrCreate(character)
			end
		end)
	end
	playerConnections[player] = {
		player.CharacterAdded:Connect(bindCharacter),
		player.CharacterRemoving:Connect(FighterStateService.Remove),
	}
	if player.Character then bindCharacter(player.Character) end
end

function FighterStateService.Start()
	if started then return end
	started = true
	Players.PlayerAdded:Connect(bindPlayer)
	local function releasePlayer(player: Player)
		if player.Character then FighterStateService.Remove(player.Character) end
		for character, fighter in fighters do
			if fighter.player == player then FighterStateService.Remove(character) end
		end
		local connections = playerConnections[player]
		if connections then
			for _, connection in connections do connection:Disconnect() end
		end
		playerConnections[player] = nil
	end
	-- Give the match its snapshot before removing player-owned state.
	Players.PlayerRemoving:Connect(function(player) task.defer(releasePlayer, player) end)
	for _, player in Players:GetPlayers() do bindPlayer(player) end
end

function FighterStateService.Illusion(target: Model, now: number)
	local fighter = FighterStateService.GetOrCreate(target)
	if fighter then FighterStateService.Sleep(fighter,now,3,true) end
end
Equipment.bindCombat(FighterStateService.RefreshWalkSpeed, FighterStateService.Illusion)

return FighterStateService
