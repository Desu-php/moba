--!strict
local Targets = require(script.Parent.AbilityTargetService)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Players = game:GetService("Players")
local Config = require(Shared.Config.TowerConfig)
local Rules = require(Shared.Game.TowerRules)
local Structures = require(script.Parent.StructureService)
local Grid = require(script.Parent.UnitGrid)
local Defense = require(script.Parent.TowerDefense)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Damage = require(script.Parent.DamageService)
local Teams = require(script.Parent.TeamService)
local Factory = require(script.Parent.TowerFactory)
local Hitboxes = require(script.Parent.HitboxService)
local Reset = require(script.Parent.StructureReset)
type Target = {kind: string, model: Model, hp: Humanoid, root: BasePart, life: any}
export type Tower = { structure: Structures.Structure, logic: Rules.State, crystal: BasePart, range: number,
	label: TextLabel, fill: Frame, connections: { RBXScriptConnection } }
local Service = { Event = Instance.new("BindableEvent") }
local records: { [Model]: Tower } = {}
local started = false
local currentRound = 0
local arena: Folder? = nil
local visuals: { [Model]: Reset.Snapshot } = {}
function Service.GetAll(): { [Model]: Tower } return records end
local function tier(model: Model)
	return Config.Tiers[math.clamp(math.floor((model:GetAttribute("TowerTier") or 1) :: number),1,#Config.Tiers)]
end
local function attribute(model: Model, name: string, value: any)
	if model:GetAttribute(name) ~= value then model:SetAttribute(name,value) end
end
local function mode(tower: Tower, value: string)
	local model = tower.structure.model
	attribute(model, "TowerState", value)
	attribute(model, "ChargeEndsAt", if tower.logic.shot then tower.logic.contactAt else 0)
end
local function publishFocus(tower: Tower)
	local target = tower.logic.target :: Target?
	local player = if target and target.kind == "Hero" then Players:GetPlayerFromCharacter(target.model) else nil
	attribute(tower.structure.model, "TowerFocus", if player then player.UserId elseif target then 0 else nil)
end
local function health(tower: Tower)
	local record = tower.structure
	record.model:SetAttribute("CurrentHealth", record.humanoid.Health)
	record.model:SetAttribute("MaxHealth", record.humanoid.MaxHealth)
	local profile = tier(record.model)
	local blocking = Structures.BlockingTier(record.model)
	record.model:SetAttribute("ProtectedByPreviousTower",blocking~=nil)
	record.model:SetAttribute("BlockingTowerTier",blocking or 0)
	local shield=record.model:FindFirstChild("ProtectionShield")
	if shield and shield:IsA("Highlight") then shield.Enabled=blocking~=nil and record.humanoid.Health>0 end
	tower.label.Text = string.format("%s • %s\n%s · %s  |  %d–%d по герою\n%d / %d", record.teamId, record.lane, profile.Mark, profile.Name,
		profile.HeroDamage, Rules.heroDamage(profile.HeroDamage, #Config.HeroRamp.Multipliers-1),
		math.ceil(record.humanoid.Health), record.humanoid.MaxHealth)
	if blocking then
		tower.label.Text ..= "\nЩИТ · сначала вышка "..Config.Tiers[blocking].Mark
	elseif record.model:GetAttribute("WaveShield") then
		tower.label.Text ..= string.format("\n−%d%% без волны",math.round((1-Config.UnsupportedDamage)*100))
	end
	tower.fill.Size = UDim2.fromScale(math.clamp(record.humanoid.Health / record.humanoid.MaxHealth, 0, 1), 1)
end
local function refreshProtection()
	for _, tower in records do if not tower.logic.destroyed then health(tower) end end
end
local function destroy(tower: Tower)
	if not Rules.destroy(tower.logic) then return end
	local record = tower.structure
	record.model:SetAttribute("IsDestroyed", true); mode(tower, "Destroyed")
	publishFocus(tower)
	record.model:SetAttribute("WaveShield",false)
	local shield=record.model:FindFirstChild("ProtectionShield")
	if shield and shield:IsA("Highlight") then shield.Enabled=false end
	for _, item in record.model:GetDescendants() do
		if item:IsA("BasePart") and item:GetAttribute("StructureCosmetic") ~= nil then
			item.CanCollide = false; item.CanQuery = false; item.CanTouch = false
			item.Transparency = if item.Name == "Plinth" then 0 else 1
			item.Material = Enum.Material.Slate; item.Color = Color3.fromRGB(47, 50, 58)
		elseif item:IsA("PointLight") and item.Parent and item.Parent:GetAttribute("StructureCosmetic") ~= nil then item.Enabled = false end
	end
	tower.label.Text = record.teamId .. " • " .. record.lane .. "\nБАШНЯ РАЗРУШЕНА"; tower.fill.Size = UDim2.fromScale(0, 1)
	refreshProtection()
	Service.Event:Fire("Destroyed", record.model, tower.crystal.Position, tower.crystal.Position, record.teamId, record.lane, currentRound)
end
-- A lock and a projectile can refer to different lives. Keep both snapshots
-- bounded to one per tower, independent of how many enemies cross its lane.
local function available(tower: Tower, actor: Model, root: BasePart, kind: string): boolean
	if not Config.TargetPriority[kind] or Teams.IsNeutral(actor) or actor:FindFirstChildOfClass("ForceField")
		or actor:GetAttribute("RoundId") ~= currentRound or Visibility.hidden(tower.structure.model,actor)
		or not Hitboxes.IsFiniteCFrame(root.CFrame) then return false end
	if kind == "Hero" then
		local player = Players:GetPlayerFromCharacter(actor)
		if not player or player.Parent ~= Players or player:GetAttribute("Eliminated") then return false end
	end
	return Damage.CanDamage(tower.structure.model,actor)
		and Targets.Visible(tower.structure.model,actor,tower.structure.root.Position,root.Position)
end
local function valid(tower: Tower, target: Target, launched: boolean): boolean
	local actor, root = target.model, target.root
	return root.Parent == actor and target.hp.Parent == actor and target.hp.Health > 0
		and actor:GetAttribute("LifeId") == target.life and actor:GetAttribute("EntityKind") == target.kind
		and (launched or (root.Position - tower.structure.root.Position).Magnitude <= Rules.targetRange(tower.range,target.kind))
		and available(tower, actor, root, target.kind)
end
local function snapshot(model: Model, root: BasePart, kind: string): Target?
	local hp=model:FindFirstChildOfClass("Humanoid")
	if not hp or hp.Health<=0 then return nil end
	return {model=model, root=root, hp=hp, life=model:GetAttribute("LifeId"), kind=kind}
end

local function acquire(tower: Tower)
	local record, logic = tower.structure, tower.logic
	local target = logic.target :: Target?
	if target and not valid(tower,target,false) then Rules.release(logic) end
	local wave = false
	local best: Model?, body: BasePart? = nil,nil
	local rank, distance, order = math.huge, math.huge, math.huge
	local origin = record.root.Position
	Grid.near(origin, tower.range, function(actor, root, sequence)
		if (logic.target and wave) or actor == record.model then return end
		local gap = (root.Position - origin).Magnitude
		local kind = actor:GetAttribute("EntityKind") :: string?
		if not kind or not (gap <= Rules.targetRange(tower.range,kind)) then return end
		if not wave and Defense.supports(record.model,actor) then wave=true end
		if logic.target then return end
		local score = Rules.rank(kind, actor:GetAttribute("MinionType") :: string?)
		if not score or not Rules.better(score,gap,sequence,rank,distance,order) then return end
		if available(tower,actor,root,kind) then
			best,body,rank,distance,order = actor,root,score,gap,sequence
		end
	end)
	if record.model:GetAttribute("WaveShield") ~= (not wave) then
		record.model:SetAttribute("WaveShield",not wave)
		health(tower)
	end
	if best and body then
		local candidate = snapshot(best,body,tostring(best:GetAttribute("EntityKind")))
		if candidate then Rules.focus(logic,candidate,false) end
	end
	if logic.target ~= target then publishFocus(tower) end
end

local function stop(tower: Tower)
	Rules.cancel(tower.logic)
	publishFocus(tower)
	if not tower.logic.destroyed then mode(tower,"Idle") end
end
function Service.CancelAll()
	for _,tower in records do stop(tower) end
end

local function update(tower: Tower, now: number)
	local record, logic = tower.structure, tower.logic
	local model = record.model
	if Config.Range <= 0 or not Damage.CanAct(model) or not Hitboxes.IsFiniteCFrame(record.root.CFrame) then
		stop(tower)
		return
	end
	local profile = tier(model)
	-- Leaving range prevents the next shot, not a missile already in flight.
	-- Disappearing, changing lives or getting behind cover still breaks it.
	local hit = Rules.impact(logic,now) :: Target?
	if hit and valid(tower,hit,true) then
		local amount = Rules.damage(logic,hit.kind,now,profile)
		if Damage.Apply(model,hit.hp,amount,"Physical") > 0 then Rules.recordHit(logic,hit.kind,now) end
	end
	acquire(tower)
	if logic.shot then
		local launched = Rules.launch(logic,now) :: Target?
		if launched then
			mode(tower,"Attacking")
			model:SetAttribute("LastShotAt",now)
			local stacks = if launched.kind == "Hero" then Rules.stacks(logic,now) else 0
			Service.Event:Fire("Shot",model,tower.crystal.Position,launched.root.Position,record.teamId,
				record.lane,currentRound,launched.model,logic.impactAt,stacks)
		end
	elseif Rules.begin(logic,now,profile) then
		mode(tower,"Charging")
	elseif not logic.flight then
		mode(tower,"Idle")
	end
end

function Service.Update(now: number)
	local match = Teams.GetState()
	if not match or match.phase ~= "InProgress" or match.roundId ~= currentRound then Service.CancelAll(); return end
	Grid.refresh(now)
	for model,tower in records do
		if not model:IsDescendantOf(workspace) or tower.structure.humanoid.Parent ~= model or not tower.structure.root:IsDescendantOf(model) then
			Rules.destroy(tower.logic); Structures.Remove(model)
			for _,connection in tower.connections do connection:Disconnect() end
			records[model] = nil; visuals[model] = nil; refreshProtection(); continue
		end
		if tower.structure.humanoid.Health <= 0 then destroy(tower) end
		if not tower.logic.destroyed then update(tower,now) end
	end
end
local function bindHealth(tower: Tower)
	local record, epoch = tower.structure, currentRound
	table.insert(tower.connections, record.humanoid.HealthChanged:Connect(function()
		if currentRound ~= epoch or tower.structure ~= record then return end
		health(tower); if record.humanoid.Health <= 0 then destroy(tower) end
	end))
end
local function register(model: Model)
	visuals[model] = Reset.capture(model); model:SetAttribute("RoundId", currentRound)
	local record = Structures.Register(model)
	local crystal = model:FindFirstChild("Crystal"); assert(crystal and crystal:IsA("BasePart"))
	local board = Instance.new("BillboardGui"); board.Name = "TowerHealth"; board.Size = UDim2.fromOffset(230, 88)
	board.StudsOffset = Vector3.new(0, 10+tier(model).Height, 0)
	board.AlwaysOnTop = true
	board.Enabled = false
	board:SetAttribute("DisplayRange", 105)
	board:AddTag("BattlefieldLabel")
	board.Parent = record.root
	local label = Instance.new("TextLabel"); label.Size = UDim2.new(1, 0, 1, -8); label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold; label.TextSize = 14; label.TextColor3 = Color3.new(1, 1, 1); label.TextStrokeTransparency = 0.25; label.Parent = board
	local track = Instance.new("Frame"); track.Size = UDim2.new(1, 0, 0, 5); track.Position = UDim2.new(0, 0, 1, -5)
	track.BackgroundColor3 = Color3.fromRGB(25, 28, 35); track.BorderSizePixel = 0; track.Parent = board
	local fill = Instance.new("Frame"); fill.BackgroundColor3 = crystal.Color; fill.BorderSizePixel = 0; fill.Parent = track
	local tower: Tower = { structure = record, logic = Rules.new(), crystal = crystal, range = model:GetAttribute("AttackRange") :: number,
		label = label, fill = fill, connections = {} }
	records[model] = tower
	model:SetAttribute("WaveShield",true)
	model:SetAttribute("HeroAttackInterval",Config.HeroRamp.Interval)
	health(tower)
	bindHealth(tower)
end
function Service.Reset(roundId: number)
	if roundId <= currentRound then return end
	Service.CancelAll(); currentRound = roundId
	for model, tower in records do
		for _, connection in tower.connections do connection:Disconnect() end; table.clear(tower.connections)
		visuals[model].restore(); Structures.Remove(model)
		Reset.humanoid(model, Config.Health*tier(model).HealthMultiplier)
		model:SetAttribute("RoundId", roundId); model:SetAttribute("IsDestroyed", false)
		model:SetAttribute("LastShotAt", 0); model:SetAttribute("CombatDisabled", false)
		model:SetAttribute("WaveShield",true)
		tower.structure = Structures.Register(model); tower.logic = Rules.new()
		mode(tower, "Idle"); health(tower); bindHealth(tower)
	end
	local map = arena; assert(map)
	for _, model in Factory.Build(map):GetChildren() do
		if model:IsA("Model") and model:GetAttribute("ManagedTower") == true and not records[model] then register(model) end
	end
	refreshProtection()
end
local function inRange(tower: Tower, attacker: Model): Target?
	local root = attacker:FindFirstChild("HumanoidRootPart")
	local kind = tostring(attacker:GetAttribute("EntityKind"))
	if not root or not root:IsA("BasePart") or (root.Position-tower.structure.root.Position).Magnitude > Rules.targetRange(tower.range,kind) then return nil end
	if not available(tower,attacker,root,kind) then return nil end
	return snapshot(attacker,root,kind)
end

local function defend(attacker: Model, victim: Model)
	if victim:GetAttribute("EntityKind") ~= "Hero" or attacker:GetAttribute("RoundId") ~= currentRound
		or victim:GetAttribute("RoundId") ~= currentRound or Config.Range <= 0 then return end
	local team = Teams.GetId(victim)
	local owner: Model? = nil
	if attacker:GetAttribute("EntityKind") == "Summon" then
		local userId = attacker:GetAttribute("SummonOwner")
		local player = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
		if player and player.Character and Teams.GetId(player.Character) == Teams.GetId(attacker) then owner=player.Character end
	end
	-- It is the aggressor who must be under the turret. A ranged ability can
	-- strike the defender further down the lane. Real damage is required.
	for _,tower in records do
		if tower.logic.destroyed or team ~= tower.structure.teamId then continue end
		local locked = tower.logic.target :: Target?
		if locked and locked.kind == "Hero" then
			if valid(tower,locked,false) then continue end
			Rules.release(tower.logic)
			publishFocus(tower)
		end
		local nextTarget = (if owner then inRange(tower,owner) else nil) or inRange(tower,attacker)
		if nextTarget and Rules.focus(tower.logic,nextTarget,true) then
			publishFocus(tower)
			if not tower.logic.flight then mode(tower,"Idle") end
		end
	end
end

function Service.Start(map: Folder)
	if started then return end; started = true
	arena = map
	local match = Teams.GetState(); currentRound = if match then match.roundId else 1
	local container = Factory.Build(map)
	for _, model in container:GetChildren() do
		if not model:IsA("Model") or model:GetAttribute("ManagedTower") ~= true then continue end
		register(model)
	end
	refreshProtection()
	Damage.Aggression.Event:Connect(defend)
	Damage.Applied.Event:Connect(function(_attacker: Model, victim: Model, amount: number, roundId: number?)
		if amount <= 0 or roundId ~= currentRound then return end
		local killed = records[victim]
		if killed and killed.structure.humanoid.Health <= 0 then
			destroy(killed)
		end
	end)
end
return Service
