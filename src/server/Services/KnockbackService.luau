--!strict

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.CombatConfig)
local Structures = require(Shared.Game.StructureRules)
local Workspace = game:GetService("Workspace")
local KnockbackService = {}

-- Stun acquires temporary server ownership before this impulse is applied.
function KnockbackService.Apply(attacker: BasePart, target: BasePart, profile: Config.AttackProfile, speedOverride: number?, upOverride: number?)
	if target.Anchored or not target.Parent then return end
	if Structures.isStructure(target.Parent:GetAttribute("EntityKind")) then return end
	local delta = target.Position - attacker.Position
	local horizontal = Vector3.new(delta.X, 0, delta.Z)
	if horizontal.Magnitude < Config.PositionEpsilon then
		local look = attacker.CFrame.LookVector
		horizontal = Vector3.new(look.X, 0, look.Z)
	end
	if horizontal.Magnitude < Config.PositionEpsilon then return end
	local direction = horizontal.Unit
	local speed = speedOverride or profile.KnockbackVelocity
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker.Parent :: Instance, target.Parent :: Instance }
	params.RespectCanCollide = true
	local size = profile.KnockbackProbeSize
	local wall = Workspace:Blockcast(target.CFrame, Vector3.new(size.X, size.Y, size.Z), direction * speed * profile.KnockbackWallProbeTime, params)
	if wall then
		speed = math.min(speed, math.max(0, wall.Distance - profile.KnockbackWallPadding) / profile.KnockbackWallProbeTime)
	end
	local desired = direction * speed + Vector3.new(0, upOverride or profile.KnockbackUpVelocity, 0)
	if desired.Magnitude > profile.MaxKnockbackSpeed then desired = desired.Unit * profile.MaxKnockbackSpeed end
	local mass = target.AssemblyMass
	if mass <= 0 or mass == math.huge or mass ~= mass then return end
	local current = target.AssemblyLinearVelocity
	if current.Magnitude ~= current.Magnitude or current.Magnitude == math.huge then
		target.AssemblyLinearVelocity = Vector3.zero
		current = Vector3.zero
	end
	-- Set a bounded initial velocity via a mass-scaled delta impulse, never stack it.
	target:ApplyImpulse((desired - current) * mass)
end

-- One swept step, shared by continuous pushes and the melee finisher.
function KnockbackService.Slide(model: Model, target: BasePart, facing: Vector3, distance: number, params: RaycastParams): boolean
	local wall = Workspace:Blockcast(target.CFrame, target.Size, facing * distance, params)
	if wall then distance = math.max(0, wall.Distance - .08) end
	if distance > 0 then model:PivotTo(model:GetPivot() + facing * distance) end
	return wall == nil
end

-- A short authored displacement makes the finisher readable even when a Humanoid
-- immediately brakes a horizontal impulse. It never locks the defender's inputs.
local kicks: {[BasePart]: number} = setmetatable({}, {__mode = "k"})
function KnockbackService.Kick(attacker: Model, target: BasePart, facing: Vector3, valid: () -> boolean)
	local model = target.Parent
	if not model or not model:IsA("Model") or target.Anchored then return end
	local token = (kicks[target] or 0) + 1
	kicks[target] = token
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {attacker, model}
	params.RespectCanCollide = true
	params.CollisionGroup = target.CollisionGroup
	local elapsed = 0
	task.spawn(function()
		while elapsed < .14 do
			local dt = game:GetService("RunService").Heartbeat:Wait()
			if kicks[target] ~= token or not target.Parent or target.Anchored or not valid() then break end
			local progress = math.min(.14, elapsed + dt)
			local distance = 2.8 * ((1-elapsed/.14)^2 - (1-progress/.14)^2)
			if not KnockbackService.Slide(model, target, facing, distance, params) then break end
			elapsed = progress
		end
		if kicks[target] == token then kicks[target] = nil end
	end)
end

return KnockbackService
