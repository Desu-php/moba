--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Metrics=require(script.Parent.SimulationMetrics)
local forestCooldown=require(game:GetService("ReplicatedStorage").Shared.Config.JungleConfig).cooldown
-- Application layer for source-derived base melee variants. Domain modules own timers/rules;
-- Roblox services own entities, input admission, resource transactions and world effects.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Definitions = require(Shared.Abilities.NarutoDefinitions)
local Units = require(Shared.Abilities.WorldUnits)
local Rasengan = require(Shared.Abilities.RasenganState)
local Q = Rasengan.configure(Definitions.Rasengan)
local Variants=require(Shared.Abilities.RasenganVariants)
local Sleep=require(script.Parent.NarutoSleepService)
local Shuriken=require(script.Parent.RasenshurikenMeleeService)
local Thrown=require(script.Parent.RasenshurikenThrowService)
local ThrowRules=require(Shared.Abilities.RasenshurikenThrowRules)
local SageRasenganRules=require(Shared.Abilities.SageRasenganRules)
local SageRasengan=require(script.Parent.SageRasenganService)
local KcmRasenganRules=require(Shared.Abilities.KcmRasenganRules)
local KcmRasengan=require(script.Parent.KcmRasenganService)
local CloneState = require(Shared.Abilities.CloneState)
local CloneForms = require(Shared.Abilities.CloneFormRules)
local W = CloneState.configure(Definitions.Clones)
local Commands = require(Shared.Abilities.CloneCommands)
local Resource = require(Shared.Abilities.NarutoResources)
local ResourceRules = Resource.configure(Definitions.Hero, require(Shared.Config.NarutoStatsConfig).Progression.NativeMana)
local Sasuke=require(Shared.Abilities.SasukeDefinitions)
local SasukeResources=Resource.configure(Sasuke.Hero,require(Shared.Config.SasukeStatsConfig).Progression.NativeMana)

local Fighters = require(script.Parent.FighterStateService)
local Combat = require(script.Parent.CombatService)
local Hitboxes = require(script.Parent.HitboxService)
local Damage = require(script.Parent.DamageService)
local Stats = require(script.Parent.CharacterStatsService)
local Progression = require(script.Parent.HeroProgressionService)
local Teams = require(script.Parent.TeamService)
local Structures = require(script.Parent.StructureService)
local Summons = require(script.Parent.NarutoSummonService)
local Displacement = require(script.Parent.AbilityDisplacementService)
local RankPolicy=require(Shared.Abilities.NarutoRankPolicy)
local ClonePlan=require(Shared.Abilities.CloneCastPlan)
local Sage=require(Shared.Abilities.SageState)
local Meditation=require(Shared.Abilities.MeditationState)
local MeditationClones=require(script.Parent.MeditationCloneService)
local GamaDomain=require(Shared.Abilities.GamakichiState)
local Gama=require(script.Parent.GamakichiService)
local Kcm=require(script.Parent.NarutoKcmService)
local Kurama=require(script.Parent.NarutoKuramaService)
local Bomb=require(script.Parent.KuramaBombService)
local Extra=require(script.Parent.NarutoExtraRasenganService)
local Combo=require(script.Parent.NarutoComboService)
local Cloak=require(script.Parent.NarutoCloakService)
local ThreeHead=require(script.Parent.NarutoThreeHeadService)
local extraServices:{any}={Extra,Combo,Cloak,ThreeHead}
local Ranged=require(script.Parent.NarutoRangedService)
type Session = { variants: Variants.State, shurikenSnapshot: number, meditation: Meditation.State, meditationMode: boolean, meditationRecallAt: number, sage: Sage.State, gama: GamaDomain.State, q: Rasengan.State, clones: CloneState.State, commands: Commands.State, pool: Resource.Pool,
	sageTechniquesReady: boolean, character: Model?, target: Model?, life: number, selfStun: boolean, selfControlUntil: number,
	preparationStunned: boolean, nextPublish: number, connections: { RBXScriptConnection } }
local Service = { Visual = Instance.new("BindableEvent") }
local sessions: { [Player]: Session } = {}
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Artifact=require(script.Parent.EquipmentEffects)
local function spend(player:Player,amount:number,id:string?):boolean
 local s=sessions[player]
 local m=player.Character
 if not s or not m or s.character~=m then return false end
 local cost=GearPrice.price(m,id or "",amount)
 if not Resource.spend(s.pool,cost) then return false end
 Artifact.cast(m,id or "NarutoTechnique",cost,workspace:GetServerTimeNow(),nil)
 s.nextPublish=0
 return true
end
local started = false
-- KCM worker injects its authoritative current form, without dependency cycles.
-- Called at clone creation; existing clones retain their original profile on morph.
local meditationForm: (Player)->Meditation.Form = function(_player) return "Ordinary" end
function Service.ConfigureMeditationForms(provider: (Player)->Meditation.Form) meditationForm=provider end
local function roundId(): number local match = Teams.GetState(); return if match then match.roundId else 0 end
local function values(player: Player): Resource.Values
	local character = player.Character
	local bonus = if character then character:GetAttribute("StrengthBonus") else nil
	local rules=if player:GetAttribute("HeroId")=="Sasuke" then SasukeResources else ResourceRules
	local stats=Stats.Get(player)
	local result=rules.values(stats.Level, if typeof(bonus) == "number" and bonus == bonus and math.abs(bonus) < math.huge then bonus else 0)
	result.intelligence=stats.Intelligence
	local now=workspace:GetServerTimeNow()
 local rest=if character and stats.RestMana>0 and GearPrice.resting(character,now) then stats.RestMana else 0
 local penalty=if character and ((character:GetAttribute("ReceiverUntil") or 0)::number)>now then .5 else 1
 result.regen=(stats.ManaRegen+rest)*penalty*(if character and (character:GetAttribute("SpiritUntil") or 0)>workspace:GetServerTimeNow() then 1.25 else 1)
	if character and character:GetAttribute("Arena") then
  local A=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
  local rate=A.regen((character:GetAttribute("ArenaCombat") or 0)>now,A.protected(character))
  if rate>0 then result.regen=(stats.MaxMana*rate+rest+(character:GetAttribute("ArenaGearRegen") or 0))*penalty end
 end
 result.maxMana=stats.MaxMana
 result.strength=stats.Strength;result.rawStrength=stats.RawStrength;result.agility=stats.Agility;result.rawAgility=stats.RawAgility
	return result
