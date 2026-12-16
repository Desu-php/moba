--!strict
local KunaiSlow=require(script.Parent.KunaiSlow)
local Targeting = require(script.Parent.SummonTargeting)
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Definitions = require(Shared.Abilities.NarutoDefinitions)
local Units = require(Shared.Abilities.WorldUnits)
local Domain = require(Shared.Abilities.CloneState)
local Commands = require(Shared.Abilities.CloneCommands)
local Formulas = require(Shared.Abilities.NarutoRules).configure(Definitions)
local Combat = require(Shared.Config.CombatConfig)
local AttackRules=require(Shared.Combat.BasicAttackRules)
local Fighters = require(script.Parent.FighterStateService)
local Damage = require(script.Parent.DamageService)
local Stats = require(script.Parent.CharacterStatsService)
local Targets = require(script.Parent.AbilityTargetService)
local Push = require(script.Parent.AbilityDisplacementService)
local Oil=require(script.Parent.OilStatusService)
local Navigation = require(script.Parent.CloneNavigation)
local Collision = require(script.Parent.SummonCollision)
local Autonomy = require(Shared.Abilities.CloneAutonomyPolicy)
local cloneProfile: Targeting.Profile = { acquire = Autonomy.AcquireRadius, pursue = Autonomy.PursueRadius, siege = Autonomy.AcquireRadius, leash = Autonomy.OwnerLeash }
local Formation = require(Shared.Abilities.CloneNavigationPolicy)
local Forms = require(Shared.Abilities.CloneFormRules)
export type Record = { model: Model, root: BasePart, humanoid: Humanoid, owner: Player, state: Domain.State,
	clone: Domain.Clone, nextHit: number, attackDamage: number,attackDice:number,attackSides:number,
	autoTarget: Model?, nextScan: number, returning: boolean, lastStep: number?, nextStep: number,
	assignedTarget: Model?, lastStrike: number, speed:number, interval:number, reach:number, form:string }
local Service = { Spawned = Instance.new("BindableEvent"), Visual = Instance.new("BindableEvent") }
local records: { [Model]: Record } = {}
local targetSerial = 0
local nextFormation = 0
local function coordinate(now: number)
	if now < nextFormation then return end; nextFormation = now + .2
	local groups: { [Model]: { Record } } = {}
	for _, record in records do
		local target = record.assignedTarget
		if target and record.humanoid.Health > 0 and Damage.CanDamage(record.model, target) then
			if not groups[target] then groups[target] = {} end
			table.insert(groups[target], record)
		end
	end
	for target, group in groups do
		-- Clones that have not struck yet get the next free place. Regular attack cooldowns remain intact.
		table.sort(group, function(a: Record, b: Record): boolean
			if a.lastStrike ~= b.lastStrike then return a.lastStrike < b.lastStrike end
			if a.owner.UserId ~= b.owner.UserId then return a.owner.UserId < b.owner.UserId end
			return a.clone.id < b.clone.id
		end)
		for index, record in group do Navigation.SetFrontline(record.model, target, index <= Formation.FrontlineLimit) end
	end
end
local function targetId(model: Model): string
	local id = model:GetAttribute("AbilityEntityId")
	if typeof(id) == "string" then return id end
	targetSerial += 1; id = "entity-" .. tostring(targetSerial); model:SetAttribute("AbilityEntityId", id); return id :: string
end
function Service.EntityId(model: Model): string return targetId(model) end
function Service.GetAll(): { [Model]: Record } return records end
function Service.GetCount(): number local count = 0; for _ in records do count += 1 end; return count end
function Service.Remove(model: Model)
	local record = records[model]; if not record then return end
	Navigation.Remove(model); records[model] = nil; Domain.remove(record.state, record.clone); Fighters.Remove(model); model:Destroy()
end
function Service.ClearOwner(player: Player)
	for model, record in records do if record.owner == player then Service.Remove(model) end end
