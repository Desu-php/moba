--!strict
local Fighters = require(script.Parent.FighterStateService)
local Damage = require(script.Parent.DamageService)
local Hitboxes = require(script.Parent.HitboxService)
local Structures = require(script.Parent.StructureService)
local StructureRules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Game.StructureRules)
type Candidate = { humanoid: Humanoid, distance: number }
local Targets = {}
local Grid = require(script.Parent.UnitGrid)
local revision = -1
local summons: Instance? = nil
local excluded: {Instance} = {}
local ray, special = RaycastParams.new(),RaycastParams.new()
ray.RespectCanCollide, special.RespectCanCollide = true,true
function Targets.Visible(attacker: Model, target: Model, origin: Vector3, destination: Vector3): boolean
	local folder = workspace:FindFirstChild("HeroSummons")
	if revision~=Fighters.IndexRevision or summons~=folder then
		summons,revision = folder,Fighters.IndexRevision
		table.clear(excluded)
		for m in Fighters.GetAll() do table.insert(excluded,m) end
		if folder then table.insert(excluded,folder) end
		ray.ExcludeInstances = excluded
	end
	local params = ray
	if not Fighters.Get(attacker) or not Fighters.Get(target) then
		table.insert(excluded,attacker)
		table.insert(excluded,target)
		special.ExcludeInstances = excluded
		table.remove(excluded)
		table.remove(excluded)
		params = special
	end
	return workspace:Raycast(origin,destination-origin,params)==nil
end
function Targets.InCone(attacker: Model, origin: CFrame, range: number, forwardDot: number, includeStructures: boolean, maximum: number): { Humanoid }
	if not Hitboxes.IsFiniteCFrame(origin) then return {} end
	local candidates: { Candidate } = {}
	local seen: { [Humanoid]: boolean } = {}
	local function consider(model: Model, humanoid: Humanoid, root: BasePart)
		local kind = model:GetAttribute("EntityKind")
		if kind ~= "Hero" and kind ~= "Minion" and model:GetAttribute("NativeNarutoClone") ~= true
			and model:GetAttribute("NativeGamakichi")~=true and model:GetAttribute("NativeMeditationClone")~=true and not (includeStructures and StructureRules.isStructure(kind)) then return end
		if not Damage.CanDamage(attacker, model) or not Hitboxes.IsFiniteCFrame(root.CFrame) then return end
		local delta = root.Position - origin.Position
		if delta.Magnitude > range or seen[humanoid] then return end
		if delta.Magnitude > 0.001 and origin.LookVector:Dot(delta.Unit) < forwardDot then return end
		if not Targets.Visible(attacker, model, origin.Position, root.Position) then return end
		seen[humanoid] = true; table.insert(candidates, { humanoid = humanoid, distance = delta.Magnitude })
	end
	Grid.refresh(workspace:GetServerTimeNow())
	Grid.near(origin.Position,range,function(model,root)
		local fighter=Fighters.Get(model)
		if fighter then consider(model,fighter.humanoid,root) end
	end)
	if includeStructures then
		for model, record in Structures.GetAll() do consider(model, record.humanoid, record.root) end
	end
	table.sort(candidates, function(a: Candidate, b: Candidate) return a.distance < b.distance end)
	local result: { Humanoid } = {}
	for index = 1, math.min(maximum, #candidates) do table.insert(result, candidates[index].humanoid) end
	return result
end
function Targets.Nearest(attacker: Model, origin: CFrame, range: number, forwardDot: number, includeStructures: boolean): Humanoid?
	return Targets.InCone(attacker, origin, range, forwardDot, includeStructures, 1)[1]
end
return Targets