end
function Service.GetStats(player: Player): (number, number) return Stats.Get(player).Level, values(player).strength end
function Service.Get(player: Player): Session? return sessions[player] end
function Service.IsAbility(id: string): boolean return Extra.IsAbility(id) or Combo.IsAbility(id) or Cloak.IsAbility(id) or ThreeHead.IsAbility(id) or id=="KuramaBomb" or id=="KuramaHead" or SageRasenganRules.isBranch(id) or KcmRasenganRules.isBranch(id) or id=="MeditationCast" or id=="RasenshurikenThrow" or Ranged.IsAbility(id) or Kcm.IsAbility(id) or id == "MeditationToggle" or id == "MeditationRecall" or id == "Odama" or id == "Rasenshuriken" or id == "SageMode" or id == "GamakichiOil" or id == "GamakichiChop" or id == "Gamakichi" or id == "Rasengan" or id == "ShadowClones" or id == "CloneCommand" end
function Service.ResetCooldowns(player: Player)
 local s=sessions[player]
 if s then
  s.q.cooldownAt=0
  s.clones.cooldownAt=0
  s.sage.cooldownAt=0
  s.gama.cooldownAt=0
  s.meditationRecallAt=0
  table.clear(s.variants.cooldowns)
  s.nextPublish=0
 end
 local ranged=Ranged.Inspect(player)
 if ranged then table.clear(ranged.cooldowns) end
 Kcm.ResetCooldowns(player)
 Kurama.ResetCooldowns(player)
 Bomb.ResetCooldowns(player)
 Extra.ResetCooldowns(player)
 Cloak.ResetCooldowns(player)
end
function Service.Ready(player: Player): { [string]: number }
	local session = sessions[player]; local toad=Gama.Get(player); local ranged=Ranged.Ready(player)
	local ready:{[string]:number}=if session then { KuramaBomb=Bomb.Ready(player), KuramaHead=Bomb.Ready(player,true), SageRasenganStrike=session.variants.cooldowns.SageRasenganStrike or 0, ChoOdama=session.variants.cooldowns.ChoOdama or 0, SageRasenshuriken=session.variants.cooldowns.SageRasenshuriken or 0, RasenRenShuriken=session.variants.cooldowns.RasenRenShuriken or 0, RasenshurikenThrow=session.variants.cooldowns.RasenshurikenThrow or 0, PlanetaryRasengan=session.variants.cooldowns.PlanetaryRasengan or 0, RasenRangan=session.variants.cooldowns.RasenRangan or 0, RasenKyugan=session.variants.cooldowns.RasenKyugan or 0, RasenRampage=session.variants.cooldowns.RasenKyugan or 0, RikudoHY=ranged.RikudoHY or 0, RikudoHZ=ranged.RikudoHZ or 0, KuramaForm=if player.Character then (player.Character:GetAttribute("Ready_KuramaForm") or 0) :: number else 0, KCM=if player.Character then (player.Character:GetAttribute("Ready_KCM") or 0) :: number else 0, KcmDash=if player.Character then (player.Character:GetAttribute("Ready_KcmDash") or 0) :: number else 0, MeditationRecall=session.meditationRecallAt, Odama=session.variants.cooldowns.Odama or 0, Rasenshuriken=session.variants.cooldowns.Rasenshuriken or 0, SageMode=session.sage.cooldownAt, Rasengan = session.q.cooldownAt, ShadowClones = session.clones.cooldownAt, Gamakichi=session.gama.cooldownAt, GamakichiOil=if toad then toad.spells.oilReady else 0, GamakichiChop=if toad then toad.spells.chopReady else 0 } else {}
 for _,service in extraServices do for id,deadline in service.Ready(player) do ready[id]=deadline end end
 return ready
end
local function publish(player: Player, session: Session, now: number)
	local model = session.character; if not model or model ~= player.Character then return end
	local cast = session.q.active
	model:SetAttribute("SummonOrder", Commands.resolve(session.commands).mode)
	local sage=session.sage.active
 model:SetAttribute("MeditationMode",session.meditationMode)
 model:SetAttribute("Ready_MeditationRecall",session.meditationRecallAt)
 local meditationCount=0; for _ in session.meditation.clones do meditationCount+=1 end
 model:SetAttribute("MeditationCloneCount",meditationCount)
 model:SetAttribute("SageHealthProvisional",Sage.Policy.Rank3HealthProvisional and sage~=nil and sage.rank==3)
 model:SetAttribute("RasenganVariant",if cast then cast.variant else "")
 model:SetAttribute("RasenganSagePrepared",cast~=nil and cast.sagePrepared==true)
 model:SetAttribute("KcmRasenganGranted",Kcm.RasenganGrant(player)~=nil)
 for _,id in {"SageRasenganStrike","ChoOdama","SageRasenshuriken","RasenRenShuriken","RasenshurikenThrow","PlanetaryRasengan","RasenRangan","RasenKyugan","RasenRampage"} do
  model:SetAttribute("Ready_"..id,session.variants.cooldowns[KcmRasenganRules.cooldownKey(id)] or 0)
 end
 model:SetAttribute("RasenganVariantUntil",if cast and cast.variant=="Rasengan" then cast.expiresAt elseif cast and (cast.variant=="Odama" or cast.variant=="KcmRasenganBook") then cast.startedAt+1 else 0)
 model:SetAttribute("Ready_Odama",session.variants.cooldowns.Odama or 0)
 model:SetAttribute("Ready_Rasenshuriken",session.variants.cooldowns.Rasenshuriken or 0)
 model:SetAttribute("Ready_SageMode",session.sage.cooldownAt)
 model:SetAttribute("SagePhase",if sage then sage.phase else "")
 model:SetAttribute("SageTechniquesReady",session.sageTechniquesReady)
 model:SetAttribute("SageRank",if sage then sage.rank else 0)
 model:SetAttribute("SageReadyAt",if sage then sage.readyAt else 0)
 model:SetAttribute("SageExpiresAt",if sage then sage.expiresAt else 0)
 model:SetAttribute("SageAuraUntil",if sage then sage.auraUntil else 0)
 if sage then game:GetService("CollectionService"):AddTag(model,"NarutoSage") else game:GetService("CollectionService"):RemoveTag(model,"NarutoSage") end
 model:SetAttribute("Ready_Gamakichi",session.gama.cooldownAt)
	model:SetAttribute("GamakichiCount",if Gama.Get(player) then 1 else 0)
	model:SetAttribute("Mana", session.pool.mana); model:SetAttribute("MaxMana", session.pool.maximum)
	model:SetAttribute("Strength", values(player).strength); model:SetAttribute("NativeStatsProvisional", true)
	model:SetAttribute("Ready_Rasengan", session.q.cooldownAt); model:SetAttribute("Ready_ShadowClones", session.clones.cooldownAt)
 model:SetAttribute("Ready_CloneShuriken",session.clones.cooldownAt)
 model:SetAttribute("Ready_KuramaCloneCombo",session.clones.cooldownAt)
	model:SetAttribute("RasenganPhase", if cast then cast.phase else "")
	model:SetAttribute("RasenganHeld", Q.hasMarker(session.q, now))
	model:SetAttribute("RasenganVisible", Q.hasMarker(session.q, now) and cast ~= nil and cast.variant~="KcmRasenganBook" and cast.variant~="SageShurikenBook" and now >= cast.startedAt + (if SageRasenganRules.isShuriken(cast.variant) then .6 elseif cast.variant=="PlanetaryRasengan" then 0 else Definitions.Rasengan.HandEffectDelay))
	model:SetAttribute("RasenganStartedAt", if cast then cast.startedAt else 0)
	model:SetAttribute("RasenganReadyAt", if cast then cast.readyAt else 0)
	model:SetAttribute("RasenganImpactAt", if cast then cast.impactAt or 0 else 0)
	model:SetAttribute("RasenganSelfPauseUntil", session.selfControlUntil)
	model:SetAttribute("RasenganExpiresAt", if cast then cast.expiresAt else 0)
	model:SetAttribute("NarutoCastId", session.q.serial)
	local cloneCount = 0; for _ in session.clones.clones do cloneCount += 1 end
	model:SetAttribute("NativeCloneCount", cloneCount)
	model:SetAttribute("NarutoPausedUntil", session.selfControlUntil)
	if model:GetAttribute("NativePose") == true then
		local ends = model:GetAttribute("AbilityEndsAt")
		if not cast or typeof(ends) ~= "number" or now >= ends then
			model:SetAttribute("NativePose", nil); model:SetAttribute("AbilityId", "")
		end
	end
	session.nextPublish = now + 0.1
