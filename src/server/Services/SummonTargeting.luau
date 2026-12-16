--!strict
local Damage = require(script.Parent.DamageService)
local Targets = require(script.Parent.AbilityTargetService)
local Structures = require(script.Parent.StructureService)
local Policy = require(game.ReplicatedStorage.Shared.Abilities.CloneAutonomyPolicy)

local Grid = require(script.Parent.UnitGrid)
local Targeting = {}
export type Profile = { read acquire: number, read pursue: number, read siege: number?, read leash: number? }
function Targeting.choose(actor: Model, point: Vector3, current: Model?, profile: Profile, ownerPoint: Vector3?, counts: {[Model]: number}?): Model?
	Grid.refresh(workspace:GetServerTimeNow())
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
	Grid.near(point,profile.acquire,function(m,root,order)
		if m~=current then consider(m,root,order) end
	end)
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
