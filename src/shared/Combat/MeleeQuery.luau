--!strict

local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.CombatConfig)

local Rules = require(script.Parent.BasicAttackRules)
local AodaContact = require(script.Parent.AodaMeleeContact)
local MeleeQuery = {}

local function bodyRadius(character: Model): number
	local radius = character:GetAttribute("CombatBodyRadius")
	return if typeof(radius) == "number" and radius == radius and radius > 0 and radius < math.huge then radius else 0
end

function MeleeQuery.IsFiniteCFrame(frame: CFrame): boolean
	for _, value in { frame:GetComponents() } do
		if value ~= value or math.abs(value) == math.huge then
			return false
		end
	end
	return true
end

local function findHumanoid(part: BasePart): Humanoid?
	if (part:GetAttribute("HeroCosmetic") == true and not part:GetAttribute("WoodDragonHurtbox")) or part:GetAttribute("StructureCosmetic") == true then return nil end
	-- Accessories and held weapons must not extend the victim's hurtbox.
	if part:FindFirstAncestorWhichIsA("Accessory") or part:FindFirstAncestorWhichIsA("Tool") then
		return nil
	end
	local ancestor: Instance? = part.Parent
	while ancestor and ancestor ~= Workspace do
		if ancestor:IsA("Model") then
			local humanoid = ancestor:FindFirstChildOfClass("Humanoid")
			if humanoid then
				return humanoid
			end
		end
		ancestor = ancestor.Parent
	end
	return nil
end

local function physicalBounds(origin: CFrame, profile: Config.AttackProfile): (CFrame, Vector3)
	local dimensions, offset = profile.HitboxSize, profile.HitboxOffset
	return origin * CFrame.new(offset.X, offset.Y, offset.Z), Vector3.new(dimensions.X, dimensions.Y, dimensions.Z)
end

function MeleeQuery.Bounds(origin: CFrame, profile: Config.AttackProfile): (CFrame, Vector3)
	-- Broad phase must include a thin body centred exactly on the arc.
	-- Root distance and sector below, not limb size, determine the hit.
	local reach = profile.MaxTargetDistance
	if profile.MeleeStyle ~= "" and reach <= 6 then
		return origin * CFrame.new(0, 0, -reach/2), Vector3.new(profile.HitboxSize.X, profile.HitboxSize.Y, reach)
	end
	return physicalBounds(origin, profile)
end

local function score(origin: CFrame, model: Model, position: Vector3, preferred: Model?, reach: number): number
	local point = origin:PointToObjectSpace(position)
	return Rules.aimScore(point.X, -point.Z, model:GetAttribute("EntityKind") == "Hero", model == preferred, reach)
end