end
local function cancelQ(player: Player, session: Session, now: number)
	Variants.cancel(session.variants); Rasengan.cancel(session.q); session.target = nil; session.selfControlUntil = 0; publish(player, session, now)
end
local function selfStun(session: Session, fighter: Fighters.Fighter, now: number, duration: number)
	session.selfControlUntil = now + duration; session.selfStun = true
	Fighters.StunSpell(fighter, duration)
	session.selfStun = false
end
local function clearSage(session: Session)
 Sage.cancel(session.sage)
 session.sageTechniquesReady=false
 local model=session.character
 if model then
  Stats.SetLayer(model,"NarutoSage",nil)
  game:GetService("CollectionService"):RemoveTag(model,"NarutoSage")
  for _,key in {"SagePhase","SageRank","SageReadyAt","SageExpiresAt","SageAuraUntil"} do model:SetAttribute(key,nil) end
 end
end
local function invalidate(player: Player, session: Session, temporaryLock: boolean?)
 Ranged.Invalidate(player)
 MeditationClones.ClearOwner(player)
 Meditation.invalidate(session.meditation,roundId(),session.life+1)
 Variants.cancel(session.variants)
 clearSage(session)
	Gama.Remove(player); GamaDomain.cancel(session.gama)
	session.life += 1; Sage.newLife(session.sage,roundId(),session.life); Rasengan.newLife(session.q, session.life)
	if temporaryLock then
		CloneState.interrupt(session.clones, session.life)
	else
		CloneState.newLife(session.clones, session.life)
		Summons.ClearOwner(player)
	end
	Commands.suspend(session.commands); session.target = nil; session.selfControlUntil = 0
	publish(player, session, workspace:GetServerTimeNow())
end
local function bind(player: Player): Session
	local existing = sessions[player]; if existing then return existing end
	local now, owner = workspace:GetServerTimeNow(), tostring(player.UserId)
	local session: Session = { variants=Variants.new(), shurikenSnapshot=0, meditation=Meditation.new(owner,roundId(),0), meditationMode=false, meditationRecallAt=0, sage=Sage.new(owner,roundId(),0), gama=GamaDomain.new(), q = Rasengan.new(owner, roundId(), 0), clones = CloneState.new(owner, roundId(), 0),
		sageTechniquesReady=false, commands = Commands.new(owner, roundId(), 0), pool = Resource.new(values(player), now), character = nil, target = nil,
		life = 0, selfStun = false, selfControlUntil = 0, preparationStunned = false, nextPublish = 0, connections = {} }
	sessions[player] = session
	local function added(model: Model)
		invalidate(player, session); session.character = model; session.preparationStunned = false
		session.pool = Resource.new(values(player), workspace:GetServerTimeNow())
		Commands.newLife(session.commands, roundId(), session.life)
		publish(player, session, workspace:GetServerTimeNow())
	end
	session.connections = {
		player.CharacterAdded:Connect(added),
		player.CharacterRemoving:Connect(function(model)
			if session.character == model then invalidate(player, session); session.character = nil end
		end),
	}
	if player.Character then added(player.Character) end
	return session