end
function Service.Reset() for model in records do Service.Remove(model) end end
function Service.Spawn(player: Player, character: Model, state: Domain.State, clone: Domain.Clone, _commands: Commands.State,payloadVariant:string?): Model?
	local sourceRoot = character:FindFirstChild("HumanoidRootPart"); local sourceHumanoid = character:FindFirstChildOfClass("Humanoid")
	if not sourceRoot or not sourceRoot:IsA("BasePart") or not sourceHumanoid or sourceHumanoid.Health <= 0 then Domain.remove(state, clone); return nil end
	local previous = character.Archivable; character.Archivable = true
	local model = character:Clone(); character.Archivable = previous
	local now=workspace:GetServerTimeNow()
 local sage=character:GetAttribute("SagePhase")=="Active"
 local kcmRank=if character:GetAttribute("KcmActive")==true then math.clamp((character:GetAttribute("KcmRank") or 1) :: number,1,2) else 0
 local form=Forms.profile(sage,kcmRank,character:GetAttribute("KuramaActive")==true)
 local stats=Stats.Get(player)
 -- Illusions copy appearance/stats at creation, not the owner's cast locks,
 -- active abilities, charge timers, cooldowns or future transformation events.
 for key in model:GetAttributes() do model:SetAttribute(key,nil) end
 for _,key in {"HeroId","TeamId","RoundId"} do model:SetAttribute(key,character:GetAttribute(key)) end
 for _,child in model:GetChildren() do
  if child.Name=="HeroAppearance" and child:GetAttribute("AppearanceForm")==form.form then
   -- Cloning the entire rig already remapped its cosmetic welds to the new limbs.
   model:SetAttribute("HeroVisualForm",form.form)
   model:SetAttribute("HeroAppearanceVersion",child:GetAttribute("AppearanceVersion"))
  elseif child.Name=="HeroAppearance" or child.Name=="PreviousHeroAppearance" or child.Name=="KuramaCombatBody" or child:IsA("Highlight") then child:Destroy() end
 end
 model:SetAttribute("NativeNarutoClone",true);model:SetAttribute("CloneForm",form.form);model:SetAttribute("CloneRawtype",form.rawtype)
 model:SetAttribute("KuramaActive",form.form=="Kurama");model:SetAttribute("KcmActive",form.form=="KCM");model:SetAttribute("KcmRank",kcmRank)
 model:SetAttribute("SagePhase",if sage then "Active" else "")
 model:SetAttribute("SageAuraUntil",if sage and ((character:GetAttribute("SageAuraUntil") or 0) :: number)>now then clone.expiresAt else 0)
 model:SetAttribute("SageExpiresAt",clone.expiresAt)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.EvaluateStateMachine = false
	-- These anchored, non-colliding copies use kinematic joints and fixed body
	-- sizes. Keep both R15 joint types, their attachments and all clothing.
	humanoid.AutomaticScalingEnabled = false
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("ForceField") then item:Destroy()
		elseif item:IsA("NoCollisionConstraint") or item:IsA("BallSocketConstraint")
			or item:IsA("WrapTarget") or (item:IsA("Vector3Value") and (item.Name=="OriginalSize" or item.Name=="OriginalPosition")) then
			item:Destroy()
		elseif item:IsA("BasePart") then item.CanCollide = false; item.CanTouch = false; item.Massless = true end
	end
	model:SetAttribute("OilUntil",nil); model:SetAttribute("OilMoveMultiplier",nil); model:SetAttribute("OilMissAt",nil); game:GetService("CollectionService"):RemoveTag(model,"GamakichiOilStatus")
 game:GetService("CollectionService"):RemoveTag(model,"NarutoSage")
 model:SetAttribute("RasenganVariant",if clone.hasPayload then payloadVariant or "Rasengan" else nil)
 if not model:FindFirstChild("HeroAppearance") then require(script.Parent.HeroAppearanceService).Apply(model) end
 model.Name = "ShadowClone"; model:SetAttribute("EntityKind", "Summon"); model:SetAttribute("NativeNarutoClone", true)
	model:SetAttribute("SummonOwner", player.UserId); model:SetAttribute("CombatDisabled", false)
	model:SetAttribute("AbilityId", ""); model:SetAttribute("AbilityEntityId", nil); model:SetAttribute("LifeId", nil)
	model:SetAttribute("RasenganPhase", ""); model:SetAttribute("RasenganSelfPauseUntil", 0)
	model:SetAttribute("CombatState", "Idle"); model:SetAttribute("RasenganHeld", clone.hasPayload); model:SetAttribute("RasenganVisible", clone.hasPayload)
	model:SetAttribute("RasenganExpiresAt", clone.expiresAt)
	model:SetAttribute("OutgoingDamageMultiplier", clone.outgoingMultiplier); model:SetAttribute("IncomingDamageMultiplier", clone.incomingMultiplier)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
 if form.form=="Kurama" then root.Size=Vector3.new(13,root.Size.Y,13) end
	-- Navigation owns movement. Collision groups also protect against copied-rig
	-- initialization restoring CanCollide after these explicit flags are set.
	-- Explicit prototype inheritance policy: copy current/max HP once, without .05 scaling.
	local speed=stats.WalkSpeed -- Native IllusionsGetMoveSpeedBonus=1, including owned items.
 humanoid.WalkSpeed=speed; humanoid.MaxHealth = sourceHumanoid.MaxHealth; humanoid.Health = sourceHumanoid.Health
 model:SetAttribute("SummonArmor",stats.Defense)
 model:SetAttribute("MagicResistance",stats.MagicResistance)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; humanoid.BreakJointsOnDeath = false
	root.Anchored = true; model.PrimaryPart = root
	-- Give each new clone its own spawn position, including a mass cast.
	local offset = Vector3.zero
	for index = 1, 80 do
		local x, z = Formation.slot(index, if form.form=="Kurama" then 15 else math.max(4.2, sourceRoot.Size.X * 2), if form.form=="Kurama" then 8 else 3)
		local candidate = sourceRoot.CFrame:VectorToWorldSpace(Vector3.new(x, 0, z))
		local free = true
		for _, other in records do
			if (other.root.Position - (sourceRoot.Position + candidate)).Magnitude < (if form.form=="Kurama" then 13 else 2.5) then free = false; break end
		end
		if free then offset = candidate; break end
	end
	local ray = RaycastParams.new(); ray.FilterType = Enum.RaycastFilterType.Exclude; ray.FilterDescendantsInstances = { character }; ray.RespectCanCollide = true
	local wall = workspace:Blockcast(sourceRoot.CFrame, root.Size, offset, ray)
	if wall and offset.Magnitude > 0 then offset = offset.Unit * math.max(0, wall.Distance - 0.01) end
	local folder = workspace:FindFirstChild("HeroSummons")
	if not folder then folder = Instance.new("Folder"); folder.Name = "HeroSummons"; folder.Parent = workspace end
	Collision.Apply(model)
	model:PivotTo(character:GetPivot() + offset); model.Parent = folder
	-- Native illusions copy their caster. Snapshot the actual game's hero attack
 -- ledger. Only 35% of flat gear attack passes to clones. DamageService then applies A03B's .30 factor exactly once. Do not
 -- give clones a second, incompatible strength formula or the old flat 5 base.
 local attackProfile=Combat.Profiles[tostring(character:GetAttribute("CombatProfileId"))] or Combat.Profiles.OrangeNinja
 local attack=attackProfile.Damage*stats.AttackDamageMultiplier+stats.AttackDamageBonus-stats.GearAttack*.65
 local interval=Forms.interval(form.cooldown,stats.Agility)
 model:SetAttribute("CloneAttackDamage",attack);model:SetAttribute("CloneAttackMin",attack+attackProfile.DamageDice);model:SetAttribute("CloneAttackMax",attack+attackProfile.DamageDice*attackProfile.DamageSides)
 model:SetAttribute("CloneAttackInterval",interval);model:SetAttribute("CloneMoveSpeed",speed)
	records[model] = { model = model, root = root, humanoid = humanoid, owner = player, state = state, clone = clone,
		assignedTarget = nil, lastStrike = 0,
		autoTarget = nil, nextScan = 0, returning = false, lastStep = nil, nextStep = 0,
		nextHit = 0, attackDamage = attack,attackDice=attackProfile.DamageDice,attackSides=attackProfile.DamageSides,speed=speed,interval=interval,reach=Units.toStuds(form.range),form=form.form }
	Navigation.Register(model, root, humanoid)
	Fighters.GetOrCreate(model); Service.Spawned:Fire(model)
	return model