function MeleeQuery.GetTargets(attacker: Model, root: BasePart, profile: Config.AttackProfile, eligible: (Model) -> boolean, guarded: (Model, Model, number) -> boolean, originOverride: CFrame?, acquire: boolean?, preferred: Model?, cursor: Model?, locked: Model?): ({ Humanoid }, CFrame, Vector3, {[Humanoid]: Vector3})
	local origin = originOverride or root.CFrame
	local box, size = MeleeQuery.Bounds(origin, profile)
	if not MeleeQuery.IsFiniteCFrame(origin) then
		return {}, box, size, {}
	end
	local standard = profile.MeleeStyle ~= "" and profile.MaxTargetDistance <= 6
	if acquire then
		local reach = Rules.assistReach(profile.MaxTargetDistance)
		box = origin * CFrame.new(0, 0, -reach/2)
		local width = if standard then 2 * reach * math.sin(math.rad(Rules.TrackingAngle)) else reach + 2
		size = Vector3.new(width, size.Y, reach)
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { attacker }
	overlap.MaxParts = 0

	-- Orientation and position are sampled at the authoritative impact time.
	local parts = Workspace:GetPartBoundsInBox(box, size, overlap)
	local targets: { Humanoid } = {}
	local seen: { [Humanoid]: boolean } = {}
	local checked: {[Humanoid]: boolean} = {}
	local contacts: {[Humanoid]: Vector3} = {}
	local distances: {[Humanoid]: number} = {}

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	-- Other fighters in the same swing must not occlude a multi-target hit.
	local occlusionFilter: { Instance } = { attacker }
	local filtered: { [Instance]: boolean } = { [attacker] = true }
	-- Keep other bodies transparent to the sight ray, but only test contact
	-- on the committed unit. Cache the hierarchy walk once per physical part.
	local owners: {[number]: Humanoid} = {}
	for index, part in parts do
		local humanoid = findHumanoid(part)
		local model = if humanoid then humanoid.Parent else nil
		if humanoid and (not locked or model == locked) then owners[index] = humanoid end
		if model and not filtered[model] then
			filtered[model] = true
			table.insert(occlusionFilter, model)
		end
	end
	rayParams.FilterDescendantsInstances = occlusionFilter
	rayParams.RespectCanCollide = true

	for index, humanoid in owners do
		local part = parts[index]
		local segment = part:GetAttribute("WoodDragonHurtbox") == true
		-- Ordinary limbs share the same root. Check rejected candidates just
		-- once per scan too, but sample each independent dragon segment.
		if checked[humanoid] and not segment then
			continue
		end
		checked[humanoid] = true
		local character = humanoid.Parent
		if not character or not character:IsA("Model") or character == attacker or humanoid.Health <= 0 then
			continue
		end
		if character:GetAttribute("NativeAoda") or (character:HasTag("MadaraWoodDragon") and not segment) then continue end -- The navigation root is independent of the posed body.
		if not eligible(character)
			or character:FindFirstChildOfClass("ForceField") then continue end
		local targetRoot = character:FindFirstChild("HumanoidRootPart")
		if not targetRoot or not targetRoot:IsA("BasePart") or not MeleeQuery.IsFiniteCFrame(targetRoot.CFrame) then
			continue
		end
		local contact = targetRoot.Position
		if segment then
			local half = part.Size * .5
			local probe = part.CFrame:PointToObjectSpace(box.Position)
			contact = part.CFrame:PointToWorldSpace(probe:Max(-half):Min(half))
		end
		local delta = contact - origin.Position
		-- The overlap already touched a real hurtbox. A giant's root must not reject a hit on its flank.
		local radius = bodyRadius(character)
		local kind = character:GetAttribute("EntityKind")
		local physical = radius > 0 or kind == "Tower" or kind == "Base"
			or (attacker:GetAttribute("TeamId") ~= nil and character:GetAttribute("TeamId") == attacker:GetAttribute("TeamId"))
		if acquire then
			if physical then continue end
			local point = origin:PointToObjectSpace(contact)
			if not Rules.inAssistCone(point.X, -point.Z, point.Y, profile.MaxTargetDistance) then continue end
		elseif standard and not physical and not segment then
			local point = origin:PointToObjectSpace(contact)
			if not Rules.inStrikeCone(point.X, -point.Z, point.Y, profile.MaxTargetDistance) then continue end
		elseif delta.Magnitude > profile.MaxTargetDistance + radius then continue end
		if delta.Magnitude > Config.PositionEpsilon and origin.LookVector:Dot(delta) < delta.Magnitude * profile.MinimumForwardDot - radius then continue end
		-- A nearby limb alone must not let an attack pass through a solid wall.
		local distance = math.max(0, delta.Magnitude - radius)
		if distances[humanoid] and distances[humanoid] <= distance then continue end
		local obstruction = if delta.Magnitude > Config.PositionEpsilon then Workspace:Raycast(origin.Position, delta, rayParams) else nil
		if not obstruction or obstruction.Instance:IsDescendantOf(character) then
			distances[humanoid] = distance
			if segment then contacts[humanoid] = contact end
			if not seen[humanoid] then
				seen[humanoid] = true
				table.insert(targets, humanoid)
			end
		end
	end
	local summons = Workspace:FindFirstChild("HeroSummons")
	if summons and not acquire and (not locked or locked:GetAttribute("NativeAoda")) then
		local now = Workspace:GetServerTimeNow()
		local contactBox, contactSize = physicalBounds(origin, profile)
		for _, snake in if locked then {locked} else summons:GetChildren() do
			if snake.Parent ~= summons then continue end
			if not snake:IsA("Model") or not snake:GetAttribute("NativeAoda") then continue end
			if snake:FindFirstChildOfClass("ForceField") then continue end
			if not eligible(snake) then continue end
			local hp = snake:FindFirstChildOfClass("Humanoid")
			if not hp then continue end
			local point, distance = AodaContact.find(snake, origin, contactBox, contactSize, profile, rayParams, now)
			if not point then continue end
			-- A coil around a reachable ally must not absorb a single-target swing meant for that ally.
			local guardsTarget = false
			if profile.MaxTargets == 1 then
				for _, other in targets do
					if guarded(other.Parent :: Model, snake, now) then guardsTarget = true; break end
				end
			end
			if not guardsTarget then
				contacts[hp], distances[hp] = point, distance
				table.insert(targets, hp)
			end
		end
	end
	if #targets < 2 then return targets, box, size, contacts end
	local scores: {[Humanoid]: number} = {}
	-- Sleeping allies retain the existing nearest-contact interaction.
	local directed = profile.ContactWindow > 0
	for _, humanoid in targets do
		local model = humanoid.Parent :: Model
		if model:GetAttribute("TeamId") ~= nil and model:GetAttribute("TeamId") == attacker:GetAttribute("TeamId") then
			directed = false
			cursor = nil
			break
		end
	end
	if directed then
		for _, humanoid in targets do
			local model = humanoid.Parent :: Model
			local rootPart = model:FindFirstChild("HumanoidRootPart") :: BasePart
			local position = contacts[humanoid] or rootPart.Position
			scores[humanoid] = score(origin, model, position, preferred, profile.MaxTargetDistance)
		end
	end
	table.sort(targets, function(a, b)
		-- Hover wins only after the server's geometry, sight and eligibility checks.
		if cursor and (a.Parent == cursor) ~= (b.Parent == cursor) then return a.Parent == cursor end
		if directed and scores[a] ~= scores[b] then return scores[a] < scores[b] end
		return distances[a] < distances[b]
	end)
 while #targets > profile.MaxTargets do table.remove(targets) end
 return targets, box, size, contacts