end
function Service.TryCast(player: Player, id: string, requestId: number, now: number, targetValue: any): (boolean, string)
	local session = bind(player); local model = player.Character
	local fighter = if model then Fighters.GetOrCreate(model) else nil
 local meditationCast=id=="MeditationCast"
 if meditationCast then id="SageMode" end

	if not model or not fighter then return false, "Unavailable" end
	if fighter.sleep and fighter.sleep.active then return false, "Busy" end
	Resource.recalculate(session.pool, values(player), now)
	if Bomb.Busy(player) then return false,"Busy" end
 if id~="ChakraCloakCancel" and (Extra.Busy(player) or Combo.Busy(player)) then return false,"Busy" end
 for _,service in extraServices do
  if service.IsAbility(id) then
   local ok,reason=service.TryCast(player,id,requestId,now,targetValue)
   publish(player,session,now);return ok,reason
  end
 end
 if id=="KuramaBomb" or id=="KuramaHead" then return Bomb.TryCast(player,requestId,now,targetValue,id=="KuramaHead") end
	if Ranged.IsAbility(id) then return Ranged.TryCast(player,id,requestId,now,targetValue) end
	if Kcm.IsAbility(id) then
	 local ok,reason=Kcm.TryCast(player,id,requestId,now,targetValue)
	 Resource.recalculate(session.pool,values(player),now)
	 return ok,reason
	end
	if Kcm.Blocked(model,id) then return false,"Form" end
 if id=="MeditationToggle" or id=="MeditationRecall" then
  if targetValue~=nil then return false,"Malformed" end
  if not Fighters.CanStartAbility(fighter) or session.selfControlUntil>now then return false,"Busy" end
  if id=="MeditationToggle" then
   session.meditationMode=not session.meditationMode
  else
   if now<session.meditationRecallAt then return false,"Cooldown" end
   if next(session.meditation.clones)==nil then return false,"Unavailable" end
   session.meditationRecallAt=now+Arena.cooldown(model,Meditation.Policy.RecallCooldown)
   MeditationClones.Recall(player,now)
  end
  publish(player,session,now); return true,"Accepted"
 end
	if id=="CloneCommand" or id=="GamakichiOil" or id=="GamakichiChop" then return false,"Unavailable" end
	if not Fighters.CanStartAbility(fighter) or session.selfControlUntil > now
		or (model:GetAttribute("AbilityId") ~= nil and model:GetAttribute("AbilityId") ~= "") then return false, "Busy" end
	if id=="RasenshurikenThrow" then
        local cast=session.q.active;local profile=Progression.Get(player)
        if typeof(targetValue)~="Instance" then return false,"Malformed" end
        local targetInstance=targetValue :: Instance
        if not targetInstance:IsA("Model") then return false,"Target" end
        local grant=Kcm.RasenganGrant(player)
        local kcm=grant~=nil and cast~=nil and cast.kcmCastId==grant
        if now<(session.variants.cooldowns.RasenshurikenThrow or 0) then return false,"Cooldown" end
        if not session.sageTechniquesReady and not kcm then return false,"Form" end
        if not cast or not ThrowRules.allowed(if profile then profile.Learned.Rasengan or 0 else 0,session.sageTechniquesReady or kcm,cast.variant,cast.phase,now,cast.readyAt,cast.expiresAt) then return false,"Unavailable" end
        local life,epoch=session.life,roundId()
        local ok=Thrown.Begin(model,targetInstance,now,function() return values(player).strength end,function()
            return player.Character==model and session.life==life and roundId()==epoch and Damage.CanAct(model) and (not kcm or Kcm.RasenganGrant(player)==grant)
        end,kcm,cast.variant=="RasenRenShuriken",cast.shurikenUpgradeBase)
        if not ok then return false,"Target" end
        session.variants.cooldowns.RasenshurikenThrow=now+forestCooldown(model,now,ThrowRules.Cooldown)
        model:SetAttribute("RasenshurikenThrowAt",now)
        Service.Visual:Fire({kind="HeroCastAudio", character=model, clip=if cast.variant=="RasenRenShuriken" then "RasenRenShuriken" else "Rasenshuriken"})
        cancelQ(player,session,now)
        return true,"Accepted"
    elseif SageRasenganRules.isBranch(id) then
        local cast=session.q.active
        if not cast or not SageRasenganRules.allowed(id,cast.variant,cast.phase,now,cast.readyAt,cast.expiresAt,Stats.Get(player).Level,session.sageTechniquesReady) then return false,"Window" end
        if id=="SageRasenganStrike" and not cast.sagePrepared then return false,"Form" end
        if now<(session.variants.cooldowns[id] or 0) then return false,"Cooldown" end
        local cost=SageRasenganRules.Costs[id] or 0
        if session.pool.mana<GearPrice.price(model,id,cost) then return false,"Mana" end
        if id=="SageRasenshuriken" or id=="RasenRenShuriken" then
            if targetValue~=nil then return false,"Malformed" end
            cast.sagePrepared=true
            cast.variant=if id=="SageRasenshuriken" then "Rasenshuriken" else id
            cast.phase="Preparing";cast.startedAt=now;cast.readyAt=now+1.3;cast.expiresAt=now+15;cast.stun=4.5;cast.impactDelay=.5
            session.shurikenSnapshot=values(player).strength;session.preparationStunned=true;selfStun(session,fighter,now,1.5)
        else
            local life,epoch=session.life,roundId()
            local accepted=SageRasengan.Begin(model,id,targetValue,now,function():number return values(player).strength end,function():number return Stats.Get(player).Level end,function():boolean
                return player.Character==model and session.life==life and roundId()==epoch and Damage.CanAct(model)
            end)
            if not accepted then return false,"Target" end
            cancelQ(player,session,now)
            local duration=if id=="ChoOdama" then 5.2 else 1
            model:SetAttribute("SageAction",id);model:SetAttribute("SageActionAt",now);model:SetAttribute("SageActionUntil",now+duration)
            selfStun(session,fighter,now,duration)
        end
        assert(spend(player,cost,id));session.variants.cooldowns[id]=now+forestCooldown(model,now,SageRasenganRules.Cooldowns[id] or 0)
        publish(player,session,now);return true,"Accepted"
    elseif KcmRasenganRules.isBranch(id) then
        local cast=session.q.active;local grant=Kcm.RasenganGrant(player)
        if not grant or not cast or cast.kcmCastId~=grant then return false,"Form" end
        if not KcmRasenganRules.allowed(id,cast.variant,cast.phase,now,cast.readyAt,cast.expiresAt) then return false,"Window" end
        local key=KcmRasenganRules.cooldownKey(id)
        if now<(session.variants.cooldowns[key] or 0) then return false,"Cooldown" end
        if id=="PlanetaryRasengan" then
            if targetValue~=nil then return false,"Malformed" end
            cast.variant=id;cast.phase="Preparing";cast.startedAt=now;cast.readyAt=now+1;cast.expiresAt=now+14;cast.stun=4;cast.impactDelay=.5
            session.preparationStunned=true;selfStun(session,fighter,now,1)
        else
            if id=="RasenRangan" then
                if typeof(targetValue)~="Instance" then return false,"Target" end
                local targetInstance=targetValue :: Instance
                if not targetInstance:IsA("Model") then return false,"Target" end
            elseif targetValue~=nil then return false,"Malformed" end
            local life,epoch=session.life,roundId()
            local ok=KcmRasengan.Begin(model,id,targetValue,now,function() return values(player).strength end,function()
                return player.Character==model and session.life==life and roundId()==epoch and Damage.CanAct(model) and Kcm.RasenganGrant(player)==grant
            end)
            if not ok then return false,"Target" end
            cancelQ(player,session,now)
            local duration=if id=="RasenRangan" then 1 elseif id=="RasenKyugan" then 1.6 else .8
            model:SetAttribute("KcmRasenganAction",id);model:SetAttribute("KcmRasenganActionAt",now);model:SetAttribute("KcmRasenganActionUntil",now+duration)
            selfStun(session,fighter,now,duration)
        end
        session.variants.cooldowns[key]=now+forestCooldown(model,now,KcmRasenganRules.Cooldowns[id] or 0)
        publish(player,session,now);return true,"Accepted"
    elseif id=="Odama" or id=="Rasenshuriken" then
        if targetValue~=nil then return false,"Malformed" end
        local sage=session.sage.active
        local grant=Kcm.RasenganGrant(player)
        if (meditationForm(player)~="Ordinary" and not grant) or (sage~=nil and sage.phase~="Active") then return false,"FormAdapterUnverified" end
        local cast=session.q.active; if not cast or cast.phase=="Consumed" then return false,"Window" end
        if grant~=cast.kcmCastId then return false,"Form" end
        local profile=Progression.Get(player)
        local rank=if profile then profile.Learned.Rasengan or 0 else 0
        local choice,reason,debit=Variants.select(session.variants,id,rank,cast.startedAt,now,GearPrice.budget(model,session.pool.mana),cast.variant=="Rasengan")
        if not choice then return false,reason end
        session.variants.cooldowns[id]=Arena.deadline(model,now,session.variants.cooldowns[id])
        assert(spend(player,debit,id))
        cast.variant=id; cast.phase="Preparing"; cast.startedAt=now; cast.readyAt=choice.readyAt; cast.expiresAt=choice.expiresAt
        cast.stun=Variants.stun(id); cast.impactDelay=if id=="Rasenshuriken" then .5 else 1
        if grant and id=="Odama" then cast.variant="KcmRasenganBook";cast.readyAt=now+1 end
        session.preparationStunned=false
        if id=="Rasenshuriken" then
            if session.sageTechniquesReady then
                cast.variant="SageShurikenBook";cast.readyAt=now;cast.expiresAt=now+59;cast.phase="Holding"
            else session.shurikenSnapshot=values(player).strength;selfStun(session,fighter,now,1.5) end
        end
        publish(player,session,now); return true,"Accepted"
    elseif id=="SageMode" then
        if targetValue~=nil then return false,"Malformed" end
        if session.q.active then return false,"Busy" end
        local profile=Progression.Get(player)
        local sage,reason,debit=Sage.request(session.sage,now,requestId,if profile then profile.Learned.SageMode or 0 else 0,Stats.Get(player).Level,GearPrice.budget(model,session.pool.mana),meditationCast or session.meditationMode)
        if not sage then return false,reason end
        session.sage.cooldownAt=now+forestCooldown(model,now,session.sage.cooldownAt-now)
        assert(spend(player,debit,id))
        selfStun(session,fighter,now,sage.readyAt-now)
        publish(player,session,now); return true,"Accepted"
    elseif id == "Gamakichi" then
        if targetValue~=nil then return false,"Malformed" end
        local profile=Progression.Get(player)
        local previousCast,previousReady=session.gama.active,session.gama.cooldownAt
        local cast,reason,debit=GamaDomain.request(session.gama,now,requestId,if profile then profile.Learned.Gamakichi or 0 else 0,GearPrice.budget(model,session.pool.mana))
        if not cast then return false,reason end
        session.gama.cooldownAt=now+forestCooldown(model,now,session.gama.cooldownAt-now)
        if not Gama.Spawn(player,model,session.gama,cast,session.commands) then
            session.gama.active=previousCast;session.gama.cooldownAt=previousReady
            return false,"NoSpace"
        end
        assert(spend(player,debit,id))
        publish(player,session,now); return true,"Accepted"
    elseif id == "Rasengan" then
        if Stats.Get(player).Level < Definitions.Rasengan.RequiredLevel then return false, "Level" end
		if targetValue ~= nil then return false, "Malformed" end
		local cast, reason, debit = Q.request(session.q, now, requestId, GearPrice.budget(model,session.pool.mana), true)
		if not cast then return false, reason end
		session.q.cooldownAt=now+forestCooldown(model,now,session.q.cooldownAt-now)
		cast.kcmCastId=Kcm.RasenganGrant(player)
		cast.sagePrepared=session.sageTechniquesReady and meditationForm(player)=="Ordinary"
		Variants.cancel(session.variants)
		assert(spend(player,debit,id), "Q debit must commit without yielding")
		session.preparationStunned = false
		publish(player, session, now); return true, "Accepted"
	elseif id == "ShadowClones" then
        local profile=Progression.Get(player)
        local rank=if profile then profile.Learned.ShadowClones or 0 else 0
        local fixed=GearPrice.price(model,id,200)
        if session.pool.mana<fixed then return false,"Mana" end
        local variant="OrdinarySelf"
        -- Canon-first Naruto kit: the Warcraft enemy-target sleep branch is retired.
        if typeof(targetValue)=="Instance" then return false,"Target"
        elseif targetValue~=nil then
            if typeof(targetValue)~="Vector3" or not Hitboxes.IsFiniteCFrame(CFrame.new(targetValue)) then return false,"Target" end
            if (targetValue-fighter.root.Position).Magnitude>Units.toStuds(2000) then return false,"Target" end
            variant="OrdinaryPoint"
        end
        local plan,planReason=RankPolicy.ordinaryClonePlan(rank,variant)
        if not plan then return false,planReason end
        local resourcePlan=ClonePlan.create(rank,if variant=="OrdinarySelf" then "Self" else "Point",session.pool.mana-fixed+200,session.pool.maximum,meditationForm(player)=="Kurama")
        if not resourcePlan then return false,"Mana" end
        plan.count=resourcePlan.count
        local extra=resourcePlan.extraManaDrain
        if session.pool.mana<fixed+extra then return false,"Mana" end
		local burst, reason = W.begin(session.clones, now, requestId, plan.count, forestCooldown(model,now,plan.cooldown))
		if not burst then return false, reason end
		assert(Resource.spend(session.pool,fixed+extra), "W debit must commit without yielding")
        Artifact.cast(model,id,fixed,now,nil)
		Service.Visual:Fire({kind="HeroCastAudio", character=model, clip=if extra>0 then "MassShadowClones" else "ShadowClones"})
		model:SetAttribute("NativePose", true); model:SetAttribute("AbilityId", "ShadowClones")
		model:SetAttribute("AbilityStartedAt", now); model:SetAttribute("AbilityEndsAt", now + 0.25)
		publish(player, session, now); return true, "Accepted"
	end
	return false, "Unsupported"
