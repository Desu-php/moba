--!strict
local Arena=require(script.Parent.ArenaService)
local Players = game:GetService("Players")
local CombatMetrics = require(script.Parent.CombatMetrics)
local ArenaRules=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Teams = require(script.Parent.TeamService)
local Stats = require(script.Parent.CharacterStatsService)
local Life = require(script.Parent.CombatLifeService)
local FountainZone = require(script.Parent.FountainZone)
local Structures = require(script.Parent.StructureService)
local TowerRewards = require(script.Parent.TowerRewardService)
local TowerDefense = require(script.Parent.TowerDefense)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Visibility=require(Shared.Combat.EnemyVisibility)
local Forest=require(Shared.Config.JungleConfig)
local StructureRules=require(Shared.Game.StructureRules)
local Pacing = require(Shared.Game.MatchPacingRules)
local Rules = require(Shared.Game.ProgressionRules).configure(require(Shared.Config.ProgressionConfig), require(Shared.Config.ItemConfig).Items)
local NarutoRules=require(Shared.Combat.WarcraftArmor)
local DamageService = {
	Applied = Instance.new("BindableEvent"),
	AttackAttempt = Instance.new("BindableEvent"),
	Aggression = Instance.new("BindableEvent"),
}
local Equipment = require(script.Parent.EquipmentEffects)
local Gear=require(Shared.Game.EquipmentRules)
local enabled = true
local physicalBodies: {[Model]: Model} = {}
function DamageService.BindObitoBody(body: Model, owner: Model?)
	physicalBodies[body] = owner
end
local function canReach(attacker: Model, target: Model): boolean
	return not attacker:GetAttribute("ObitoPhase") and not attacker:GetAttribute("ObitoPhysicalBody")
		and attacker:GetAttribute("ObitoRealm")==target:GetAttribute("ObitoRealm")
end
local aodaGuards:{[Model]:{source:Model,untilAt:number}}={}
function DamageService.SetAodaGuard(target:Model,source:Model,untilAt:number)
 aodaGuards[target]={source=source,untilAt=untilAt};target:SetAttribute("AodaGuardUntil",untilAt)
end
function DamageService.IsGuardedBy(target: Model, source: Model, now: number): boolean
 local guard=aodaGuards[target]
 return guard~=nil and guard.source==source and now<guard.untilAt
end
function DamageService.ClearAodaGuard(source:Model)
 for target,guard in aodaGuards do if guard.source==source then target:SetAttribute("AodaGuardUntil",nil);aodaGuards[target]=nil end end
end
local incoming:{[string]:(Model,number,string?,Model)->number}={}
local globalIncoming:{[string]:(Model,number,string?)->number}={}
function DamageService.RegisterGlobalIncoming(id:string,handler:(Model,number,string?)->number) globalIncoming[id]=handler end
function DamageService.RegisterIncoming(id:string,handler:(Model,number,string?,Model)->number) incoming[id]=handler end
local Oil=require(script.Parent.OilStatusService)
function DamageService.SetEnabled(value: boolean) enabled = value end
function DamageService.CanAct(model: Model): boolean
	if not enabled or model:GetAttribute("KakashiDimension") or model:GetAttribute("CombatDisabled") == true or not model:IsDescendantOf(workspace) then return false end
	local state = Teams.GetState()
	local player = game:GetService("Players"):GetPlayerFromCharacter(model)
	if state and player and not Teams.IsParticipant(player) then return false end
	if state and (state.phase ~= "InProgress" or model:GetAttribute("RoundId") ~= state.roundId or not (Teams.IsNeutral(model) or Teams.IsActive(Teams.GetId(model)))) then return false end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end
local function isCombatTarget(target: Model): boolean
	if target:GetAttribute("EntityKind") ~= "Summon" then return true end
	return target:GetAttribute("MadaraGunbaiBarrier") == true or target:GetAttribute("AutonomousSummon") == true or target:GetAttribute("NativeNarutoClone") == true
		or target:GetAttribute("NativeGamakichi") == true or target:GetAttribute("NativeMeditationClone") == true
		or target:GetAttribute("NativeAoda") == true or target:GetAttribute("NativeNagatoSummon") == true
		or target:GetAttribute("KakashiSummon") == true
