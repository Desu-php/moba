--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Players = game:GetService("Players")
local Config = require(Shared.Config.TowerConfig)
local Rules = require(Shared.Game.TowerRules)
local Structures = require(script.Parent.StructureService)
local Fighters = require(script.Parent.FighterStateService)
local Damage = require(script.Parent.DamageService)
local Teams = require(script.Parent.TeamService)
local Factory = require(script.Parent.TowerFactory)
local Hitboxes = require(script.Parent.HitboxService)
local Reset = require(script.Parent.StructureReset)
export type Tower = { structure: Structures.Structure, logic: Rules.State, crystal: BasePart,
	label: TextLabel, fill: Frame, connections: { RBXScriptConnection } }
local Service = { Event = Instance.new("BindableEvent") }
local records: { [Model]: Tower } = {}
local ids: { [Model]: number } = setmetatable({}, { __mode = "k" })
local models: { [number]: Model } = setmetatable({}, { __mode = "v" })
local serial = 0
local started = false
local currentRound = 0
local arena: Folder? = nil
local visuals: { [Model]: Reset.Snapshot } = {}
local function idFor(model: Model): number
	if ids[model] then return ids[model] end
	serial += 1; ids[model] = serial; models[serial] = model; return serial
end
function Service.GetAll(): { [Model]: Tower } return records end
local function tier(model: Model)
	return Config.Tiers[math.clamp(math.floor((model:GetAttribute("TowerTier") or 1) :: number),1,#Config.Tiers)]
end
local function mode(tower: Tower, value: string)
	tower.structure.model:SetAttribute("TowerState", value)
	tower.structure.model:SetAttribute("ChargeEndsAt", if tower.logic.shot then tower.logic.contactAt else 0)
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
		profile.HeroDamage, Rules.heroDamage(profile.HeroDamage, Config.HeroRamp.MaxStacks),
		math.ceil(record.humanoid.Health), record.humanoid.MaxHealth)
	if blocking then tower.label.Text ..= "\nЩИТ · сначала вышка "..Config.Tiers[blocking].Mark end
	tower.fill.Size = UDim2.fromScale(math.clamp(record.humanoid.Health / record.humanoid.MaxHealth, 0, 1), 1)
end
local function refreshProtection()
	for _, tower in records do if not tower.logic.destroyed then health(tower) end end
end
local function destroy(tower: Tower)
	if not Rules.destroy(tower.logic) then return end
	local record = tower.structure
	record.model:SetAttribute("IsDestroyed", true); mode(tower, "Destroyed")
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
-- Index the few tower ranges once per tick. Each fighter visits just its own
-- cell, preserving fighter traversal order for aggro and exact distance ties.
local function nearbyFighters(): {[Tower]: {Model}}
	local cells: {[Vector3]: {Tower}} = {}
	local nearby: {[Tower]: {Model}} = {}
	local r = Config.Range
	local size = 2 * r
	for _, tower in records do
		if tower.logic.destroyed or tower.logic.shot then continue end
		local p = tower.structure.root.Position
		for x = math.floor((p.X-r)/size), math.floor((p.X+r)/size) do
			for z = math.floor((p.Z-r)/size), math.floor((p.Z+r)/size) do
				local key = Vector3.new(x, 0, z)
				local list = cells[key]
				if not list then list = {}; cells[key] = list end
				table.insert(list, tower)
			end
		end
	end
	for actor, fighter in Fighters.GetAll() do
		idFor(actor)
		local p = fighter.root.Position
		if not Hitboxes.IsFiniteCFrame(fighter.root.CFrame) then continue end
		local bucket = cells[Vector3.new(math.floor(p.X/size), 0, math.floor(p.Z/size))]
		if not bucket then continue end
		for _, tower in bucket do
			if (p - tower.structure.root.Position).Magnitude > r then continue end
			local list = nearby[tower]
			if not list then list = {}; nearby[tower] = list end
			table.insert(list, actor)
		end
	end
	return nearby
end

local function valid(tower: Tower, model: Model): boolean
	local kind = tostring(model:GetAttribute("EntityKind"))
	if not (Config.TargetPriority :: { [string]: number })[kind] or (kind == "Summon" and not Config.AllowSummons) then return false end
	if kind == "Hero" then
		local player = Players:GetPlayerFromCharacter(model)
		if not player or player.Parent ~= Players or player:GetAttribute("Eliminated") == true then return false end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end
	if not Hitboxes.IsFiniteCFrame(root.CFrame) or not Hitboxes.IsFiniteCFrame(tower.structure.root.CFrame) then return false end
	if (root.Position - tower.structure.root.Position).Magnitude > Config.Range or not Damage.CanDamage(tower.structure.model, model) then return false end
	local excluded: { Instance } = { tower.structure.model, model }
	for actor in Fighters.GetAll() do table.insert(excluded, actor) end
	local summons = workspace:FindFirstChild("HeroSummons"); if summons then table.insert(excluded, summons) end
	local ray = RaycastParams.new(); ray.FilterType = Enum.RaycastFilterType.Exclude; ray.FilterDescendantsInstances = excluded; ray.RespectCanCollide = true
	-- Use the combat center for LOS so a short solid wall cannot be bypassed by the decorative crystal's height.
	return workspace:Raycast(tower.structure.root.Position, root.Position - tower.structure.root.Position, ray) == nil
end
function Service.CancelAll()
	for _, tower in records do
		Rules.cancel(tower.logic)
		if not tower.logic.destroyed then mode(tower, "Idle") end
	end
end
function Service.Update(now: number)
	local match = Teams.GetState()
	if not match or match.phase ~= "InProgress" then Service.CancelAll(); return end
	local nearby = nearbyFighters()
	for model, tower in records do
		if not model:IsDescendantOf(workspace) or tower.structure.humanoid.Parent ~= model or not tower.structure.root:IsDescendantOf(model) then
			Rules.destroy(tower.logic); Structures.Remove(model)
			for _, connection in tower.connections do connection:Disconnect() end
			records[model] = nil; visuals[model] = nil; refreshProtection(); continue
		end
		if tower.structure.humanoid.Health <= 0 then destroy(tower) end
		if tower.logic.destroyed then continue end
		if not Damage.CanAct(model) then Rules.cancel(tower.logic); mode(tower, "Idle"); continue end
		local pending = tower.logic.shot
		if pending then
			local target = models[pending]
			local confirmed = Rules.contact(tower.logic, now, target ~= nil and valid(tower, target), true)
			if confirmed and target then
				local humanoid = target:FindFirstChildOfClass("Humanoid")
				local root = target:FindFirstChild("HumanoidRootPart")
				mode(tower, "Attacking"); model:SetAttribute("LastShotAt", now)
				if humanoid and root and root:IsA("BasePart") then
					local position = root.Position
					local kind = tostring(target:GetAttribute("EntityKind"))
					local amount = Rules.damage(tower.logic, confirmed, kind, now, tier(model), Teams.IsNeutral(target))
					if Damage.Apply(model, humanoid, amount, "Physical") > 0 then
						Rules.recordHit(tower.logic, confirmed, kind, now)
					end
					Service.Event:Fire("Shot", model, tower.crystal.Position, position, tower.structure.teamId, tower.structure.lane, currentRound)
				end
			elseif not tower.logic.shot then mode(tower, "Idle") end
			continue
		end
		local samples: { Rules.Candidate } = {}
		for _, actor in nearby[tower] or {} do
			local fighter = Fighters.Get(actor)
			if not fighter then continue end
			table.insert(samples, { id = idFor(actor), kind = tostring(actor:GetAttribute("EntityKind")),
				distance = (fighter.root.Position - tower.structure.root.Position).Magnitude, valid = valid(tower, actor) })
		end
		local target = Rules.choose(tower.logic, samples, now, Config.TargetPriority, Config.AllowSummons)
		tower.logic.target = target
		if target and Rules.begin(tower.logic, target, now, Config.Windup, Config.AttackInterval*tier(model).IntervalMultiplier) then mode(tower, "Charging")
		elseif now >= ((model:GetAttribute("LastShotAt") or 0) :: number) + Config.Visual.ProjectileDuration then mode(tower, "Idle") end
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
	board.StudsOffset = Vector3.new(0, 10+tier(model).Height, 0); board.MaxDistance = 105; board.AlwaysOnTop = true; board.Parent = record.root
	local label = Instance.new("TextLabel"); label.Size = UDim2.new(1, 0, 1, -8); label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold; label.TextSize = 14; label.TextColor3 = Color3.new(1, 1, 1); label.TextStrokeTransparency = 0.25; label.Parent = board
	local track = Instance.new("Frame"); track.Size = UDim2.new(1, 0, 0, 5); track.Position = UDim2.new(0, 0, 1, -5)
	track.BackgroundColor3 = Color3.fromRGB(25, 28, 35); track.BorderSizePixel = 0; track.Parent = board
	local fill = Instance.new("Frame"); fill.BackgroundColor3 = crystal.Color; fill.BorderSizePixel = 0; fill.Parent = track
	local tower: Tower = { structure = record, logic = Rules.new(), crystal = crystal, label = label, fill = fill, connections = {} }
	records[model] = tower; health(tower)
	bindHealth(tower)
end
function Service.Reset(roundId: number)
	if roundId <= currentRound then return end
	Service.CancelAll(); currentRound = roundId
	table.clear(ids); table.clear(models); serial = 0
	for model, tower in records do
		for _, connection in tower.connections do connection:Disconnect() end; table.clear(tower.connections)
		visuals[model].restore(); Structures.Remove(model)
		Reset.humanoid(model, Config.Health*tier(model).HealthMultiplier)
		model:SetAttribute("RoundId", roundId); model:SetAttribute("IsDestroyed", false)
		model:SetAttribute("LastShotAt", 0); model:SetAttribute("CombatDisabled", false)
		tower.structure = Structures.Register(model); tower.logic = Rules.new()
		mode(tower, "Idle"); health(tower); bindHealth(tower)
	end
	local map = arena; assert(map)
	for _, model in Factory.Build(map):GetChildren() do
		if model:IsA("Model") and model:GetAttribute("ManagedTower") == true and not records[model] then register(model) end
	end
	refreshProtection()
end
local function defend(attacker: Model, victim: Model)
	if victim:GetAttribute("EntityKind") ~= "Hero" or attacker:GetAttribute("RoundId") ~= currentRound
		or victim:GetAttribute("RoundId") ~= currentRound then return end
	local kind = tostring(attacker:GetAttribute("EntityKind"))
	if not Config.DefensePriority[kind] then return end
	local root = victim:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local team = Teams.GetId(victim)
	local now = workspace:GetServerTimeNow()
	for _, tower in records do
		if not tower.logic.destroyed and team == tower.structure.teamId
			and (root.Position - tower.structure.root.Position).Magnitude <= Config.Range
			and valid(tower, attacker) then
			Rules.aggress(tower.logic, idFor(attacker), kind, now)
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
	-- Server-validated attack starts protect immediately. Applied also covers spells.
	Damage.AttackAttempt.Event:Connect(defend)
	Damage.Applied.Event:Connect(function(attacker: Model, victim: Model, amount: number, roundId: number?)
		if amount <= 0 or roundId ~= currentRound then return end
		local killed = records[victim]
		if killed and killed.structure.humanoid.Health <= 0 then
			destroy(killed)
		end
		defend(attacker, victim)
	end)
end
return Service
