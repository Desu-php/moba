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
local Strike = require(script.Parent.NpcStrike)
local Stats = require(script.Parent.CharacterStatsService)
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
	assignedTarget: Model?, front: Model?, slot: number, spawnAnchor: Vector3?, role: string, cover: boolean, breakUntil: number, speed:number, interval:number, reach:number, form:string }
local Service = { Visual = Instance.new("BindableEvent") }
local records: { [Model]: Record } = {}
local targetSerial = 0
type Squad = {
	heading: Vector3, facing: Vector3, anchor: Vector3, movedAt: number, trail: {Vector3},
	pack: Targeting.Pack?, scanAt: number, slots: {[number]: boolean}, sideIndex: number, rearIndex: number,
}
local squads: {[Player]: Squad} = {}
type Contact = {model: Model, untilAt: number}
local attacks: {[Model]: Contact} = setmetatable({}, {__mode="k"}) :: any
local threats: {[Model]: Contact} = setmetatable({}, {__mode="k"}) :: any
local function remember(attacker: Model, victim: Model)
	if attacker:GetAttribute("EntityKind")~="Hero" or victim:GetAttribute("EntityKind")~="Hero" then return end
	local deadline=workspace:GetServerTimeNow()+Autonomy.RecallGrace
	attacks[attacker]={model=victim,untilAt=deadline}
	threats[victim]={model=attacker,untilAt=deadline}
end
Damage.AttackAttempt.Event:Connect(remember)
Damage.Applied.Event:Connect(function(attacker: Model, victim: Model, dealt: number)
	if dealt>0 then remember(attacker,victim) end
end)

local function reserve(player: Player, root: BasePart): (Squad, number)
	local squad = squads[player]
	if not squad then
		local look = root.CFrame.LookVector * Vector3.new(1,0,1)
		local axis=if look.Magnitude>.01 then look.Unit else Vector3.new(0,0,-1)
		local created: Squad = {
			heading=axis,facing=axis,
			anchor=root.Position,movedAt=0,trail={root.Position},pack=nil,scanAt=0,slots={},sideIndex=1,rearIndex=1,
		}
		squad=created
		squads[player]=created
	end
	local index=1
	while squad.slots[index] do index+=1 end
	squad.slots[index]=true
	return squad,index
end

local function travel(squad: Squad, root: BasePart, now: number)
	local center=root.Position
	local delta = (center-squad.anchor)*Vector3.new(1,0,1)
	if delta.Magnitude<1.5 then return end
	if delta.Magnitude>Autonomy.OwnerLeash then
		table.clear(squad.trail)
		squad.scanAt=0
	end
	squad.heading=delta.Unit
	-- Sample facing only after translation. Turning in place keeps slots still.
	local look=root.CFrame.LookVector*Vector3.new(1,0,1)
	if look.Magnitude>.01 then squad.facing=look.Unit end
	squad.sideIndex=1
	squad.rearIndex=1
	squad.anchor=center
	squad.movedAt=now
	table.insert(squad.trail,1,center)
	if #squad.trail>26 then table.remove(squad.trail) end
end