end
-- Cooldowns for these techniques belong to server-side state machines.
-- Restoring only their Ready_* projection would let a new client recast.
function Service.Resume(player:Player, windows:{[string]:number}, activeSage:Sage.Cast?)
	local s = sessions[player]
	local model = player.Character
	if not s or not model or s.character ~= model then return end
	local now = workspace:GetServerTimeNow()
	s.q.cooldownAt = windows.Ready_Rasengan or 0
	s.clones.cooldownAt = windows.Ready_ShadowClones or 0
	s.sage.cooldownAt = windows.Ready_SageMode or 0
	s.gama.cooldownAt = windows.Ready_Gamakichi or 0
	s.meditationRecallAt = windows.Ready_MeditationRecall or 0
	for _,id in {"SageRasenganStrike","ChoOdama","SageRasenshuriken","RasenRenShuriken","RasenshurikenThrow","PlanetaryRasengan","RasenRangan","RasenKyugan","Odama","Rasenshuriken"} do
		s.variants.cooldowns[id] = windows["Ready_"..id]
	end
	local extra = Extra.Ready(player)
	for name, deadline in windows do
		if name:sub(1,6) == "Ready_" and Extra.IsAbility(name:sub(7)) then extra[name:sub(7)] = deadline end
	end
	Bomb.Resume(player, windows.Ready_KuramaBomb or 0, windows.Ready_KuramaHead or 0)
	Kcm.Resume(player, windows.Ready_KcmDash or 0)
	Cloak.Resume(player, windows.Ready_ChakraCloak or 0, windows.Ready_ChakraCloakCancel or 0)
	if activeSage and activeSage.activated and activeSage.expiresAt > now then
		local sage = table.clone(activeSage)
		sage.life = s.life
		s.sage.active = sage
		s.sage.serial = sage.id
		s.sageTechniquesReady = true
		Kcm.SageActivated(player)
		local m = assert(Sage.modifier(sage.rank))
		Stats.SetLayer(model,"NarutoSage",{health=m.health,armor=m.armor,attack=m.attack,speed=Units.toStuds(m.speedWarcraft)})
	end
	publish(player,s,now)
