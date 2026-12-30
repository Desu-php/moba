--!strict
local Views = require(script.Parent.NpcViews)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CameraRules = require(Shared.Combat.CombatCameraRules)
local AttackRules = require(Shared.Combat.BasicAttackRules)
local NagatoMotion=require(script.Parent.NagatoMotion)
local CastMotion=require(script.Parent.CastMotion)
local KakashiCasts=require(Shared.Combat.KakashiCastPoses)
local MadaraMotion = require(script.Parent.MadaraMotion)
local MadaraCasts = require(Shared.Combat.MadaraCastPoses)
local SasukePoses = require(Shared.Combat.SasukePoses)
local ChidoriTiming = require(Shared.Abilities.ChidoriTiming)
local Poses = require(Shared.Combat.HeroPoses)
local Windup = require(Shared.Config.MinionConfig).Windup
local Guard = require(script.Parent.GuardCostume)
local Visibility = require(script.Parent.KamuiVisibility)
local Config = require(Shared.Config.AbilityConfig)
local Combat = require(Shared.Config.CombatConfig)
local Ids = require(Shared.Config.AnimationIds)
local RigJoints = require(Shared.Combat.RigJoints)
local Reaction = require(Shared.Combat.HitReaction)
type Prediction = { serial: number, hitAt: number, id: number, key: string, at: number, duration: number }
type Rig = { visual: Model, model: Model, humanoid: Humanoid, root: BasePart, joints: { RigJoints.Entry }, poses: { [Instance]: CFrame },
	tracks: { [string]: AnimationTrack }, animations: { Animation }, animate: LocalScript?, animateEnabled: boolean,
	key: string, track: AnimationTrack?, owned: boolean, wood: boolean, guard: string?, weapon: Guard.Weapon? }
local ItachiMotion = require(script.Parent.ItachiMotion)
local ZabuzaMotion = require(script.Parent.ZabuzaMotion)
local NejiMotion = require(script.Parent.NejiMotion)
local ObitoMotion = require(script.Parent.ObitoMotion)
local SharedCasts = require(Shared.Combat.SasukeCastPoses)
local GuyMotion = require(script.Parent.GuyMotion)
local Motion = {}
local rigs: { [Model]: Rig } = {}
local prediction: Prediction? = nil
local started = false
local nextScan = 0
function Motion.Predict(id: number, key: string, at: number, duration: number, serial: number, hitAt: number)
	prediction = { serial = serial, hitAt = hitAt, id = id, key = key, at = at, duration = duration }
end
function Motion.StopPrediction(id: number?) if not id or (prediction and prediction.id == id) then prediction = nil end end
local function remove(model: Model)
	local rig = rigs[model]; if not rig then return end
	for _, entry in rig.joints do if entry.joint.Parent then entry.joint.Transform = CFrame.identity end end
	for _, track in rig.tracks do track:Stop(0); track:Destroy() end
	for _, animation in rig.animations do animation:Destroy() end
	if rig.animate and rig.animate.Parent then rig.animate.Enabled = rig.animateEnabled end
	rigs[model] = nil
end
local function bind(model: Model)
	local visual=Views.get(model)
	local existing=rigs[model]
	if existing and existing.visual~=visual then remove(model); existing=nil end
	if visual==model and model:GetAttribute("NpcSkin") then return end
	if existing then
		-- Complete R15 clones keep the same limbs for their whole lifetime.
		if #existing.joints==15 and (visual~=model or model:GetAttribute("RasenganHelper")==true) then return end
		existing.joints = RigJoints.Collect(visual)
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid"); local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or (visual==model and humanoid.RigType ~= Enum.HumanoidRigType.R15) or not root or not root:IsA("BasePart") then return end
	local joints = RigJoints.Collect(visual)
	if #joints == 0 then return end -- Refresh as streamed limbs arrive; do not require 15 legacy motors.
	local localOwner = model == Players.LocalPlayer.Character
	local animate = model:FindFirstChild("Animate")
	local scriptAnimate = if localOwner and animate and animate:IsA("LocalScript") then animate else nil
	local rig: Rig = { visual=visual, model = model, humanoid = humanoid, root = root, joints = joints, poses = {}, tracks = {}, animations = {},
		animate = scriptAnimate, animateEnabled = if scriptAnimate then scriptAnimate.Enabled else false,
		key = "", track = nil, owned = localOwner, wood = visual ~= model and visual:GetAttribute("HeroId") == "Madara",
		guard = if model:GetAttribute("GuardName") then visual.Name else nil,
		weapon = if model:GetAttribute("GuardRanged") then Guard.weapon(visual) else nil }
	if scriptAnimate and model:GetAttribute("HeroId") then
		scriptAnimate.Enabled = false
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then for _, track in animator:GetPlayingAnimationTracks() do if track.Priority == Enum.AnimationPriority.Core then track:Stop(0.1) end end end
	end
	rigs[model] = rig