end
local function enemyTarget(attacker: Model, target: Model): boolean
	if Visibility.guarded(target,workspace:GetServerTimeNow()) then return false end
	if target:GetAttribute("ItachiSealed") then return false end
	if (target:GetAttribute("ZabuzaHidden") or target:GetAttribute("ItachiHidden"))
		and not Visibility.revealed(attacker,target) then return false end
	return DamageService.CanAct(attacker) and DamageService.CanAct(target) and Teams.IsEnemy(attacker, target)
		and not target:GetAttribute("ObitoPhase")
  and not target:GetAttribute("KakashiBuried") and not target:GetAttribute("NagatoHidden") and not FountainZone.Protects(target)
		and isCombatTarget(target)
		and target:GetAttribute("IsDestroyed") ~= true
		and Structures.CanReceive(target)
end
function DamageService.CanDamage(attacker: Model, target: Model): boolean
	if target:GetAttribute("BrushHidden") and not Teams.IsNeutral(attacker) and not Neji.sees(attacker,target)
		and not Visibility.revealed(attacker,target) then return false end
	if Teams.IsNeutral(target) then
		local root=attacker:FindFirstChild("HumanoidRootPart")
		local home=target:GetAttribute("CampHome")
		if attacker:GetAttribute("EntityKind")=="Minion" or attacker:GetAttribute("EntityKind")=="Tower"
			or (root and root:IsA("BasePart") and typeof(home)=="Vector3" and (root.Position-home).Magnitude>Forest.Leash) then return false end
	end
	return canReach(attacker,target) and enemyTarget(attacker,target)
end
function DamageService.CanArriveAtEnemy(attacker: Model,target: Model): boolean
	return attacker:GetAttribute("ObitoDimension")==true and target:GetAttribute("ObitoRealm")==nil and enemyTarget(attacker,target)
end
-- Black fire is a world hazard: its owner and allies are valid victims too.
-- Keep this exception out of normal attacks and every other spell.
function DamageService.CanAmaterasuSource(attacker:Model):boolean
 if not enabled or not attacker:IsDescendantOf(workspace) then return false end
 local state=Teams.GetState()
 return state~=nil and state.phase=="InProgress" and attacker:GetAttribute("RoundId")==state.roundId
end
function DamageService.CanAmaterasuDamage(attacker:Model,target:Model):boolean
 return not target:GetAttribute("ItachiSealed") and canReach(attacker,target) and DamageService.CanAmaterasuSource(attacker) and DamageService.CanAct(target)
  and (not target:GetAttribute("ObitoPhysicalBody") or Teams.IsEnemy(attacker,target))
  and not target:GetAttribute("MadaraGuardActive") and not target:GetAttribute("ObitoPhase")
  and not target:GetAttribute("KakashiBuried") and not target:GetAttribute("NagatoHidden") and not FountainZone.Protects(target)
  and not StructureRules.isStructure(target:GetAttribute("EntityKind"))
  and not target:FindFirstChildOfClass("ForceField") and target:GetAttribute("IsDestroyed")~=true
  and isCombatTarget(target)
end
-- Overlapping ash clouds each own one disarm until the unit leaves that cloud.
local ashClouds: {[Model]: number} = setmetatable({}, {__mode="k"}) :: any
function DamageService.SetAshDisarm(model: Model, inside: boolean)
	local count=(ashClouds[model] or 0)+(if inside then 1 else -1)
	ashClouds[model]=if count>0 then count else nil
end
function DamageService.CanUseBasicAttack(model: Model): boolean
	return ((model:GetAttribute("ItachiDisarmUntil") or 0) :: number)<=workspace:GetServerTimeNow() and not model:GetAttribute("SoulHeld") and not ashClouds[model] and ((model:GetAttribute("SenbonUntil") or 0) :: number)<=workspace:GetServerTimeNow()
end
-- Delivery tags (such as Attack or Amaterasu) also control contact effects.
function DamageService.IsMagical(kind: string?): boolean
 return kind ~= "Attack" and kind ~= "Physical" and kind ~= "Pure"
end

