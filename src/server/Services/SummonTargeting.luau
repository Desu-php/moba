--!strict
local Damage = require(script.Parent.DamageService)
local Targets = require(script.Parent.AbilityTargetService)
local Structures = require(script.Parent.StructureService)
local Teams = require(script.Parent.TeamService)
local Policy = require(game.ReplicatedStorage.Shared.Abilities.CloneAutonomyPolicy)
local Visibility = require(game.ReplicatedStorage.Shared.Combat.EnemyVisibility)

local Grid = require(script.Parent.UnitGrid)
local Targeting = {}
export type Profile = { read acquire: number, read pursue: number, read siege: number?, read leash: number? }
type Candidate = {model: Model, root: BasePart, order: number}
export type Pack = {units: {Candidate}, towers: {Candidate}, focus: Model?, threat: Model?}
export type Tactics = {pack: Pack, role: string, charged: boolean, withdrawing: boolean, advance: Vector3?}
-- One broad phase per owner. Every clone still validates range, visibility,
-- hostility and dimension from its own position before committing.
function Targeting.scan(owner: Model, center: Vector3, radius: number, now: number): Pack
	Grid.refresh(now)
	local pack: Pack = {units={}, towers={}, focus=nil, threat=nil}
	Grid.near(center,radius,function(model,root,order)
		local kind = model:GetAttribute("EntityKind")
		if (kind=="Hero" or kind=="Minion" or kind=="Summon") and (center-root.Position).Magnitude <= radius
			and Teams.IsEnemy(owner,model) then
			table.insert(pack.units,{model=model,root=root,order=order})
		end
	end)
	for model,tower in Structures.GetAll() do
		if tower.kind=="Tower" and Structures.Alive(tower) and (center-tower.root.Position).Magnitude<=radius then
			table.insert(pack.towers,{model=model,root=tower.root,order=#pack.towers+1})
		end
	end
	return pack
end

local function priority(t: Tactics, model: Model, kind: string, ownerDistance: number, occupied: number): number?
	local hero = kind=="Hero"
	local danger = hero and (model==t.pack.threat or ownerDistance<=14)
	if t.withdrawing and not danger then return nil end
	if t.role=="Guard" and not danger then return nil end
	if t.role=="Support" and not t.charged and occupied>=8 then return 420 end
	if hero then
		-- Guards reverse the two priorities. Equal tiers let crowding and
		-- iteration order pull them away from the owner's attacker.
		if t.role=="Guard" and model==t.pack.threat then return 0 end
		if model==t.pack.focus then return if t.role=="Guard" then 80 else 0 end
		if model==t.pack.threat then return 80 end
		return 160
	end
	return if kind=="Summon" then 240 else 320
end

-- Damage eligibility alone allows ground hits in ash and during clone concealment.
-- Never use that permission to acquire or keep following an invisible unit.
function Targeting.canTrack(actor: Model, target: Model): boolean
	return not target:FindFirstChildOfClass("ForceField") and Damage.CanDamage(actor,target)
		and not Visibility.hidden(actor,target)
end

function Targeting.choose(actor: Model, point: Vector3, current: Model?, profile: Profile, ownerPoint: Vector3?, counts: {[Model]: number}?, tactics: Tactics?): Model?
	if not tactics then Grid.refresh(workspace:GetServerTimeNow()) end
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
		-- A convoy passing through the valley must not wake a camp. Once a
		-- player engages it, clones can join the fight through normal targeting.
		if kind=="Minion" and model:GetAttribute("RequiresProvocation") and model:GetAttribute("AIState")~="Chasing" then return end
		local score = distance + (if counts then (counts[model] or 0) * Policy.CrowdCost else 0)
			- (if kind == "Hero" then 5 else 0) - (if model == current then Policy.SwitchMargin else 0)
		if tactics and ownerPoint then
			local advance=tactics.advance
			if advance and (root.Position-ownerPoint):Dot(advance)<0 then return end
			local occupied = if counts then counts[model] or 0 else 0
			local tier = priority(tactics,model,kind,(root.Position-ownerPoint).Magnitude,occupied)
			if not tier then return end
			score = tier + distance + math.min(occupied,8)*2 - (if model==current then Policy.SwitchMargin else 0)
		end
		if score > bestScore or (score == bestScore and order >= bestOrder) then return end
		if not Targeting.canTrack(actor,model) then return end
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
	if tactics then
		for _,unit in tactics.pack.units do
			if unit.model~=current and unit.root.Parent then consider(unit.model,unit.root,unit.order) end
		end
	else
		Grid.near(point,profile.acquire,function(m,root,order)
			if m~=current then consider(m,root,order) end
		end)
	end
	if tactics then
		if best or not profile.siege or tactics.withdrawing or tactics.role=="Guard" then return best end
		for _,tower in tactics.pack.towers do
			if tactics.advance and ownerPoint and (tower.root.Position-ownerPoint):Dot(tactics.advance)<0 then continue end
			local distance = (tower.root.Position-point).Magnitude
			local score = distance - (if tower.model==current then Policy.SwitchMargin else 0)
			if tower.root.Parent and distance<=profile.siege and score<bestScore
				and (not ownerPoint or not profile.leash or (tower.root.Position-ownerPoint).Magnitude<=profile.leash)
				and Damage.CanDamage(actor,tower.model) and Targets.Visible(actor,tower.model,point,tower.root.Position) then
				best,bestScore=tower.model,score
			end
		end
		return best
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