end
local function moving(rig: Rig): boolean
	return (rig.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 1.5
end
local function locomotionKey(rig: Rig): string
	return if moving(rig) or rig.model:GetAttribute("SummonMoving")==true then "Run" else "Idle"
end
local strideJoints = {Root=true, LeftHip=true, LeftKnee=true, LeftAnkle=true, RightHip=true, RightKnee=true, RightAnkle=true} :: {[string]: boolean}
local function swingDuration(model: Model): number
	return (model:GetAttribute("SummonSwingDuration") or 0) :: number
end
-- Both a hero and a copy keep their feet planted through recovery.
-- A pending charge is visible immediately. ReadyAt alone can outlive a consumed charge.
local function lightningReady(model: Model, hero: string?, now: number): number?
	if hero == "Sasuke" and model:GetAttribute("ChidoriHeld") and model:GetAttribute("ChidoriVariant") == "Chidori" then
		return model:GetAttribute("ChidoriReadyAt") :: number?
	elseif hero == "Kakashi" then
		local ready = (model:GetAttribute("RaikiriReadyAt") or 0) :: number
		if ready > now or ((model:GetAttribute("RaikiriUntil") or 0) :: number) > now then return ready end
	end
	return nil
end

local function active(rig: Rig, now: number, hero: string?, chargeReady: number?): (string, number, number, ...boolean)
	local model = rig.model
	if rig.guard then
		if model:GetAttribute("CombatState") == "Stunned" then return "Stun", now, 1 end
		local start = model:GetAttribute("GuardAttackAt")
		local ranged = model:GetAttribute("GuardRanged") == true
		local duration = (if ranged then Windup.Ranged else Windup.Melee) + .4
		if typeof(start) == "number" and now >= start and now < start + duration then
			local style = if ranged then "GuardThrow" elseif rig.guard == "AnbuWolf" then "GuardSlash" else "GuardCrush"
			return style, start, duration, true
		end
		return locomotionKey(rig), 0, 1
	end
 local cloneStrike=model:GetAttribute("CloneRasenganStrikeAt")
 if typeof(cloneStrike)=="number" and now<cloneStrike+.5 then return "RasenganStrike",cloneStrike,.5,true end
	local kcmUntil=model:GetAttribute("KcmRasenganActionUntil");local kcmAt=model:GetAttribute("KcmRasenganActionAt")
 if model:GetAttribute("KcmActive")==true and typeof(kcmUntil)=="number" and typeof(kcmAt)=="number" and now<kcmUntil then
  local action=model:GetAttribute("KcmRasenganAction")
  return if action=="RasenRangan" then "OdamaPrepare" elseif action=="RasenKyugan" then "KcmRasenganPull" else "KcmRasenganWave",kcmAt,kcmUntil-kcmAt
 end
 local sageUntil=model:GetAttribute("SageActionUntil");local sageAt=model:GetAttribute("SageActionAt")
 if typeof(sageUntil)=="number" and typeof(sageAt)=="number" and now<sageUntil then
  return if model:GetAttribute("SageAction")=="ChoOdama" then "OdamaStrike" else "RasenganStrike",sageAt,sageUntil-sageAt
 end
	local throwAt=model:GetAttribute("RasenshurikenThrowAt")
 if typeof(throwAt)=="number" and now>=throwAt and now<throwAt+.8 then return "RasenshurikenThrow",throwAt,.8 end
	local variant = model:GetAttribute("RasenganVariant")
	local technique = if variant=="PlanetaryRasengan" then "Odama" elseif variant=="RasenRenShuriken" then "Rasenshuriken" elseif variant == "Odama" or variant == "Rasenshuriken" then variant else "Rasengan"
	local function attackKey(key: string): string
		return if model:GetAttribute("RasenganHeld") == true and (string.match(key,"^Punch%d$") or key == "HeavyPunch") then technique.."Strike" else key
	end
	if model:GetAttribute("NativeMeditationClone")==true then return "Meditation",now,1 end
	local sageReady=model:GetAttribute("SageReadyAt")
 if model:GetAttribute("SagePhase")=="Preparing" and typeof(sageReady)=="number" and now<sageReady then return "SagePrepare",now,1 end
 local rangedUntil=model:GetAttribute("RangedPreparingUntil");local rangedAt=model:GetAttribute("RangedCastStartedAt")
 if typeof(rangedUntil)=="number" and typeof(rangedAt)=="number" and now<rangedUntil then
  if now<rangedAt+1.3 then return "RasenganPrepare",rangedAt,1.3 else return "RasenganStrike",rangedAt+1.3,.2 end
 end
 local selfPause = model:GetAttribute("RasenganSelfPauseUntil")
	local ownPause = typeof(selfPause)=="number" and now<selfPause
	local phase = model:GetAttribute("RasenganPhase")
	local impact = model:GetAttribute("RasenganImpactAt")
	if phase=="Consumed" and ownPause and typeof(impact)=="number" and impact>now then
		local impactDelay = if technique == "Rasenshuriken" then .5 else 1
		return technique.."Strike",impact-impactDelay,impactDelay
	end
	local rasenganAt = model:GetAttribute("RasenganStartedAt"); local ready = model:GetAttribute("RasenganReadyAt")
	-- Begin gathering immediately, including the one-second selection window.
	-- Presentation alone never introduces a new movement or input lock.
	if phase=="Preparing" and typeof(rasenganAt)=="number" and typeof(ready)=="number" and now>=rasenganAt and now<ready then return technique.."Prepare",rasenganAt,ready-rasenganAt end
	if model:GetAttribute("RasenganHelper")==true then return "RasenganHelper",0,1 end
	if model:GetAttribute("CombatState") == "Stunned" then
		-- A self-ward roots its owner via StunSpell on the very same tick.
		-- Only its brief palm motion may play over that lock.
		if hero == "Obito" and model:GetAttribute("ObitoClip") == "CastFireWard"
			and ((model:GetAttribute("ObitoBarrierUntil") or 0) :: number) > now then
			local at, ends = model:GetAttribute("ObitoClipAt"), model:GetAttribute("ObitoClipUntil")
			if typeof(at) == "number" and typeof(ends) == "number" and now < ends then
				return "CastFireWard", at, ends-at
			end
		end
		return "Stun", now, 1
	end
	-- Take priority over the tail of a previous melee swing and its local prediction.
	if chargeReady and now < chargeReady then
		return "RaikiriCharge", chargeReady - ChidoriTiming.Charge, ChidoriTiming.Charge
	end
	if hero == "Sasuke" or hero == "Kakashi" then
		local lightningImpact = model:GetAttribute(if hero == "Kakashi" then "RaikiriImpactAt" else "ChidoriImpactAt")
		if typeof(lightningImpact) == "number" and now >= lightningImpact and now < lightningImpact + ChidoriTiming.Impact then
			local nextCast = model:GetAttribute(if hero == "Kakashi" then "KakashiGestureAt" else "SasukeCastPoseAt")
			if typeof(nextCast) ~= "number" or nextCast <= lightningImpact then return "ChidoriImpact", lightningImpact, ChidoriTiming.Impact end
		end
	end
	local ability = model:GetAttribute("AbilityId")
	if typeof(ability) == "string" and ability ~= "" then
		local at = model:GetAttribute("AbilityStartedAt"); local ends = model:GetAttribute("AbilityEndsAt")
		if typeof(at) == "number" and typeof(ends) == "number" and now < ends then return ability, at, ends - at end
	end
	local intent = if rig.owned then prediction else nil
	if hero == "Nagato" then
		local last = (model:GetAttribute("CombatLastAttackAt") or 0) :: number
		if intent and now < intent.at + intent.duration then last = math.max(last, intent.at) end
		local id, at, duration = NagatoMotion.gesture(model, now, last)
		if id then return id, at, duration end
	end
	if hero == "Madara" then
		local avatar = ((model:GetAttribute("MadaraForm") or 0) :: number) >= 2
		if rig.wood then
			local swing = model:GetAttribute("SummonSwingAt")
			local duration = swingDuration(model)
			if not avatar and typeof(swing) == "number" and now < swing + duration then
				return "Punch1", swing, duration, true
			end
		else
			local key, at, duration = MadaraMotion.gesture(model, now, if intent and now < intent.at + intent.duration then intent.at else 0)
			if key then return key, at, duration end
		end
		-- Susanoo's separate arms perform the actual strike in the large forms.
		if avatar and not rig.wood and now < ((model:GetAttribute("CombatAttackEndsAt") or 0) :: number) then return "Idle", 0, 1 end
		if avatar or rig.wood then return locomotionKey(rig), 0, 1 end
	end
	-- Accepted gestures take over an earlier swing, including its prediction.
	-- A later attack may then take ownership during the recovery.
	if hero == "Kakashi" or hero == "Sasuke" or hero == "Obito" then
		local attack = (model:GetAttribute("CombatLastAttackAt") or 0) :: number
		if intent and now < intent.at + intent.duration then attack = math.max(attack, intent.at) end
		if hero == "Kakashi" then
			local at = model:GetAttribute("KakashiGestureAt")
			local id = tostring(model:GetAttribute("KakashiGesture"))
			local duration = KakashiCasts.duration[id]
			if typeof(at) == "number" and duration and at >= attack and now < at + duration then return id, at, duration end
		elseif hero == "Sasuke" then
			local at, ends = model:GetAttribute("SasukeCastPoseAt"), model:GetAttribute("SasukeCastPoseUntil")
			if typeof(at) == "number" and typeof(ends) == "number" and at >= attack and now < ends then
				local id = tostring(model:GetAttribute("SasukeCastPose"))
				if CastMotion.has(hero, id) then return id, at, ends-at end
				return "SasukeCast:" .. id, at, ends-at
			end
			if model:GetAttribute("SasukeCastPose") == "KirinBoost" then
				local readyAt = (model:GetAttribute("KirinReadyAt") or 0) :: number
				local start = SharedCasts.resumeKirin(now, readyAt, attack)
				if start then return "SasukeCast:KirinPrepare", start, readyAt-start end
			end
		else
			local at, ends = model:GetAttribute("ObitoClipAt"), model:GetAttribute("ObitoClipUntil")
			local id = model:GetAttribute("ObitoClip")
			if typeof(id) == "string" and typeof(at) == "number" and typeof(ends) == "number" and at >= attack and now < ends then
				return id, at, ends-at
			end
		end
	end
	if intent and now < intent.at + intent.duration then return attackKey(intent.key), intent.at, intent.duration, true end
	local swingAt = model:GetAttribute("SummonSwingAt")
	if typeof(swingAt) == "number" then
		local length = swingDuration(model)
		if now < swingAt + length then return "Punch" .. tostring(model:GetAttribute("SummonSwingStep") or 1), swingAt, length, true end
	end
	local ends, at = model:GetAttribute("CombatAttackEndsAt"), model:GetAttribute("CombatLastAttackAt")
	if typeof(ends) == "number" and typeof(at) == "number" and now < ends then
		local profile = Combat.Profiles[tostring(model:GetAttribute("CombatProfileId"))]
		local move = if profile then AttackRules.strike(profile.MeleeStyle, (model:GetAttribute("CombatStrikeStep") or 1) :: number) else nil
		return attackKey(if move then move.key else "Punch1"), at, ends - at, model:GetAttribute("EntityKind") == "Hero"
	end
	return locomotionKey(rig), 0, 1
end
local function hasPublished(rig: Rig, key: string, at: number, duration: number): boolean
	local animator = rig.humanoid:FindFirstChildOfClass("Animator"); if not animator then return false end
	local profile = Combat.Profiles[tostring(rig.model:GetAttribute("CombatProfileId"))] or Combat.Profiles.Default
	local set = Ids[profile.AnimationSet]; local id = if set then set[key] else nil
	if not id or id == "" or rig.model:GetAttribute("EntityKind") == "Summon" then return false end
	local m1 = key == "HeavyPunch" or string.match(key, "^Punch%d$") ~= nil
	-- M1 tracks belong to AnimationController, including local prediction. Observers only inspect replication.
	if rig.owned and not m1 and rig.model:GetAttribute("TrackReady_" .. key) == true then
		local track = rig.tracks[key]
		if not track then
			local animation = Instance.new("Animation"); animation.AnimationId = id; table.insert(rig.animations, animation)
			local ok, loaded = pcall(function() return animator:LoadAnimation(animation) end)
			if ok then track = loaded; rig.tracks[key] = loaded end
		end
		if track and track.Length > 0 then
			if rig.track ~= track or rig.key ~= key then
				if rig.track then rig.track:Stop(Combat.AnimationFadeTime) end
				track.Looped = key == "Stun"
				track.Priority = Enum.AnimationPriority.Action
				track:Play(Combat.AnimationFadeTime)
				if not track.Looped then track.TimePosition = math.min(math.max(0, workspace:GetServerTimeNow() - at), duration) end
				rig.track = track
			end
		end
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.Animation and track.Animation.AnimationId == id and track.Length > 0 and track.IsPlaying then return true end
	end
	return false
end
local flat = Vector3.new(1, 0, 1)
local function swingTurn(rig: Rig, now: number, at: number, duration: number): CFrame?
	local model = rig.model
	if rig.owned or rig.visual ~= model or model:GetAttribute("CombatState") ~= "Attacking" then return nil end
	local profile = Combat.Profiles[tostring(model:GetAttribute("CombatProfileId"))]
	if not profile or profile.MaxTargetDistance > AttackRules.MaxTurnReach then return nil end
	local turn = AttackRules.swingTurn(now, at, at + duration)
	if turn <= 0 then return nil end
	local focus = model:FindFirstChild("MeleeFocus")
	local target = if focus and focus:IsA("ObjectValue") then focus.Value else nil
	local body = if target and target.Parent then target:FindFirstChild("HumanoidRootPart") else nil
	if not body or not body:IsA("BasePart") then return nil end
	local direction = rig.root.CFrame:VectorToObjectSpace((body.Position - rig.root.Position)*flat)*flat
	if direction.Magnitude < .05 then return nil end
	return CFrame.Angles(0, math.atan2(-direction.X, -direction.Z)*turn, 0)
end
-- Apply a root-space frame outside the animated root joint.
local function present(joint: RigJoints.Joint, frame: CFrame)
	local attachment = if joint:IsA("AnimationConstraint") then joint.Attachment0 else nil
	local base = if joint:IsA("Motor6D") then joint.C0 elseif attachment then attachment.CFrame else CFrame.identity
	joint.Transform = base:Inverse()*frame*base*joint.Transform
end
function Motion.GetDiagnostics(model: Model): (string?, number)
	local rig = rigs[model]; if not rig then return nil, 0 end
	local moved = 0
	for _, entry in rig.joints do local x, y, z = entry.joint.Transform:ToOrientation(); if math.abs(x) + math.abs(y) + math.abs(z) > 0.05 then moved += 1 end end
	return rig.key, moved
end
function Motion.Start()
	if started then return end; started = true
	Players.LocalPlayer.CharacterRemoving:Connect(function(model) prediction = nil; remove(model) end)
	-- A pooled clone can reappear between the periodic discovery passes.
	Views.mounted.Event:Connect(bind)
	-- Animator evaluates after PreAnimation. Apply fallback joint transforms in PreSimulation.
	RunService.PreSimulation:Connect(function(dt)
		local now = workspace:GetServerTimeNow()
		if now >= nextScan then
			nextScan = now + 0.25
			for _, player in Players:GetPlayers() do if player.Character then bind(player.Character) end end
			local summons = workspace:FindFirstChild("HeroSummons")
			if summons then for _, model in summons:GetChildren() do if model:IsA("Model") then bind(model) end end end
			local visuals = workspace:FindFirstChild("LocalHeroVFX")
			if visuals then for _, model in visuals:GetChildren() do if model:IsA("Model") and model:GetAttribute("RasenganHelper")==true then bind(model) end end end
		end
		-- A crowd shares the same sampled idle/run transforms for this frame.
		-- Each rig still blends from its own last pose and reacts independently.
		local locomotion: {[string]: {[string]: CFrame}} = {}
		local view = CameraRules.view(workspace.CurrentCamera)
		debug.profilebegin("Combat.HeroPose")
		for model, rig in rigs do
			if rig.visual~=Views.get(model) or not model:IsDescendantOf(workspace) or rig.humanoid.Health <= 0 then remove(model); continue end
			if rig.guard then Guard.drawCast(model,now,view) end
			if rig.owned and model:GetAttribute("HeroId") then
				local animate = model:FindFirstChild("Animate")
				if animate and animate:IsA("LocalScript") then
					if not rig.animate then rig.animate = animate; rig.animateEnabled = animate.Enabled end
					animate.Enabled = false
				end
			end
			if not rig.owned and not CameraRules.intersects(view, rig.root.Position, 8) then
				-- Large forms and linked throws can reach into the frame.
				local large = model:GetAttribute("KuramaActive") or ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3
					or ((model:GetAttribute("MadaraForm") or 0) :: number) >= 2
				if not (large and CameraRules.intersects(view, rig.root.Position, 40)) and not GuyMotion.victim(model, now) then
					if rig.weapon then Guard.extend(rig.weapon,nil,0) end
					continue
				end
			end
			if (rig.wood or model:GetAttribute("NativeNarutoClone")==true) and model:GetAttribute("CombatState")~="Stunned"
				and not model:GetAttribute("RasenganVisible")
				and now >= ((model:GetAttribute("SummonSwingAt") or 0) :: number)+swingDuration(model)
				and now >= ((model:GetAttribute("CloneRasenganStrikeAt") or 0) :: number)+.5
				and now >= ((model:GetAttribute("PawHitAt") or 0) :: number)+.44
				and now >= ((model:GetAttribute("ChidoriHitAt") or 0) :: number)+.62
				and now >= ((model:GetAttribute("MeleeHitAt") or 0) :: number)+.18
				and not GuyMotion.victim(model,now) then
				local key=if model:GetAttribute("SummonMoving")==true then "Run" else "Idle"
				if rig.wood then MadaraMotion.update(model, rig.visual, now, dt, key) end
				local targets=locomotion[key]
				if not targets then
					targets={}
					for name,angle in Poses.sample(key,now,0) do
						local cf=CFrame.Angles(angle[1],angle[2],angle[3])
						if name=="Root" and angle[4] then cf=CFrame.new(angle[5] or 0,angle[4],angle[6] or 0)*cf end
						targets[name]=cf
					end
					locomotion[key]=targets
				end
				local alpha=1-math.exp(-Config.Visual.BlendSpeed*dt)
				rig.key=key
				for _,entry in rig.joints do
					local joint=entry.joint
					if not joint.Parent then continue end
					local current=(rig.poses[joint] or CFrame.identity):Lerp(targets[entry.key] or CFrame.identity,alpha)
					rig.poses[joint]=current
					joint.Transform=current
				end
				continue
			end
			local hero = if rig.wood then "Madara" else model:GetAttribute("HeroId") :: string?
			local chargeReady = lightningReady(model, hero, now)
			local key, at, duration, planted = active(rig, now, hero, chargeReady)
			local lightning = (key == "ChidoriImpact" and (hero == "Kakashi" or model:GetAttribute("ChidoriVariant") == "Chidori"))
				or (chargeReady ~= nil and (key == "RaikiriCharge" or key == "Idle" or key == "Run" or key:find("Punch") ~= nil))
			if rig.weapon then
				local elapsed = now - at - Guard.throwAt
				local aim = if key == "GuardThrow" and elapsed >= 0 then model:GetAttribute("GuardAim") else nil
				Guard.extend(rig.weapon,if typeof(aim)=="Vector3" and Visibility.visibleAt(aim) then aim else nil,elapsed)
			end
			if hero == "Madara" then MadaraMotion.update(model, rig.visual, now, dt, key) end
			if rig.track and rig.key ~= key then rig.track:Stop(Combat.AnimationFadeTime); rig.track = nil end
			local holding = model:GetAttribute("RasenganVisible")==true and (key=="Idle" or key=="Run")
			local summonEnd = (model:GetAttribute("SummonGestureUntil") or 0) :: number
			local summoning = now < summonEnd and key ~= "Stun"
			local kakashiAction = hero == "Kakashi" and KakashiCasts.duration[key] ~= nil
			local linked = GuyMotion.victim(model,now)
			local published = key ~= "Run" and key ~= "Idle" and not linked and hero ~= "Obito" and hero ~= "Madara"
				and hero ~= "Itachi" and hero ~= "Zabuza" and hero ~= "Neji" and hero ~= "Guy"
				and not lightning and not kakashiAction and not summoning and not holding and not (hero and CastMotion.has(hero, key)) and hasPublished(rig, key, at, duration)
			rig.key = key
			local turn = if planted then swingTurn(rig, now, at, duration) else nil
			if published then
				for _,entry in rig.joints do
					entry.joint.Transform*=Reaction.Offset(model,entry.key,now)
					if turn and entry.key == "Root" then present(entry.joint, turn) end
				end
				table.clear(rig.poses); continue
			end
			if not linked and not hero and not rig.guard and not model:GetAttribute("KakashiLightningClone") and (key == "Idle" or key == "Run") then
				for _, entry in rig.joints do if entry.joint.Parent then entry.joint.Transform = Reaction.Offset(model,entry.key,now) end end
				table.clear(rig.poses); continue
			end
			local progress=math.clamp((now-at)/math.max(.001,duration),0,1)
			local serial: number? = nil
			local contact: number? = nil
			local strike: Poses.Pose? = nil
			local kicking = false
			if rig.guard and key:sub(1,5) == "Guard" then
				local throwing = key == "GuardThrow"
				local release = if throwing then Guard.throwAt else Windup.Melee
				contact = release / duration
				strike = Poses.melee(key,1,progress,contact)
			elseif rig.wood and key == "Punch1" then
				contact = ((model:GetAttribute("SummonSwingWindup") or 0) :: number) / duration
				strike = Poses.melee("Madara", 1, progress, contact)
			elseif hero == "Zabuza" and rig.visual ~= model and key:match("^Punch%d$") then
				serial, contact = math.floor(at * 10), ((model:GetAttribute("SummonSwingWindup") or 0) :: number) / duration
			elseif model:GetAttribute("EntityKind") == "Hero" and (key:match("^Punch%d$") or (hero=="Zabuza" and key=="HeavyPunch")) then
				local profile = Combat.Profiles[tostring(model:GetAttribute("CombatProfileId"))]
				if profile and profile.MeleeStyle == "Shinobi" and (profile.MaxTargetDistance <= 6 or hero=="Zabuza") then
					local intent = if rig.owned then prediction else nil
					local predicted = intent and intent.at == at and intent.key == key
					local numberInSeries = if predicted and intent then intent.serial else (model:GetAttribute("CombatAttackSerial") or 1) :: number
					local hit = if predicted and intent then intent.hitAt else model:GetAttribute("CombatAttackHitAt")
					local point = if typeof(hit) == "number" and hit > at and hit < at + duration then (hit-at)/duration else .36
					serial, contact = numberInSeries, point
					if not lightning and not kakashiAction then
						strike, kicking = Poses.melee(tostring(hero), numberInSeries, progress, point)
					end
				end
			end
			local pose: Poses.Pose = strike or Poses.sample(key,now,progress)
			-- Keep the shared running stride and trail the blade behind the hand.
			if rig.guard and key == "Run" then pose.RightWrist = {-1.52,0,0} end
			if hero=="Madara" then pose=MadaraCasts.apply(key, progress, pose) end
			local obitoFire = hero=="Obito" and (key=="CastFire" or key=="CastRanbu" or key=="CastFireWard")
			if obitoFire then pose=SharedCasts.sample(key,progress,pose) end
			if hero == "Sasuke" and not lightning and not CastMotion.has(hero, key) then
				pose = SasukePoses.sample(model, key, now, progress, pose, serial, contact)
			end
			-- Velocity may still reflect the previous run when prediction starts.
			local stepping = key == "Run" or (not planted and key ~= "RaikiriCharge" and key ~= "Idle" and key ~= "Stun" and
				(model:GetAttribute("SummonMoving") == true or (rig.humanoid.WalkSpeed > 0 and moving(rig))))
			local clipPose: {[string]: CFrame}? = nil
			local weight = 1
			-- A preparation helper is a bare copy: it has no hero of its own.
			local castHero = if model:GetAttribute("RasenganHelper") == true then "OrangeNinja" else hero
			local variant = model:GetAttribute("RasenganVariant")
			local castKey: string = if key == "RasenshurikenPrepare" and variant == "RasenRenShuriken" then "RasenRenPrepare" else key
			local phase = if CastMotion.Loops[castKey] then now % 1 else progress
			if summoning then
				local start = (model:GetAttribute("SummonGestureAt") or summonEnd) :: number
				castHero, castKey, phase = "Common", "Summon", (now-start)/math.max(.001,summonEnd-start)
			elseif hero == "Madara" and key == "NagatoGesture" then
				castHero = "Nagato"
				castKey = tostring(model:GetAttribute("NagatoGesture"))
				phase = NagatoMotion.phase(castKey, progress)
			elseif hero == "Nagato" then
				phase = NagatoMotion.phase(key, progress)
			elseif hero == "Madara" and key == "GunbaiGuard" then
				-- Bring the fan up quickly even for a long barrier.
				phase = math.min(1, (now-at)/.2)*.1 + .9*math.max(0,now-at-.2)/math.max(.01,duration-.2)
			end
			local castPose: {[string]: CFrame}? = nil
			if lightning and hero and not summoning then
				castPose = CastMotion.chidori(hero, key, progress, now - (chargeReady or at), contact)
			elseif castHero then
				castPose = CastMotion.sample(castHero, castKey, phase)
			end
			if castPose then
				clipPose = castPose
				-- Kakashi keeps turning toward the point the cast was aimed at.
				local focus = if kakashiAction then model:GetAttribute("KakashiFocus") else nil
				local dir = if typeof(focus) == "Vector3" then rig.root.CFrame:PointToObjectSpace(focus) else Vector3.zero
				if dir.Magnitude > 1 and castPose.Waist and castPose.Neck then
					local yaw = math.clamp(math.atan2(-dir.X, -dir.Z), -1.25, 1.25)
					local pitch = math.clamp(math.asin(dir.Unit.Y), -.58, .58)
					castPose.Waist = CFrame.Angles(0, yaw * .4, 0) * castPose.Waist
					castPose.Neck = CFrame.Angles(pitch, yaw * .6, 0) * castPose.Neck
				end
			elseif hero == "Zabuza" then
				clipPose = ZabuzaMotion.sample(model, now, key, progress, serial, contact)
			elseif hero == "Itachi" then
				clipPose, weight, kicking = ItachiMotion.sample(model, now, key, progress, serial, contact, rig.humanoid, at)
			elseif hero == "Neji" and key ~= "Stun" then
				clipPose = NejiMotion.sample(model, now, key, progress, serial, contact, at)
			elseif hero == "Obito" and not obitoFire and not summoning then
				clipPose, kicking = ObitoMotion.sample(key, progress, duration, serial, contact)
			end
			if holding and castHero then
				local carry = if variant == "RasenRenShuriken" then "RasenRenCarry" elseif variant == "Rasenshuriken" then "ShurikenCarry"
					elseif variant == "Odama" then "OdamaCarry" elseif model:GetAttribute("RasenganSagePrepared") == true and variant == "Rasengan" then "SageCarry"
					else "RasenganCarry"
				local upper = CastMotion.carry(castHero, carry, now)
				if upper then
					local joined: {[string]:CFrame} = clipPose or {}
					for joint, frame in upper do joined[joint] = frame end
					clipPose = joined
				end
			end
			local walking = stepping and not kicking and not summoning and (hero ~= "Neji" or model:GetAttribute("NejiCast") ~= "NejiSpin")
			if clipPose then
				-- Moving casts and summons replace only the upper body.
				-- Fold pelvic rotation into the waist to keep the aim of the take.
				if walking then
					if clipPose.Root and clipPose.Waist then clipPose.Waist = clipPose.Root.Rotation * clipPose.Waist end
					for joint in strideJoints do clipPose[joint] = nil end
				end
				if key ~= "Run" and key ~= "Idle" then pose = Poses.sample(if stepping then "Run" else "Idle", now, 0) end
			elseif walking and key ~= "Run" and (contact or hero=="Madara" or hero=="Obito"
				or hero=="Sasuke" or kakashiAction or key=="ShadowClones") then
				Poses.useStride(pose, now)
			end
			local guyCast = false
			if hero == "Guy" then
				local action, fraction, lift, depth = GuyMotion.action(model, now, pose)
				guyCast = action ~= nil
				if action and action ~= "Paired" then
					clipPose = CastMotion.sample("Guy", action, fraction)
					if clipPose and (lift ~= 0 or depth ~= 0) then clipPose.Root = CFrame.new(0,lift,depth)*clipPose.Root end
				end
			end
			-- Blend into the windup, then sample directly so short attacks reach full extension on time.
			local strideAlpha = 1 - math.exp(-Config.Visual.BlendSpeed * dt)
			local alpha = strideAlpha
			if lightning and not summoning and key ~= "Idle" and key ~= "Run" then
				alpha = if key == "ChidoriImpact" then 1 else math.clamp((now-at)/.07,alpha,1)
			elseif castPose and (summoning or hero=="Obito" or hero=="Nagato" or hero=="Madara") then
				alpha=math.clamp(phase*8,alpha,1)
			elseif clipPose and hero=="Sasuke" and (key~="Run" and key~="Idle") then alpha=math.clamp((now-at)/.07,alpha,1)
			elseif clipPose and hero=="Zabuza" then alpha=1-math.exp(-(if contact then 60 else 29)*dt)
			elseif clipPose and hero=="Itachi" then alpha=1-math.exp(-(if contact then 42 else 26)*dt)
			elseif clipPose and hero=="Neji" and (contact or model:GetAttribute("NejiCast")) then alpha=1
			elseif guyCast then
				-- Preserve individual strikes in the 60 ms barrage even at low frame rates.
				alpha = math.clamp((now - (model:GetAttribute("GuyCastAt") :: number)) / .07, alpha, 1)
			elseif contact and not summoning and (strike or hero == "Sasuke" or hero == "Obito") then
				alpha = math.max(alpha, math.clamp(progress / (contact * .45), 0, 1))
			end
			for _, entry in rig.joints do
				local motor = entry.joint
				if not motor.Parent then continue end
				local angle = pose[entry.key]
				local target = if angle then CFrame.Angles(angle[1], angle[2], angle[3]) else CFrame.identity
				if clipPose and clipPose[entry.key] then
					local frame = clipPose[entry.key]
					target = if weight == 1 then frame else target:Lerp(frame, weight)
				end
				if not clipPose and entry.key=="Root" and angle and angle[4] then target=CFrame.new(angle[5] or 0,angle[4],angle[6] or 0)*target end
				local previous = rig.poses[motor] or CFrame.identity
				local current = if walking and not guyCast and strideJoints[entry.key] then previous:Lerp(target, strideAlpha)
					elseif clipPose and hero=="Itachi" then ItachiMotion.blend(previous,target,alpha,dt)
					else previous:Lerp(target,alpha)
				rig.poses[motor] = current
				if linked and entry.key=="Root" then current=linked*current end
				motor.Transform = current*Reaction.Offset(model,entry.key,now)
				if turn and entry.key == "Root" then present(motor, turn) end
			end
		end
		Guard.finishCasts()
		debug.profileend()
	end)
end
return Motion