local function apply(attacker: Model, humanoid: Humanoid, amount: number, kind:string?, directTechnique: boolean?, damageCap: number?, critical: boolean?): number
	if kind=="Attack" and not DamageService.CanUseBasicAttack(attacker) then return 0 end
	local target = humanoid.Parent
	if not target or not target:IsA("Model") then return 0 end
 if not (if kind=="Amaterasu" then DamageService.CanAmaterasuDamage(attacker,target) else DamageService.CanDamage(attacker,target)) then return 0 end
	if amount ~= amount or amount <= 0 or amount == math.huge then return 0 end
	-- Validate contact at the body's location, then use the hero's defenses, health and kill ledger.
	if target:GetAttribute("ObitoPhysicalBody") then
		local owner=physicalBodies[target]
		if not owner or not owner:GetAttribute("ObitoPhase") or not DamageService.CanAct(owner)
			or owner:GetAttribute("LifeId")~=target:GetAttribute("LifeId") then return 0 end
		local hp=owner:FindFirstChildOfClass("Humanoid")
		if not hp then return 0 end
		target=owner
		humanoid=hp
	end
 local now = workspace:GetServerTimeNow()
 if ((target:GetAttribute("ArenaShield") or 0) :: number)>now then return 0 end
 local victimKind=target:GetAttribute("EntityKind")
 local hero=victimKind=="Hero"
 local farm=victimKind=="Minion" and ((target:GetAttribute("CampTier") or 0) :: number)<4
 local source=if attacker:GetAttribute("EntityKind")=="Hero" and kind~="Reflected" and kind~="Fixed"
  and (hero or farm or victimKind=="Summon" or victimKind=="Clone" or victimKind=="Minion")
  and Teams.IsEnemy(attacker,target) then Stats.Equipment(attacker) else nil
 local spellHit=kind~="Attack" and kind~="Tool" and kind~="Fixed" and kind~="Reflected"
 if source then
  if spellHit then amount*=Equipment.spellFactor(attacker,now) end
  local boost=if ((attacker:GetAttribute("EclipseUntil") or 0) :: number)>now then 20
   elseif ((attacker:GetAttribute("OilUntil") or 0) :: number)>now then 15 else 0
  amount*=Gear.technique(source.Power+boost,kind)
  if kind=="Attack" and source.Critical>0 then
   local multiplier=Gear.critical(source.Critical,math.random())
   amount*=multiplier
   critical=critical or multiplier>1
  end
  -- Courtyard defenders share minion targeting, but are not farm targets.
  if farm and source.Farm>0 and target:GetAttribute("MinionType")~="Guard" then amount*=1+source.Farm*.01 end
 end
 -- Fixed executions and percent-health pulses use the original pure-damage contract.
 if kind=="Fixed" then kind="Pure" elseif kind=="Tool" then kind="Area" end
 if kind=="Attack" and ((attacker:GetAttribute("ItachiBlindAttack") or 0) :: number)>now and math.random()<.75 then return 0 end
 if kind=="Attack" and target:GetAttribute("EntityKind")=="Tower" and attacker:GetAttribute("EntityKind")=="Minion"
    and ((workspace:GetAttribute("Siege"..tostring(Teams.GetId(attacker))) or 0) :: number)>now then amount*=1.25 end
 if kind=="Attack" and attacker:GetAttribute("EntityKind")=="Hero" then
  -- Only boss objectives retain the hero attack bonus.
  if Teams.IsNeutral(target) and ((target:GetAttribute("CampTier") or 0) :: number)>=4 then amount*=1.25 end
  if ((attacker:GetAttribute("VitalityUntil") or 0) :: number)>now and not target:GetAttribute("IsStructure") and target:GetAttribute("EntityKind")~="Tower" and target:GetAttribute("EntityKind")~="Base" then amount+=6 end
 end
 local spark = kind == "Attack" and Equipment.empowered(attacker, target, now)
 if spark then amount *= 1.25 end
 if target:GetAttribute("EntityKind") == "WatchBell" then
  if kind ~= "Attack" or attacker:GetAttribute("EntityKind") ~= "Hero" then return 0 end
  humanoid:TakeDamage(1)
  return 1
 end
 -- Snapshot before incoming modifiers, armor and overkill clipping.
 local criticalAmount = if critical then amount else nil
 local incomingPower = amount
 local guard=aodaGuards[target]
 if guard then
  if workspace:GetServerTimeNow()>=guard.untilAt or not DamageService.CanAct(guard.source) then target:SetAttribute("AodaGuardUntil",nil);aodaGuards[target]=nil
  elseif DamageService.IsMagical(kind) then amount*=.7 end
 end
	if ArenaRules.active(attacker,1,now) then amount*=1.15; incomingPower*=1.15 end
	local unblocked=amount
	if ArenaRules.active(target,5,now) then amount*=.8 end
	local modifier=incoming[tostring(target:GetAttribute("HeroId"))];if modifier then amount=modifier(target,amount,kind,attacker) end
 for _,handler in globalIncoming do amount=handler(target,amount,kind) end
	local before = humanoid.Health
	if attacker:GetAttribute("NativeNarutoClone") == true then
		local multiplier = attacker:GetAttribute("OutgoingDamageMultiplier") :: number
		amount *= multiplier
		incomingPower *= multiplier
	end
	if target:GetAttribute("NativeNarutoClone") == true then amount *= (target:GetAttribute("IncomingDamageMultiplier") :: number) end
	local stats = Stats.GetForModel(target)
 if stats and kind=="Attack" then amount *= 1 - stats.BasicAttackReduction end
 local armorRules=if target:GetAttribute("HeroId")=="OrangeNinja" or target:GetAttribute("NativeNarutoClone")==true then NarutoRules else Rules
	if DamageService.IsMagical(kind) then
  local resistance = if stats then stats.MagicResistance else (target:GetAttribute("MagicResistance") or 0) :: number
  amount *= Gear.magic(resistance,if source then source.Breach else 0)
 elseif kind=="Pure" then -- Bypasses both defenses.
 elseif stats then
  local poison=(target:GetAttribute("SnakePoisonUntil") or 0) :: number
  local shred=if poison>now then (target:GetAttribute("SnakePoisonArmor") or 0) :: number else 0
  amount*=Gear.physical(stats.Defense-stats.GearArmor-shred,stats.GearArmor,
   if source then source.Pierce else 0,target:GetAttribute("HeroId")=="OrangeNinja")
	elseif target:GetAttribute("Ningame") or target:HasTag("MadaraWoodClone") or target:GetAttribute("MadaraGunbaiBarrier")==true or target:GetAttribute("NativeNagatoSummon")==true or target:GetAttribute("NativeGamakichi")==true or target:GetAttribute("NativeAoda")==true or target:GetAttribute("NativeNarutoClone")==true then amount=armorRules.mitigate(amount,(target:GetAttribute("SummonArmor") or 0) :: number) end
	amount = Equipment.defend(attacker, target, amount, kind, now)
	Life.Register(target)
	if victimKind == "Tower" then
		amount *= TowerDefense.multiplier(target)
	elseif victimKind == "Base" then
		local match = Teams.GetState()
		if match then amount *= Pacing.structureDamage(Pacing.elapsed(match.phase, match.startedAt, workspace:GetServerTimeNow())) end
	end
	local reduction = math.max(0, incomingPower-amount)
	amount=math.min(amount,damageCap or math.huge)
	local beforeShield = amount
 if hero then amount=Equipment.absorb(target,amount,DamageService.IsMagical(kind),kind=="Attack",now) end
 humanoid:TakeDamage(math.min(amount,before))
	local dealt = math.max(0, before - humanoid.Health)
	-- Report mitigation separately from HP lost. Overkill and per-cast caps
	-- cannot inflate shields. A fully absorbed hit still counts as protection.
	if hero then
		local victim = Players:GetPlayerFromCharacter(target)
		if victim then
			CombatMetrics.received(victim.UserId, dealt, reduction + math.max(0, beforeShield-amount))
		end
	end
	if target:GetAttribute("Arena") and dealt>0 then Arena.hit(attacker,target,dealt,unblocked-amount,now) end
	if dealt > 0 then
		if kind == "Attack" and attacker:GetAttribute("EntityKind") == "Hero" then
			local owner = Players:GetPlayerFromCharacter(attacker)
			if owner then CombatMetrics.attack(owner.UserId, now) end
		elseif hero and attacker:GetAttribute("EntityKind") == "Summon" then
			local owner = attacker:GetAttribute("SummonOwner")
			if typeof(owner) == "number" and not attacker:GetAttribute("TrainingBotId") then
				local clone = attacker:GetAttribute("NativeNarutoClone") or attacker:GetAttribute("HeroClone")
					or attacker:GetAttribute("NativeMeditationClone") or attacker:HasTag("MadaraWoodClone")
				CombatMetrics.summon(owner, clone == true, dealt)
			end
		end
  if hero then Equipment.threshold(target,humanoid,before,now) end
  Equipment.contact(attacker,target,kind=="Attack",spellHit,now)
  if source and source.Wound>0 and hero and ((target:GetAttribute("WoundedUntil") or 0) :: number)<now+2.8 then
   target:SetAttribute("WoundedUntil",now+3)
  end
  if source and kind=="Attack" and (hero or farm) and source.Drain>0 then
   local hp=attacker:FindFirstChildOfClass("Humanoid")
   if hp and hp.Health>0 then
    hp.Health=math.min(hp.MaxHealth,hp.Health+Gear.leech(dealt,Equipment.drain(attacker,hp,source.Drain,now),hero)*Gear.healing(attacker,now))
   end
  end
		if spark then Equipment.consumeStrike(attacker, now) end
		if directTechnique then Equipment.techniqueHit(attacker, target, now) end
		if hero then
			-- No escalation from friendly hazards, attempted hits or minion trades.
			-- Lane minions react
			-- to deliberate attacks and direct techniques, never an area tick.
			local actor = attacker:GetAttribute("EntityKind")
			if (actor == "Hero" or actor == "Summon") and Teams.IsEnemy(attacker,target) then
				local targeted = kind == "Attack" or (directTechnique == true and kind ~= "Area"
					and kind ~= "Reflected" and kind ~= "Amaterasu")
				DamageService.Aggression:Fire(attacker,target,targeted,kind)
			end
		end
		TowerRewards.Confirmed(attacker, target)
		Life.Record(attacker, target)
  if source and kind=="Attack" and hero and ((target:GetAttribute("MirrorUntil") or 0) :: number)>now then
   local hp=attacker:FindFirstChildOfClass("Humanoid")
   if hp and hp.Health>0 then DamageService.Apply(target,hp,dealt*.3,"Reflected") end
  end
		local match = Teams.GetState()
		DamageService.Applied:Fire(attacker, target, dealt, if match then match.roundId else nil, kind, critical == true, criticalAmount)
	end
	return dealt