local function escortFor(squad: Squad, slot: number, large: boolean, center: Vector3): Navigation.Escort
	local x,z = Formation.escort(slot,large)
	local heading=squad.facing
	local right=Vector3.new(-heading.Z,0,heading.X)
	local trail=squad.trail
	local depth=math.min(36,z+math.abs(x))
	local fallback=trail[math.min(#trail,1+math.floor(depth/1.5))]
	if #trail==1 then fallback=center-heading*z end
	return {offset=right*x-heading*z,heading=heading,trail=fallback,radius=Formation.regroupRadius(slot,large)}
end

local function scan(squad: Squad, character: Model, center: Vector3, now: number): Targeting.Pack
	local pack=squad.pack
	if not pack or now>=squad.scanAt then
		pack=Targeting.scan(character,center,Autonomy.OwnerLeash,now)
		squad.pack=pack
		squad.scanAt=now+Autonomy.ScanInterval*.5
	end
	assert(pack)
	local hit,threat=attacks[character],threats[character]
	pack.focus=if hit and hit.untilAt>now then hit.model else nil
	pack.threat=if threat and threat.untilAt>now then threat.model else nil
	return pack
end

local nextFormation = 0
local counts: {[Model]: number} = {}
local function coordinate(now: number)
	if now < nextFormation then return end
	nextFormation = now + .2
	local groups: { [Model]: { Record } } = {}
	local owners: { [Player]: { Record } } = {}
	for _, record in records do
		if record.humanoid.Health<=0 then continue end
		if not owners[record.owner] then owners[record.owner]={} end
		table.insert(owners[record.owner],record)
		local target = record.assignedTarget
		if target and Damage.CanDamage(record.model, target) then
			if not groups[target] then groups[target] = {} end
			table.insert(groups[target], record)
		end
	end
	for _,team in owners do
		table.sort(team,function(a: Record,b: Record) return a.slot<b.slot end)
		for rank,record in team do
			record.role=Formation.role(rank,#team)
			record.cover=rank<=math.min(4,math.ceil(#team/4))
		end
	end
	for target, group in groups do
		-- Keep a fighter in place through its cooldown. Charged clones
		-- have first claim to contact so they can deliver their Rasengan.
		table.sort(group, function(a: Record,b: Record): boolean
			-- Keep a charging ally from displacing a committed attacker.
			local aBusy,bBusy=Strike.busy(a.model),Strike.busy(b.model)
			if aBusy~=bBusy then return aBusy end
			if a.clone.hasPayload~=b.clone.hasPayload then return a.clone.hasPayload end
			local af,bf=a.front==target,b.front==target
			if af~=bf then return af end
			if a.owner.UserId~=b.owner.UserId then return a.owner.UserId<b.owner.UserId end
			return a.slot<b.slot
		end)
		for index,record in group do
			local front=index<=Formation.FrontlineLimit
			record.front=if front then target else nil
			local flank: Vector3? = nil
			if record.role=="Flank" then
				local axis=squads[record.owner].heading
				flank=Vector3.new(-axis.Z,0,axis.X)*(if record.slot%2==1 then -1 else 1)
			end
			Navigation.SetFrontline(record.model,target,front,flank)
		end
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
	local squad=squads[record.owner]
	squad.slots[record.slot]=nil
	if not next(squad.slots) then squads[record.owner]=nil end
	Strike.cancel(model)
	Navigation.Remove(model); records[model] = nil; Domain.remove(record.state, record.clone); Fighters.Remove(model); model:Destroy()
end
function Service.ClearOwner(player: Player)
	for model, record in records do if record.owner == player then Service.Remove(model) end end
end
function Service.Reset()
	for model in records do Service.Remove(model) end
	table.clear(attacks)
	table.clear(threats)
	nextFormation=0
end
function Service.Spawn(player: Player, character: Model, state: Domain.State, clone: Domain.Clone, _commands: Commands.State,payloadVariant:string?): Model?
	local sourceRoot = character:FindFirstChild("HumanoidRootPart"); local sourceHumanoid = character:FindFirstChildOfClass("Humanoid")
	if not sourceRoot or not sourceRoot:IsA("BasePart") or not sourceHumanoid or sourceHumanoid.Health <= 0 then Domain.remove(state, clone); return nil end
	local now=workspace:GetServerTimeNow()
 local sage=character:GetAttribute("SagePhase")=="Active"
 local kcmRank=if character:GetAttribute("KcmActive")==true then math.clamp((character:GetAttribute("KcmRank") or 1) :: number,1,2) else 0
 local form=Forms.profile(sage,kcmRank,character:GetAttribute("KuramaActive")==true)
 local stats=Stats.Get(player)
 local model = require(script.Parent.NpcBody).create(character,form.form)
 model:SetAttribute("NativeNarutoClone",true);model:SetAttribute("CloneForm",form.form);model:SetAttribute("CloneRawtype",form.rawtype)
 model:SetAttribute("KuramaActive",form.form=="Kurama");model:SetAttribute("KcmActive",form.form=="KCM");model:SetAttribute("KcmRank",kcmRank)
 model:SetAttribute("SagePhase",if sage then "Active" else "")
 model:SetAttribute("SageAuraUntil",if sage and ((character:GetAttribute("SageAuraUntil") or 0) :: number)>now then clone.expiresAt else 0)
 model:SetAttribute("SageExpiresAt",clone.expiresAt)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
 model:SetAttribute("RasenganVariant",if clone.hasPayload then payloadVariant or "Rasengan" else nil)
 model.Name = "ShadowClone"; model:SetAttribute("EntityKind", "Summon"); model:SetAttribute("AutonomousSummon", true)
	model:SetAttribute("SummonOwner", player.UserId); model:SetAttribute("CombatDisabled", false)
	model:SetAttribute("AbilityId", ""); model:SetAttribute("AbilityEntityId", nil); model:SetAttribute("LifeId", nil)
	model:SetAttribute("RasenganPhase", ""); model:SetAttribute("RasenganSelfPauseUntil", 0)
	model:SetAttribute("CombatState", "Idle"); model:SetAttribute("RasenganHeld", clone.hasPayload); model:SetAttribute("RasenganVisible", clone.hasPayload)
	model:SetAttribute("RasenganExpiresAt", clone.expiresAt)
	model:SetAttribute("OutgoingDamageMultiplier", clone.outgoingMultiplier); model:SetAttribute("IncomingDamageMultiplier", clone.incomingMultiplier)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
 if form.form=="Kurama" then root.Size=Vector3.new(13,root.Size.Y,13) end
	-- Explicit prototype inheritance policy: copy current/max HP once, without .05 scaling.
	local speed=stats.WalkSpeed -- Native IllusionsGetMoveSpeedBonus=1, including owned items.
 humanoid.WalkSpeed=speed; humanoid.MaxHealth = sourceHumanoid.MaxHealth; humanoid.Health = sourceHumanoid.Health
 model:SetAttribute("SummonArmor",stats.Defense)
 model:SetAttribute("MagicResistance",stats.MagicResistance)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; humanoid.BreakJointsOnDeath = false
	root.Anchored = true; model.PrimaryPart = root
	-- Give each new clone its own spawn position, including a mass cast.
	local squad,slot=reserve(player,sourceRoot)
	local large=form.form=="Kurama"
	local center=sourceRoot.Position
	local ray=RaycastParams.new()
	ray.FilterType=Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances={character}
	ray.RespectCanCollide=true
	ray.CollisionGroup="SurvivalSummons"
	local width=math.max(2.2,root.Size.X)
	local size=Vector3.new(width,math.max(4,root.Size.Y),width)
	local nearby: {BasePart} = {}
	for _,other in records do
		if (other.root.Position-sourceRoot.Position).Magnitude < (if form.form=="Kurama" then 176 else 96) then table.insert(nearby,other.root) end
	end
	local lower: Vector3? = nil
	local function free(candidate: Vector3): boolean
		local point=center+candidate
		for _, other in nearby do
			if ((other.Position-point)*Vector3.new(1,0,1)).Magnitude < (width+other.Size.X)/2+.4 then return false end
		end
		if workspace:Blockcast(CFrame.new(center),size,candidate,ray) then return false end
		local floor=workspace:Raycast(point,Vector3.new(0,-16,0),ray)
		if not floor or floor.Normal.Y<.7 then return false end
		-- Prefer the same terrace. A clear horizontal sweep can still end
		-- above an isolated courtyard below the owner's starting platform.
		if center.Y-floor.Position.Y>sourceHumanoid.HipHeight+sourceRoot.Size.Y/2+1.25 then
			lower=lower or candidate
			return false
		end
		return true
	end
	local offset=escortFor(squad,slot,large,center).offset
	if not free(offset) then
		-- Never shorten a whole pack's offsets to the same wall contact.
		-- Share the search cursor across the burst, bounded per spawn.
		local right=Vector3.new(-squad.facing.Z,0,squad.facing.X)
		offset=Vector3.zero
		for pass=1,2 do
			for _=1,(if pass==1 then 12 else 32) do
				local index=if pass==1 then squad.rearIndex else squad.sideIndex
				if pass==1 then
					if index>(if large then 18 else 128) then break end
					squad.rearIndex+=1
				else
					squad.sideIndex=squad.sideIndex%(if large then 30 else 240)+1
				end
				local x,z=Formation.sideSlot(index,large,pass==1)
				local candidate=right*x-squad.facing*z
				if candidate.Magnitude<Autonomy.OwnerLeash and free(candidate) then offset=candidate; break end
			end
			if offset.Magnitude>0 then break end
		end
		if offset.Magnitude==0 and lower then offset=lower end
	end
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
		assignedTarget=nil, front=nil, slot=slot, spawnAnchor=if offset.Magnitude>0 then center else nil,
		role=Formation.role(slot,slot), cover=slot==1, breakUntil=0,
		autoTarget = nil, nextScan = 0, returning = false, lastStep = nil, nextStep = 0,
		nextHit = 0, attackDamage = attack,attackDice=attackProfile.DamageDice,attackSides=attackProfile.DamageSides,speed=speed,interval=interval,reach=Units.toStuds(form.range),form=form.form }
	Navigation.Register(model, root, humanoid)
	Fighters.GetOrCreate(model)
	return model
end

-- Rasengan is an additional spell on a clone's first valid contact.
-- Leave its charge untouched on a miss, a cancelled windup or a siege hit.
local function deliverPayload(record: Record, character: Model, target: Model, now: number,
	sourceStats: (Player) -> (number, number))
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	local destination = target:FindFirstChild("HumanoidRootPart")
	if not humanoid or not destination or not destination:IsA("BasePart") then return end
	local payload = Domain.takePayload(record.state, record.clone, now, targetId(target), true, false)
	if not payload or not Domain.claimPayload(record.state, payload) then return end
	local model = record.model
	model:SetAttribute("RasenganHeld", false)
	model:SetAttribute("RasenganVisible", false)
	local level, strength = sourceStats(record.owner)
	local raw = Formulas.clonePayloadDamage(level, strength)
	local dealt = if raw then Damage.Apply(character, humanoid, raw) else 0
	local lethal = dealt > 0 and humanoid.Health <= 0
	local variant = tostring(model:GetAttribute("RasenganVariant"))
	local function effect(kind: string)
		Service.Visual:Fire({kind=kind, source=model, position=destination.Position, variant=variant})
	end
	effect("RasenganContact")
	local round, life = record.state.round, record.state.life
	Push.Begin(model, target, now, 0.5, 0, 12, 12, 0.01, function()
		return record.state.round == round and record.state.life == life
			and (Damage.CanDamage(model, target) or (lethal and target:IsDescendantOf(workspace) and Damage.CanAct(model)))
	end, function() effect("RasenganFinish") end, function() effect("RasenganTrail") end)
end

local function beginAttack(record: Record, character: Model, target: Model, now: number, reach: number,
	sourceStats: (Player) -> (number, number)): boolean
	local model, clone, owner = record.model, record.clone, record.owner
	local kind = target:GetAttribute("EntityKind")
	local charged = clone.hasPayload and (kind == "Hero" or kind == "Minion" or kind == "Summon")
	-- HeroMotionController plays Punch1 for .28s and RasenganStrike for .5s.
	-- Both poses reach full extension after .1s. The large paw uses the hero's timing.
	local windup, duration = .1, if charged then .5 else .28
	if record.form == "Kurama" then
		local profile = Combat.Profiles.Kurama
		local _, swipe, contact = AttackRules.timing(profile, nil, profile.AttackCooldown / record.interval)
		duration, windup = swipe, contact
	end
	local roll = AttackRules.roll(record.attackDice, record.attackSides, math.random)
	local started = Strike.begin(model, target, now, windup, reach, record.attackDamage + roll, nil, {
		duration = duration,
		valid = function()
			return records[model] == record and record.state.clones[clone.id] == clone
				and workspace:GetServerTimeNow() < clone.expiresAt and owner.Parent == Players
				and owner.Character == character and Damage.CanAct(character)
		end,
		beforeHit = if charged then function(_source: Model, victim: Model, at: number): boolean
			deliverPayload(record, character, victim, at, sourceStats)
			return false -- The shared strike still applies the ordinary attack to this victim.
		end else nil,
	})
	if not started then return false end
	Navigation.Hold(model)
	record.nextHit = now + record.interval/KunaiSlow.multiplier(model,now)/(if ((model:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number)>now then .6 else 1)
	model:SetAttribute("SummonSwingAt", now)
	model:SetAttribute("SummonSwingStep", 1)
	model:SetAttribute("SummonSwingSerial", ((model:GetAttribute("SummonSwingSerial") or 0) :: number) + 1)
	if charged then model:SetAttribute("CloneRasenganStrikeAt", now) end
	return true
end

-- Spread mass casts over three 60 Hz frames. Integrate actual elapsed time
-- for each clone, including on slower servers. Expiry still runs every frame.
local stepPeriod = 1/20
function Service.Update(now: number, delta: number, sourceStats: (Player) -> (number, number))
	coordinate(now)
	table.clear(counts)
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
		local phase = (clone.id % 3) * stepPeriod / 3
		record.nextStep = (math.floor((now - phase)/stepPeriod) + 1) * stepPeriod + phase
		if model:GetAttribute("RasenganHeld") ~= clone.hasPayload then
			model:SetAttribute("RasenganHeld", clone.hasPayload); model:SetAttribute("RasenganVisible", clone.hasPayload)
		end
		local character = owner.Character
		-- Continue gravity and expiry while preserving the frontline slot through recovery.
		local grounded = Navigation.Settle(model, character or model, elapsed)
		local fighter = Fighters.Get(model)
		local controlled = fighter and (fighter.logic.mode == "Stunned" or (fighter.sleep and fighter.sleep.active))
		local ownerReady = character and Damage.CanAct(character)
		if grounded and not controlled and ownerReady and Strike.busy(model) then continue end
		local previous = record.assignedTarget
		if previous then counts[previous] -= 1 end
		record.assignedTarget = nil
		if not grounded then
			Strike.cancel(model)
			model:SetAttribute("SummonBehavior", "Landing"); Navigation.Stop(model); continue
		end
		if controlled then Strike.cancel(model); Navigation.Stop(model); continue end
		if not character or not ownerReady then
			record.autoTarget = nil; Strike.cancel(model); Navigation.Stop(model); continue
		end
		local ownerRoot = character:FindFirstChild("HumanoidRootPart")
		if not ownerRoot or not ownerRoot:IsA("BasePart") then Navigation.Stop(model); continue end
		local squad=squads[owner]
		travel(squad,ownerRoot,now)
		local large=record.form=="Kurama"
		local ownerDistance = (ownerRoot.Position - record.root.Position).Magnitude
		if ownerDistance > Autonomy.OwnerLeash then record.returning = true end
		if record.returning and ownerDistance <= Formation.regroupRadius(record.slot,large) then
			record.returning=false
			record.nextScan=0
		end
		local target=record.autoTarget
		if target and not Damage.CanDamage(model,target) then
			record.nextScan=0
			target=nil
		end
		if record.returning then
			target=nil
		elseif now>=record.nextScan then
			local pack=scan(squad,character,ownerRoot.Position,now)
			if now-squad.movedAt<.2 then
				local previousRoot=if target then target:FindFirstChild("HumanoidRootPart") else nil
				if previousRoot and previousRoot:IsA("BasePart") then
					local lead=(ownerRoot.Position-previousRoot.Position):Dot(squad.heading)
					if lead>12 then record.breakUntil=now+.8 end
				elseif now<record.breakUntil then
					record.breakUntil=now+.8
				end
			end
			local withdrawing=now<record.breakUntil
			target=Targeting.choose(model,record.root.Position,target,cloneProfile,ownerRoot.Position,counts,{
				pack=pack,role=record.role,charged=clone.hasPayload,withdrawing=withdrawing and record.cover,
				advance=if withdrawing and not record.cover then squad.heading else nil,
			})
			record.nextScan=now+Autonomy.ScanInterval
		end
		record.autoTarget=target
		if record.front~=target then record.front=nil end
		record.assignedTarget=target
		if target then counts[target]=(counts[target] or 0)+1 end
		local speed=record.speed*Oil.Movement(model,now)*(if ((model:GetAttribute("MiniRasenshurikenSlowUntil") or 0) :: number)>now then .6 else 1)
		local reserve=target and record.front~=target and (record.role=="Reserve" or record.role=="Support")
		local anchor=record.spawnAnchor
		if anchor and (target or ((anchor-ownerRoot.Position)*Vector3.new(1,0,1)).Magnitude>1.5) then record.spawnAnchor=nil end
		if not target or reserve then
			model:SetAttribute("SummonBehavior",if record.returning then "Return" elseif reserve then "Reserve" else "Follow")
			model:SetAttribute("SummonTarget","")
			if record.spawnAnchor then continue end
			Navigation.Step(model,character,character,ownerRoot,0,now,elapsed,speed,nil,escortFor(squad,record.slot,large,ownerRoot.Position))
			continue
		end
		model:SetAttribute("SummonBehavior",if target:GetAttribute("EntityKind")=="Tower" then "Siege" else "Attack")
		model:SetAttribute("SummonTarget",target.Name)
		local destination = target:FindFirstChild("HumanoidRootPart")
		if not destination or not destination:IsA("BasePart") then Navigation.Stop(model); continue end
		local distance = destination.Position - record.root.Position
        -- KCM's native range is zero (collision-edge melee). The Roblox path
        -- solver reserves a 2.5-stud contact slot, so allow that slot to strike.
		local stop = math.max(2.75,record.reach + (record.root.Size.X + destination.Size.X) / 2)
		if record.front == target and distance.Magnitude <= stop + .01 and Navigation.CanStrike(model, target) then
			if now < record.nextHit then Navigation.Hold(model); continue end
			if beginAttack(record, character, target, now, stop + .01, sourceStats) then continue end
		end
		Navigation.Step(model,character,target,destination,stop,now,elapsed,speed)
	end
end
return Service