end

-- Physical contact stays available for structures, giant bodies and the ally-wake interaction.
function MeleeQuery.Acquire(attacker: Model, root: BasePart, profile: Config.AttackProfile, eligible: (Model) -> boolean, guarded: (Model, Model, number) -> boolean, preferred: Model?, originOverride: CFrame?, cursor: Model?, locked: Model?): (Humanoid?, Vector3?, boolean)
	local origin = originOverride or root.CFrame
	local hits, _, _, directPoints = MeleeQuery.GetTargets(attacker, root, profile, eligible, guarded, origin, false, preferred, cursor, locked)
	local direct = hits[1]
	local directPoint = if direct then directPoints[direct] else nil
	if profile.MeleeStyle == "" then return direct, directPoint, direct ~= nil end
	if direct and direct.Parent and attacker:GetAttribute("TeamId") ~= nil and direct.Parent:GetAttribute("TeamId") == attacker:GetAttribute("TeamId") then return direct, directPoint, true end
	-- A target already in reach wins over a step, unless the player explicitly
	-- points at another legal target. Skip the second overlap in the common case.
	if direct and (not cursor or direct.Parent == cursor) then return direct, directPoint, true end
	local assisted, _, _, nearPoints = MeleeQuery.GetTargets(attacker, root, profile, eligible, guarded, origin, true, preferred, cursor, locked)
	local near = assisted[1]
	if near and (not direct or near.Parent == cursor) then return near, nearPoints[near], false end
	return direct, directPoint, direct ~= nil
end
return MeleeQuery