end
function DamageService.NotifyAttackAttempt(attacker: Model,target: Model)
 if DamageService.CanUseBasicAttack(attacker) and DamageService.CanDamage(attacker,target) then
  local untilAt=(target:GetAttribute("SasukeGenjutsuUntil") or 0) :: number
  local sleeping=(target:GetAttribute("SleepUntil") or 0) :: number
  -- Consume before firing callbacks: attack start and contact cannot award twice.
  local bonus=untilAt>workspace:GetServerTimeNow() and sleeping>workspace:GetServerTimeNow()
  if bonus then target:SetAttribute("SasukeGenjutsuUntil",nil) end
  DamageService.AttackAttempt:Fire(attacker,target)
  local humanoid=target:FindFirstChildOfClass("Humanoid")
  if bonus and humanoid then DamageService.Apply(attacker,humanoid,50,"Pure") end
 end
end
function DamageService.Apply(attacker: Model, humanoid: Humanoid, amount: number, kind:string?, directTechnique: boolean?, damageCap: number?, critical: boolean?): number
	debug.profilebegin("Combat.Damage")
	local dealt=apply(attacker,humanoid,amount,kind,directTechnique,damageCap,critical)
	debug.profileend()
	return dealt
end
function DamageService.ApplyAttack(attacker: Model,humanoid: Humanoid,amount: number,critical: boolean?): number
 if not DamageService.CanUseBasicAttack(attacker) then return 0 end
 local target=humanoid.Parent
 if target and target:IsA("Model") then DamageService.NotifyAttackAttempt(attacker,target) end
 if target and target:GetAttribute("NativeAoda")==true and math.random()<.3 then return 0 end
 if Oil.MissesAttack(attacker) then return 0 end
 return DamageService.Apply(attacker,humanoid,amount,"Attack",nil,nil,critical)
end
return DamageService
