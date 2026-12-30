--!strict
local Targets = require(script.Parent.AbilityTargetService)
local CombatMetrics = require(script.Parent.CombatMetrics)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Players = game:GetService("Players")
local Config = require(Shared.Config.TowerConfig)
local teamNames: {[string]:string} = {}
for _,team in require(Shared.Config.GameModeConfig).Teams do teamNames[team.Id] = team.DisplayName end
local Life = require(script.Parent.CombatLifeService)
local Fighters = require(script.Parent.FighterStateService)
local NpcStrike = require(script.Parent.NpcStrike)
local Orders = require(Shared.Combat.MeleeOrders)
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
type Flight = {target: Target, position: Vector3, at: number, updated: number, damage: number}
export type Tower = { flights: {Flight}, structure: Structures.Structure, logic: Rules.State, crystal: BasePart, range: number,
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
	local caption = string.format("%s\n%s · %s  |  %d–%d урона\n%d / %d", teamNames[record.teamId] or record.teamId, profile.Mark, profile.Name,
		profile.Damage-Config.DamageSpread, profile.Damage+Config.DamageSpread,
		math.ceil(record.humanoid.Health), record.humanoid.MaxHealth)
	if blocking then
		caption ..= "\nЩИТ · сначала вышка "..Config.Tiers[blocking].Mark
	elseif record.model:GetAttribute("WaveShield") then
		caption ..= string.format("\n−%d%% без волны",math.round((1-Config.UnsupportedDamage)*100))
	end
	tower.label:SetAttribute("Caption",caption)
	tower.fill.Size = UDim2.fromScale(math.clamp(record.humanoid.Health / record.humanoid.MaxHealth, 0, 1), 1)
end
local function refreshProtection()
	for _, tower in records do if not tower.logic.destroyed then health(tower) end end
end
local function destroy(tower: Tower)
	if not Rules.destroy(tower.logic) then return end
	CombatMetrics.objective(currentRound, "Tower", workspace:GetServerTimeNow())
	table.clear(tower.flights)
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
	tower.label:SetAttribute("Caption",(teamNames[record.teamId] or record.teamId) .. "\nБАШНЯ РАЗРУШЕНА"); tower.fill.Size = UDim2.fromScale(0, 1)
	refreshProtection()
	Service.Event:Fire("Destroyed", record.model, tower.crystal.Position, tower.crystal.Position, record.teamId, record.lane, currentRound)
end
local function distance(a: Vector3,b: Vector3): number
	return ((a-b)*Vector3.new(1,0,1)).Magnitude
end

local function available(tower: Tower, actor: Model, root: BasePart, kind: string): boolean
	if not Config.Targets[kind] or Teams.IsNeutral(actor) or actor:FindFirstChildOfClass("ForceField")
		or actor:GetAttribute("RoundId") ~= currentRound or Visibility.hidden(tower.structure.model,actor)
		or not Hitboxes.IsFiniteCFrame(root.CFrame) then return false end
	if kind == "Hero" and not actor:GetAttribute("TrainingBotId") then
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
		and (launched or distance(root.Position,tower.structure.root.Position) <= tower.range)
		and available(tower, actor, root, target.kind)
end
local function snapshot(model: Model, root: BasePart, kind: string): Target?
	local hp=model:FindFirstChildOfClass("Humanoid")
	if not hp or hp.Health<=0 then return nil end
	if kind == "Minion" then Life.Register(model) end
	return {model=model, root=root, hp=hp, life=model:GetAttribute("LifeId"), kind=kind}
end

local function threat(actor: Model, kind: string, record: Structures.Structure): number?
	local victim: Model? = nil
	if kind == "Hero" then
		local fighter = Fighters.Get(actor)
		if fighter and fighter.logic.active then victim = fighter.swingTarget end
	else
		victim = NpcStrike.target(actor)
	end
	return Rules.rank(kind,victim == record.model,victim ~= nil and Teams.GetId(victim) == record.teamId)
end

local function acquire(tower: Tower, redirectAt: number?)
	local record, logic = tower.structure, tower.logic
	local target = logic.target :: Target?
	if target and not valid(tower,target,false) then Rules.release(logic) end
	local original = if redirectAt and target then distance(target.root.Position,record.root.Position) else math.huge
	local wave = false
	local best: Model?, body: BasePart? = nil,nil
	local rank, bestGap, order = math.huge, math.huge, math.huge
	local origin = record.root.Position
	Grid.near(origin, tower.range, function(actor, root, sequence)
		if (logic.target and not redirectAt and wave) or actor == record.model then return end
		local gap = distance(root.Position,origin)
		local kind = actor:GetAttribute("EntityKind") :: string?
		if not kind or not Config.Targets[kind] or not (gap <= tower.range) then return end
		if not wave and (root.Position-origin).Magnitude <= Config.Range and Defense.supports(record.model,actor) then wave=true end
		if (logic.target and not redirectAt) or gap >= original then return end
		local score = threat(actor,kind,record)
		if not score or not Rules.better(score,gap,sequence,rank,bestGap,order) then return end
		if available(tower,actor,root,kind) then
			best,body,rank,bestGap,order = actor,root,score,gap,sequence
		end
	end)
	if record.model:GetAttribute("WaveShield") ~= (not wave) then
		record.model:SetAttribute("WaveShield",not wave)
		health(tower)
	end
	if best and body then
		local candidate = snapshot(best,body,tostring(best:GetAttribute("EntityKind")))
		if candidate then
			if redirectAt and logic.target then
				Rules.redirect(logic,candidate,redirectAt,bestGap,original)
			else
				Rules.focus(logic,candidate,false)
			end
		end
	end
	if logic.target ~= target then publishFocus(tower) end
end

local function stop(tower: Tower)
	Rules.cancel(tower.logic)
	table.clear(tower.flights)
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
	local speed = tower.range*Config.SpeedRatio
	for i=#tower.flights,1,-1 do
		local flight = tower.flights[i]
		local hit = flight.target
		local landed = false
		if now-flight.at < Config.MaxFlight and valid(tower,hit,true) then
			local position, reached = Rules.step(flight.position,hit.root.Position,speed,now-flight.updated)
			flight.position, flight.updated = position,now
			if not reached then continue end
			-- Retire before damage callbacks can change the match.
			landed = true
		end
		table.remove(tower.flights,i)
		local dealt = landed and Damage.Apply(model,hit.hp,flight.damage,"Attack") > 0
		Service.Event:Fire(if dealt then "Impact" else "Miss",model,tower.crystal.Position,flight.position,
			record.teamId,record.lane,currentRound,hit.model,flight.at)
	end

	acquire(tower,nil)
	if logic.shot then
		local launched = Rules.launch(logic,now) :: Target?
		if launched then
			mode(tower,"Attacking")
			model:SetAttribute("LastShotAt",now)
			local origin = tower.crystal.Position
			local amount = tier(model).Damage + math.random(-Config.DamageSpread,Config.DamageSpread)
			table.insert(tower.flights,{target=launched,position=origin,at=now,updated=now,damage=amount})
			Service.Event:Fire("Shot",model,origin,launched.root.Position,record.teamId,
				record.lane,currentRound,launched.model,now,speed)
		end
	elseif Rules.begin(logic,now) then
		mode(tower,"Charging")
	else
		mode(tower,if #tower.flights > 0 then "Attacking" else "Idle")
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
	label.Font = Enum.Font.GothamBold; label.TextSize = 14; label.TextColor3 = Color3.new(1, 1, 1); label.TextStrokeTransparency = 0.25; label.Text = ""; label:AddTag("LocalizedSign"); label.Parent = board
	local track = Instance.new("Frame"); track.Size = UDim2.new(1, 0, 0, 5); track.Position = UDim2.new(0, 0, 1, -5)
	track.BackgroundColor3 = Color3.fromRGB(25, 28, 35); track.BorderSizePixel = 0; track.Parent = board
	local fill = Instance.new("Frame"); fill.BackgroundColor3 = crystal.Color; fill.BorderSizePixel = 0; fill.Parent = track
	local tower: Tower = { flights = {}, structure = record, logic = Rules.new(), crystal = crystal, range = model:GetAttribute("AttackRange") :: number,
		label = label, fill = fill, connections = {} }
	records[model] = tower
	model:SetAttribute("WaveShield",true)
	health(tower)
	bindHealth(tower)
end
function Service.Suspend()
	Service.CancelAll()
	for model, tower in records do
		for _, connection in tower.connections do connection:Disconnect() end; table.clear(tower.connections)
		Structures.Remove(model)
		Grid.remove(model)
	end
end
function Service.Reset(roundId: number)
	if roundId <= currentRound then return end
	Service.Suspend(); currentRound = roundId
	for model, tower in records do
		visuals[model].restore()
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
local function heroLike(actor: Model): boolean
	return actor:GetAttribute("EntityKind") == "Hero" or actor:GetAttribute("HeroClone") == true
		or actor:GetAttribute("NativeNarutoClone") == true or actor:GetAttribute("NativeMeditationClone") == true
end

-- Only primary basic attack orders and committed swings can interrupt a lock.
-- Resolve a clone as the actual attacker, never transfer its aggro to its owner.
function Service.Defend(attacker: Model, victim: Model)
	if not heroLike(attacker) or not heroLike(victim) or not Teams.IsEnemy(attacker,victim)
		or attacker:GetAttribute("RoundId") ~= currentRound or victim:GetAttribute("RoundId") ~= currentRound then return end
	local root = attacker:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local team = Teams.GetId(victim)
	local kind = tostring(attacker:GetAttribute("EntityKind"))
	for _,tower in records do
		if tower.logic.destroyed or team ~= tower.structure.teamId
			or not Rules.protects(distance(root.Position,tower.structure.root.Position),tower.range) then continue end
		local locked = tower.logic.target :: Target?
		if locked and locked.model == attacker and valid(tower,locked,false) then continue end
		if not available(tower,attacker,root,kind) then continue end
		local target = snapshot(attacker,root,kind)
		if target and Rules.focus(tower.logic,target,true) then
			publishFocus(tower)
		end
	end
end

-- A player may request an attack order, never choose which unit tanks the next shot.
local nextOrder: {[Player]: number} = setmetatable({}, {__mode="k"}) :: any
function Service.Order(player: Player, target: unknown)
	local now = workspace:GetServerTimeNow()
	if now < (nextOrder[player] or 0) then return end
	nextOrder[player] = now+.1
	local actor = player.Character
	if not actor or typeof(target) ~= "Instance" then return end
	local victim = target :: Instance
	if not victim:IsA("Model") or victim == actor
		or not Config.Targets[tostring(victim:GetAttribute("EntityKind"))] or not Damage.CanAct(actor)
		or actor:GetAttribute("CombatState") == "Stunned" or ((actor:GetAttribute("SleepUntil") or 0) :: number)>now
		or not Damage.CanUseBasicAttack(actor) or not Damage.CanAct(victim) or Teams.IsNeutral(victim)
		or actor:GetAttribute("ObitoRealm") ~= victim:GetAttribute("ObitoRealm") then return end
	local root, body = actor:FindFirstChild("HumanoidRootPart"), victim:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not body or not body:IsA("BasePart")
		or (body.Position-root.Position).Magnitude > Orders.LockRadius then return end
	if Teams.IsEnemy(actor,victim) then
		if Damage.CanDamage(actor,victim) and Targets.Visible(actor,victim,root.Position,body.Position) then
			Service.Defend(actor,victim)
		end
		return
	end
	if Teams.GetId(actor) ~= Teams.GetId(victim) or not Targets.Visible(actor,victim,root.Position,body.Position) then return end
	for _,tower in records do
		local locked = tower.logic.target :: Target?
		if locked and locked.model == actor and now >= tower.logic.deaggroAt and valid(tower,locked,false) then
			Grid.refresh(now)
			acquire(tower,now)
		end
	end
end

function Service.Start(map: Folder)
	local match = Teams.GetState()
	if started then
		if match then Service.Reset(match.roundId) end
		return
	end
	started = true
	arena = map
	currentRound = if match then match.roundId else 1
	local container = Factory.Build(map)
	for _, model in container:GetChildren() do
		if not model:IsA("Model") or model:GetAttribute("ManagedTower") ~= true then continue end
		register(model)
	end
	refreshProtection()
	NpcStrike.observeSummons(Service.Defend)
	Damage.Applied.Event:Connect(function(_attacker: Model, victim: Model, amount: number, roundId: number?)
		if amount <= 0 or roundId ~= currentRound then return end
		local killed = records[victim]
		if killed and killed.structure.humanoid.Health <= 0 then
			destroy(killed)
		end
	end)
end
return Service