end
function Service.Reset()
 for _,service in extraServices do service.Reset() end
	Bomb.Reset(); Ranged.Reset(); Kcm.Reset()
	Sleep.Reset(); Shuriken.Reset(); Thrown.Reset(); KcmRasengan.Reset(); SageRasengan.Reset(); Summons.Reset(); Gama.Reset(); Displacement.Reset(); MeditationClones.Reset()
	for player, session in sessions do
		Meditation.invalidate(session.meditation,roundId(),session.life+1); session.meditationMode=false; session.meditationRecallAt=0
		session.variants=Variants.new(); clearSage(session); Sage.reset(session.sage,roundId(),session.life+1); session.gama=GamaDomain.new()
		session.life += 1; Rasengan.reset(session.q, roundId(), session.life); CloneState.reset(session.clones, roundId(), session.life)
		Commands.newLife(session.commands, roundId(), session.life); session.target = nil; session.selfControlUntil = 0
		session.pool = Resource.new(values(player), workspace:GetServerTimeNow()); publish(player, session, workspace:GetServerTimeNow())
	end
end
function Service.Update(now: number)
	Kcm.Update()
	for player, session in sessions do
		Resource.recalculate(session.pool, values(player), now)
		local model = session.character; local fighter = if model then Fighters.Get(model) else nil
		if model and fighter then
			local dead = fighter.logic.mode == "Dead" or fighter.humanoid.Health <= 0
			if dead or not Damage.CanAct(model) then
				if session.sage.active or next(session.meditation.clones) or session.q.active or session.clones.burst
					or session.commands.active or (dead and next(session.clones.clones)) then
					invalidate(player, session, not dead)
				end
			else
                local preparing=session.sage.active
                if preparing and preparing.meditation and not preparing.clonesSpawned and now>=preparing.cloneSpawnAt and now<preparing.readyAt then
                    preparing.clonesSpawned=true
                    local ownerCharacter=model; local life=session.life; local epoch=roundId()
                    local clones=Meditation.spawn(session.meditation,now,preparing.rank,Stats.Get(player).Level,meditationForm(player))
                    MeditationClones.Spawn(player,model,session.meditation,clones,function()
                        local humanoid=ownerCharacter:FindFirstChildOfClass("Humanoid")
                        return sessions[player]==session and player.Parent==Players and player.Character==ownerCharacter and session.life==life and roundId()==epoch and humanoid~=nil and humanoid.Health>0 and Damage.CanAct(ownerCharacter)
                    end,function(amount: number)
                        Resource.recalculate(session.pool,values(player),workspace:GetServerTimeNow())
                        session.pool.mana=math.min(session.pool.maximum,session.pool.mana+amount)
                    end)
                end
				if Sage.expire(session.sage,now) then
                    if not Kcm.IsRikudo(player) then session.sageTechniquesReady=false end
                    Stats.SetLayer(model,"NarutoSage",nil)
                    game:GetService("CollectionService"):RemoveTag(model,"NarutoSage")
                end
                local activated=Sage.activate(session.sage,now)
                if activated then
                    session.sageTechniquesReady=true
                    Kcm.SageActivated(player)
                    local modifier=Sage.modifier(activated.rank); assert(modifier)
                    Stats.SetLayer(model,"NarutoSage",{health=modifier.health,armor=modifier.armor,attack=modifier.attack,speed=Units.toStuds(modifier.speedWarcraft)})
                    if not activated.meditation then session.pool.mana=math.min(session.pool.maximum,session.pool.mana+Sage.Source.ManaRestore[activated.rank]) end
                    publish(player,session,now)
                end
                -- A lobby/temporary combat lock may have suspended intents before the
				-- round became playable. Resume only the current live owner's clean group.
				if not session.commands.active then Commands.newLife(session.commands, roundId(), session.life) end
				local cast = session.q.active
                if cast and cast.kcmCastId and Kcm.RasenganGrant(player)~=cast.kcmCastId then cancelQ(player,session,now);cast=nil end
				if cast and not session.preparationStunned and now >= cast.startedAt + 1 and now < cast.readyAt then
					session.preparationStunned = true; selfStun(session, fighter, now, math.max(0, cast.readyAt - now))
				end
				Q.update(session.q, now); cast = session.q.active
				if cast then
					local targetId = Q.claimControl(session.q, cast, now)
					local target = session.target
					if targetId and target and Damage.CanDamage(model, target) then
						local targetRoot = target:FindFirstChild("HumanoidRootPart")
						if targetRoot and targetRoot:IsA("BasePart") then
							local facing = (targetRoot.Position - fighter.root.Position) * Vector3.new(1,0,1)
							if facing.Magnitude > .001 then fighter.root.CFrame = CFrame.lookAt(fighter.root.Position, fighter.root.Position + facing) end
						end
						local victim = Fighters.GetOrCreate(target)
						if victim then Fighters.StunSpell(victim, cast.stun) end
						selfStun(session, fighter, now, if SageRasenganRules.isShuriken(cast.variant) then 1.5 else cast.impactDelay)
						local round, life = session.q.round, session.q.life
						local consumedCast: Rasengan.Cast = cast
						if not SageRasenganRules.isShuriken(cast.variant) then Displacement.Begin(model, target, now, if cast.variant=="PlanetaryRasengan" then 1.2 else 2, if cast.variant=="PlanetaryRasengan" then .5 else 1, if cast.variant=="PlanetaryRasengan" then 0 else 1, 18, 0.03, function()
							local sameCast = session.q.round == round and session.q.life == life
								and (not consumedCast.kcmCastId or Kcm.RasenganGrant(player) == consumedCast.kcmCastId)
								and (session.q.active == consumedCast or consumedCast.impacted)
							return sameCast and (Damage.CanDamage(model, target) or
								(consumedCast.lethalImpact == true and target:IsDescendantOf(workspace) and Damage.CanAct(model)))
						end, function() Service.Visual:Fire({kind="RasenganFinish",source=model,variant=consumedCast.variant,castId=consumedCast.id,position=target:GetPivot().Position}) end,
						function() Service.Visual:Fire({kind="RasenganTrail",source=model,variant=consumedCast.variant,castId=consumedCast.id,position=target:GetPivot().Position}) end) end
					end
					local impacted = Q.claimImpact(session.q, cast, now)
					if impacted and target then
						local humanoid = target:FindFirstChildOfClass("Humanoid")
						local level, strength = Service.GetStats(player); local raw = Variants.damage(cast.variant,level,strength,cast.sagePrepared)
						if humanoid and raw then
							if SageRasenganRules.isShuriken(cast.variant) then
                                local round,life=session.q.round,session.q.life
                                Shuriken.Begin(model,target,now,function() return session.q.round==round and session.q.life==life and Damage.CanAct(model) end,function() return values(player).strength end,session.shurikenSnapshot,cast.variant=="RasenRenShuriken",cast.sagePrepared,cast.shurikenUpgradeBase)
                            else
                                local dealt=Damage.Apply(model, humanoid, raw, nil, true)
                                cast.lethalImpact = dealt > 0 and humanoid.Health <= 0
                                if dealt>0 then Service.Visual:Fire({kind="RasenganImpact",source=model,variant=cast.variant,castId=cast.id,position=target:GetPivot().Position}) end
                            end
						end
						session.target = nil
					end
				end
				local burst = session.clones.burst
				-- Replicate at most one rig per player per heartbeat, including after a slow frame.
				if burst and now >= burst.nextAt then
                    local held=session.q.active
                    local payload=CloneForms.payload(Q.hasMarker(session.q,now),if held then held.variant else "",if held then now-held.startedAt else nil)
					local clone = W.spawnOne(session.clones, burst, now, true, payload~=nil)
					if clone then Summons.Spawn(player, model, session.clones, clone, session.commands,payload) end
				end
			end
		end
		CloneState.expire(session.clones, now)
		if now >= session.nextPublish then publish(player, session, now) end
	end
 for _,service in extraServices do service.Update(now) end
	Bomb.Update(now); Ranged.Update(now); Shuriken.Update(now); Thrown.Update(now); KcmRasengan.Update(now); SageRasengan.Update(now); Displacement.Update(now)