end
-- Spread mass casts over two 60 Hz frames. Integrate actual elapsed time
-- for each clone, including on slower servers. Expiry still runs every frame.
local stepPeriod = 1/30
function Service.Update(now: number, delta: number, sourceStats: (Player) -> (number, number))
	coordinate(now)
	local counts: {[Model]: number} = {}
	for _, record in records do
		local target = record.assignedTarget
		if target and record.humanoid.Health > 0 then counts[target] = (counts[target] or 0) + 1 end
	end
	for model, record in records do
		local clone, owner = record.clone, record.owner
		if not model.Parent or record.humanoid.Health <= 0 or owner.Parent ~= Players or now >= clone.expiresAt
			or record.root.Position.Y < workspace.FallenPartsDestroyHeight
			or record.state.clones[clone.id] ~= clone then Service.Remove(model); continue end
		if now < record.nextStep then continue end
		local elapsed = if record.lastStep then now - record.lastStep else delta
		record.lastStep = now
		local phase = (clone.id % 2) * stepPeriod / 2
		record.nextStep = (math.floor((now - phase)/stepPeriod) + 1) * stepPeriod + phase
		local previous = record.assignedTarget
		if previous then counts[previous] -= 1 end
		record.assignedTarget = nil
		if model:GetAttribute("RasenganHeld") ~= clone.hasPayload then
			model:SetAttribute("RasenganHeld", clone.hasPayload); model:SetAttribute("RasenganVisible", clone.hasPayload)
		end
		local character = owner.Character
		-- Gravity runs before orders/control locks, so Hold and owner death cannot freeze a falling clone.
		if not Navigation.Settle(model, character or model, elapsed) then
			model:SetAttribute("SummonBehavior", "Landing"); Navigation.Stop(model); continue
		end
		local fighter = Fighters.Get(model)
		if fighter and (fighter.logic.mode == "Stunned" or (fighter.sleep and fighter.sleep.active)) then Navigation.Stop(model); continue end
		if not character or not Damage.CanAct(character) then
			record.autoTarget = nil; Navigation.Stop(model); continue
		end
		local ownerRoot = character:FindFirstChild("HumanoidRootPart")
		if not ownerRoot or not ownerRoot:IsA("BasePart") then Navigation.Stop(model); continue end
		local ownerDistance = (ownerRoot.Position - record.root.Position).Magnitude
		if ownerDistance > Autonomy.OwnerLeash then record.returning = true end
		if record.returning and ownerDistance < Autonomy.ReturnRadius then record.returning = false end
		if record.returning then
			record.autoTarget = nil
		elseif now >= record.nextScan then
			record.nextScan = now + Autonomy.ScanInterval
			record.autoTarget = Targeting.choose(model, record.root.Position, record.autoTarget, cloneProfile, ownerRoot.Position, counts)
		end
		local target = record.autoTarget
		if target and not Damage.CanDamage(model, target) then target = nil; record.autoTarget = nil end
		record.assignedTarget = target
		if target then counts[target] = (counts[target] or 0) + 1 end
		model:SetAttribute("SummonBehavior", if target then (if target:GetAttribute("EntityKind")=="Tower" then "Siege" else "Attack") elseif record.returning then "Return" else "Follow")
		model:SetAttribute("SummonTarget", if target then target.Name else "")
		local destination = if target then target:FindFirstChild("HumanoidRootPart") else character:FindFirstChild("HumanoidRootPart")
		if not destination or not destination:IsA("BasePart") then Navigation.Stop(model); continue end
		local distance = destination.Position - record.root.Position
		local flat = distance * Vector3.new(1, 0, 1)
        -- KCM's native range is zero (collision-edge melee). The Roblox path
        -- solver reserves a 2.5-stud contact slot, so allow that slot to strike.
		local stop = if target then math.max(2.75,record.reach + (record.root.Size.X + destination.Size.X) / 2) else (if record.form=="Kurama" then 18 else record.root.Size.X * 3)
		if flat.Magnitude > 0.001 and record.root.CFrame.LookVector:Dot(flat.Unit) < .99999 then record.root.CFrame = CFrame.lookAt(record.root.Position, record.root.Position + flat) end
		if target and now >= record.nextHit and distance.Magnitude <= stop + 0.01 and Navigation.CanStrike(model, target) and Targets.Visible(model, target, record.root.Position, destination.Position) then
			record.nextHit = now + record.interval/KunaiSlow.multiplier(model,now)/(if ((model:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number)>now then .6 else 1)
			record.lastStrike = now
			model:SetAttribute("SummonSwingAt", now); model:SetAttribute("SummonSwingStep", 1)
            model:SetAttribute("SummonSwingSerial",((model:GetAttribute("SummonSwingSerial") or 0) :: number)+1)
			local humanoid = target:FindFirstChildOfClass("Humanoid")
			if humanoid then
				local payload = Domain.takePayload(record.state, clone, now, targetId(target), true, target:GetAttribute("EntityKind") ~= "Hero" and target:GetAttribute("EntityKind") ~= "Minion" and target:GetAttribute("EntityKind") ~= "Summon")
				if payload and Domain.claimPayload(record.state, payload) then
                    model:SetAttribute("RasenganHeld",false);model:SetAttribute("RasenganVisible",false);model:SetAttribute("CloneRasenganStrikeAt",now)
					local level, strength = sourceStats(owner)
					local raw = Formulas.clonePayloadDamage(level, strength)
					local dealt = if raw then Damage.Apply(character, humanoid, raw) else 0
					local lethal = dealt > 0 and humanoid.Health <= 0
                    Service.Visual:Fire({kind="RasenganContact",source=model,position=destination.Position,variant=tostring(model:GetAttribute("RasenganVariant"))})
					local round, life = record.state.round, record.state.life
					Push.Begin(model, target, now, 0.5, 0, 12, 12, 0.01, function()
						local currentTarget = target :: Model
						return record.state.round == round and record.state.life == life
							and (Damage.CanDamage(model, currentTarget) or (lethal and currentTarget:IsDescendantOf(workspace) and Damage.CanAct(model)))
					end,function() Service.Visual:Fire({kind="RasenganFinish",source=model,position=destination.Position,variant=tostring(model:GetAttribute("RasenganVariant"))}) end,
                    function() Service.Visual:Fire({kind="RasenganTrail",source=model,position=destination.Position,variant=tostring(model:GetAttribute("RasenganVariant"))}) end)
				end
				local roll=AttackRules.roll(record.attackDice,record.attackSides,math.random)
				Damage.ApplyAttack(model, humanoid, record.attackDamage+roll)
			end
		end
		local moving = Navigation.Step(model, character, target or character, destination, stop, now, elapsed,
			record.speed * Oil.Movement(model, now)*(if ((model:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number)>now then .6 else 1))
		model:SetAttribute("SummonMoving", moving)
	end
end
return Service
