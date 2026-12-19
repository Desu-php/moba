--!strict
-- Humanoid initialization may restore CanCollide on copied rig parts. Collision
-- groups are the authoritative nonblocking guarantee, independent of that flag.
local Physics = game:GetService("PhysicsService")
local Collision = {}
local ready = false
local function initialize()
	if not ready then
		for _, name in { "SurvivalHeroes", "SurvivalMinions", "SurvivalSummons", "CreatureBodies" } do
			if not Physics:IsCollisionGroupRegistered(name) then Physics:RegisterCollisionGroup(name) end
		end
		for _, name in { "SurvivalHeroes", "SurvivalMinions", "SurvivalSummons" } do
			Physics:CollisionGroupSetCollidable("SurvivalSummons", name, false)
		end
		for _, group in {"Default", "SurvivalSummons", "CreatureBodies"} do
			Physics:CollisionGroupSetCollidable("CreatureBodies", group, false)
		end
		Physics:CollisionGroupSetCollidable("CreatureBodies", "SurvivalHeroes", true)
		-- Keep Default collidable: navigation's world raycasts still see terrain.
		ready = true
	end
end
Collision.Initialize = initialize
function Collision.Apply(model: Model)
	initialize()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = "SurvivalSummons"
			item.CanCollide = false; item.CanTouch = false
		end
	end
end
-- The original queryable root remains available to combat and targeting.
function Collision.Hull(parent: Instance, root: BasePart, size: Vector3, offset: CFrame?): Part
	initialize()
	local part = Instance.new("Part")
	part.Name = "CreatureBody"
	part.Size = size
	part.CFrame = root.CFrame * (offset or CFrame.identity)
	part.Anchored = true
	part.Transparency = 1
	part.CollisionGroup = "CreatureBodies"
	part.CanCollide = true
	part.CanTouch = false
	part.Parent = parent
	return part
end
return Collision