end
function Service.Start()
	if started then return end; started = true
 Artifact.bindRestore(function(player,model,amount)
  local session=sessions[player]
  local hp=model:FindFirstChildOfClass("Humanoid")
  if not session or session.character~=model or not hp or hp.Health<=0 then return false end
  local pool=session.pool
  if pool.mana>=pool.maximum then return false end
  pool.mana=math.min(pool.maximum,pool.mana+amount)
  session.nextPublish=0
  return true
 end)
 Stats.BindManaPool(function(player:Player,model:Model):Resource.Pool?
  local session=sessions[player]
  return if session and session.character==model then session.pool else nil
 end)
 local extraHooks={
  session=function(p:Player) return sessions[p] end,
  spend=function(p:Player,amount:number) return spend(p,amount) end,
  busy=function(p:Player)
   local s=sessions[p];return not s or Bomb.Busy(p) or Ranged.Busy(p) or s.clones.burst~=nil or s.selfControlUntil>workspace:GetServerTimeNow() or (s.sage.active~=nil and s.sage.active.phase=="Preparing")
  end,
  cancelCharge=function(p:Player) local s=sessions[p];if s then cancelQ(p,s,workspace:GetServerTimeNow()) end end,
  strength=function(p:Player)return Stats.Get(p).Strength end,kcmRank=Kcm.ActiveRank,kcmGrant=Kcm.RasenganGrant,chakra=Kcm.Chakra,spendChakra=Kcm.SpendChakra,
  setSharingCount=function(p:Player,count:number) Kcm.SetSharingCount(p,count) end,
  applyCloakStats=function(model:Model,key:string,str:number,agi:number,speed:number)Stats.SetAttributeLayer(model,key,{strength=str,agility=agi,speedMultiplier=speed})end,
  removeCloakStats=function(model:Model,key:string) Stats.SetAttributeLayer(model,key,nil) end,
  cleanseAmaterasu=function(model:Model,radius:number)require(script.Parent.SasukeFireService).Extinguish(model:GetPivot().Position,radius)end,
 }
 for _,service in extraServices do service.Start(extraHooks);service.Visual.Event:Connect(function(message:any)Service.Visual:Fire(message)end) end
 Damage.RegisterGlobalIncoming("NarutoCloak",Cloak.ModifyIncoming)
	Kcm.Start({
  revokeSharing=Cloak.Revoke,
		mana=function(player) local s=sessions[player]; return if s then GearPrice.budget(player.Character,s.pool.mana) else 0 end,
		restoreMana=function(player,amount) local s=sessions[player]; if s then s.pool.mana=math.min(s.pool.maximum,s.pool.mana+amount) end end,
		spendMana=function(player,amount) return spend(player,amount,"KcmDash") end,
		busy=function(player)
			local s=sessions[player]; if not s then return true end
			local sage=s.sage.active
			return Extra.Busy(player) or Combo.Busy(player) or Bomb.Busy(player) or Ranged.Busy(player) or s.q.active~=nil or s.clones.burst~=nil or s.selfControlUntil>workspace:GetServerTimeNow() or (sage~=nil and sage.phase=="Preparing")
		end,
		sage=function(player)
			local s=sessions[player]; local cast=if s then s.sage.active else nil; local now=workspace:GetServerTimeNow()
			return if cast and cast.phase=="Active" then math.max(0,cast.expiresAt-now) else 0, cast~=nil and cast.phase=="Active" and cast.auraUntil>now
		end,
        setSageReady=function(player,ready)
            local s=sessions[player]; if not s then return end
            s.sageTechniquesReady=ready
            if s.character then s.character:SetAttribute("SageTechniquesReady",ready) end
        end,
	})
 Bomb.Start({spend=function(p,n) return spend(p,n) end,
  busy=function(p) local s=bind(p);return s.q.active~=nil or s.clones.burst~=nil or s.selfControlUntil>workspace:GetServerTimeNow() or (s.sage.active~=nil and s.sage.active.phase=="Preparing") end})
 Bomb.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Ranged.Start({mana=function(p) return GearPrice.budget(p.Character,bind(p).pool.mana) end,spend=function(p,n) return spend(p,n) end,
  strength=function(p) return values(p).strength end,
  busy=function(p) local s=bind(p);return s.q.active~=nil or s.clones.burst~=nil or s.selfControlUntil>workspace:GetServerTimeNow() or (s.sage.active~=nil and s.sage.active.phase=="Preparing") end,
  pause=function(p,d) local s=bind(p);local f=if p.Character then Fighters.Get(p.Character) else nil;if f then selfStun(s,f,workspace:GetServerTimeNow(),d) end end})
 Ranged.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Thrown.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 SageRasengan.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 KcmRasengan.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Kurama.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Service.ConfigureMeditationForms(Kcm.MeditationForm)
 Kurama.ConfigureSummonManaReceiver(MeditationClones.RestoreMana)
 Shuriken.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Summons.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
 Gama.Visual.Event:Connect(function(message) Service.Visual:Fire(message) end)
	Players.PlayerAdded:Connect(function(player) bind(player) end)
	local function releasePlayer(player: Player)
  for _,service in extraServices do service.Remove(player) end
		Bomb.Remove(player); Ranged.Remove(player); Kcm.Remove(player)
		local session = sessions[player]; if not session then return end
		MeditationClones.ClearOwner(player); Meditation.invalidate(session.meditation,roundId(),session.life+1)
		Gama.Remove(player)
		invalidate(player, session)
		for _, connection in session.connections do connection:Disconnect() end
		sessions[player] = nil
	end
	-- Give the match its snapshot before removing player-owned state.
	Players.PlayerRemoving:Connect(function(player) task.defer(releasePlayer, player) end)
	Progression.Changed.Event:Connect(function(player: Player, reason: string)
		local session = sessions[player]; if not session then return end
		if reason == "Reset" then session.pool = Resource.new(values(player), workspace:GetServerTimeNow()) end
	end)
	Fighters.Changed.Event:Connect(function(fighter: Fighters.Fighter)
		local player = fighter.player; local session = if player then sessions[player] else nil
		if player and session and session.character == fighter.character and not session.selfStun then
			if fighter.logic.mode == "Dead" then invalidate(player, session)
			elseif fighter.logic.mode == "Stunned" or (fighter.sleep and fighter.sleep.active) then cancelQ(player, session, workspace:GetServerTimeNow()) end
		end
	end)
	-- The swing's own locked target, not a second search along the body's facing.
	Combat.AttackStarted.Event:Connect(function(fighter: Fighters.Fighter, target: Model?)
		local player = fighter.player; local session = if player then sessions[player] else nil
		if not player or not session then return end
		local hostile = target ~= nil and target.Parent ~= nil and not target:FindFirstChildOfClass("ForceField")
			and Damage.CanDamage(fighter.character, target)
		Kcm.OnAttackStarted(player, hostile)
	end)
	Combat.SetAttackGuard(function(fighter: Fighters.Fighter): boolean
		if fighter.player and (Bomb.Busy(fighter.player) or Extra.Busy(fighter.player) or Combo.Busy(fighter.player)) then return false end
		local session=if fighter.player then sessions[fighter.player] else nil
		return not session or not Q.blocksBasicAttack(session.q,workspace:GetServerTimeNow())
	end)
	Combat.SetContactHandler(function(fighter: Fighters.Fighter, chosen: Model): boolean
		local player = fighter.player; local session = if player then sessions[player] else nil
		if not player or not session then return false end
		Commands.assist(session.commands, Summons.EntityId(chosen), true)
		local cast = session.q.active
		local targetRoot = chosen:FindFirstChild("HumanoidRootPart")
		-- CombatService already verified the real hitbox, team, wall and ForceField.
		-- A second, shorter centre-distance gate used to let ordinary M1 hit first.
		if cast and targetRoot and targetRoot:IsA("BasePart") then
			local kind = chosen:GetAttribute("EntityKind")
			if Q.attack(session.q, cast, workspace:GetServerTimeNow(), Summons.EntityId(chosen), true, kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon") then
				session.target = chosen; session.selfControlUntil = workspace:GetServerTimeNow() + 0.01 + cast.impactDelay
				publish(player, session, workspace:GetServerTimeNow())
				Service.Visual:Fire({kind="HeroCastAudio", character=fighter.character, clip=cast.variant})
				Service.Visual:Fire({kind="RasenganContact",source=fighter.character,target=chosen,variant=cast.variant,castId=cast.id,position=targetRoot.Position})
				return true -- One prepared spell replaces this strike, retaining its original damage.
			end
		end
		return false
	end)
	local last = workspace:GetServerTimeNow()
	game:GetService("RunService").Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow(); local delta = math.max(0, now - last); last = now
		debug.profilebegin("NPC.Summons")
		local start=os.clock()
		Summons.Update(now, delta, Service.GetStats)
		Gama.Update(now,delta)
        MeditationClones.Update(now)
		Metrics.summons=math.max(Metrics.summons,(os.clock()-start)*1000)
		debug.profileend()
	end)
	for _, player in Players:GetPlayers() do bind(player) end
end
return Service
