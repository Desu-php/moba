--!strict
local Damage = require(script.Parent.DamageService)
local Targets = require(script.Parent.AbilityTargetService)
local Structures = require(script.Parent.StructureService)
local Policy = require(game.ReplicatedStorage.Shared.Abilities.CloneAutonomyPolicy)

-- One spatial snapshot for every pack. A search never iterates scenery or rig limbs.
local cellSize = 32
local humanoids: {[Humanoid]: number} = {}
local cells: {[Vector3]: {Humanoid}} = {}
local serial, refreshAt = 0, 0
local started = false
local function track(item: Instance)
	if item:IsA("Humanoid") and not humanoids[item] then
		serial += 1
		humanoids[item] = serial
	end
end
local function cell(point: Vector3): Vector3
	return Vector3.new(math.floor(point.X / cellSize), 0, math.floor(point.Z / cellSize))
end
local function refresh(now: number)
	if not started then
		started = true
		workspace.DescendantAdded:Connect(track)
		workspace.DescendantRemoving:Connect(function(item)
			if item:IsA("Humanoid") then humanoids[item] = nil end
		end)
		for _, item in workspace:GetDescendants() do track(item) end
	end
	if now < refreshAt then return end
	refreshAt = now + .15
	table.clear(cells)
	for hp in humanoids do
		local root = hp.RootPart or (hp.Parent and hp.Parent:FindFirstChild("HumanoidRootPart"))
		if hp.Health > 0 and root and root:IsA("BasePart") then
			local key = cell(root.Position)
			local bucket = cells[key]
			if not bucket then bucket = {}; cells[key] = bucket end
			table.insert(bucket, hp)
		end
	end
end

local Targeting = {}
export type Profile = { read acquire: number, read pursue: number, read siege: number?, read leash: number? }
function Targeting.choose(actor: Model, point: Vector3, current: Model?, profile: Profile, ownerPoint: Vector3?, counts: {[Model]: number}?): Model?
	refresh(workspace:GetServerTimeNow())
	local best: Model? = nil
	local bestScore, bestOrder = math.huge, math.huge
	local occluded: Model? = nil
	local occludedScore, occludedOrder = math.huge, math.huge
	local function consider(model: Model, root: BasePart, order: number)
		local distance = (root.Position - point).Magnitude
		local limit = if model == current then profile.pursue else profile.acquire
		if distance > limit or (ownerPoint and profile.leash and (root.Position - ownerPoint).Magnitude > profile.leash) then return end
		local kind = model:GetAttribute("EntityKind")
		if kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon" then return end
		local score = distance + (if counts then (counts[model] or 0) * Policy.CrowdCost else 0)
			- (if kind == "Hero" then 5 else 0) - (if model == current then Policy.SwitchMargin else 0)
		if score > bestScore or (score == bestScore and order >= bestOrder) then return end
		if model:FindFirstChildOfClass("ForceField") or not Damage.CanDamage(actor, model) then return end
		if Targets.Visible(actor, model, point, root.Position) then
			best, bestScore, bestOrder = model, score, order
		elseif score < occludedScore or (score == occludedScore and order < occludedOrder) then
			occluded, occludedScore, occludedOrder = model, score, order
		end
	end
	if current and current.Parent then
		local root = current:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then consider(current, root, 0) end
	end
	local span = Vector3.new(profile.acquire, 0, profile.acquire)
	local low, high = cell(point - span), cell(point + span)
	for x = low.X, high.X do
		for z = low.Z, high.Z do
			local bucket = cells[Vector3.new(x, 0, z)]
			if not bucket then continue end
			for _, hp in bucket do
				local model = hp.Parent
				if not model or not model:IsA("Model") or model == current or hp.Health <= 0 then continue end
				local root = model:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then consider(model, root, humanoids[hp] or math.huge) end
			end
		end
	end
	if best or occluded or not profile.siege then return best or occluded end
	for model, tower in Structures.GetAll() do
		if tower.kind ~= "Tower" or not Structures.Alive(tower) then continue end
		local distance = (tower.root.Position - point).Magnitude
		if distance > profile.siege or (ownerPoint and profile.leash and (tower.root.Position - ownerPoint).Magnitude > profile.leash) then continue end
		local score = distance - (if model == current then Policy.SwitchMargin else 0)
		if score < bestScore and Damage.CanDamage(actor, model) then best, bestScore = model, score end
	end
	return best
end
return Targeting
