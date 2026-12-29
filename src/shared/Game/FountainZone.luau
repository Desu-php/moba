--!strict
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config.FountainConfig)
local Zone = {}

function Zone.Contains(center: Vector3, position: Vector3, radius: number): boolean
	local delta = position - center
	return math.abs(delta.Y) <= Config.Height and delta.X * delta.X + delta.Z * delta.Z <= radius * radius
end

function Zone.Center(spawn: BasePart): Vector3
	local center = spawn:GetAttribute("FountainCenter")
	return if typeof(center) == "Vector3" then center else spawn.Position
end

function Zone.Protects(model: Model): boolean
	if model:GetAttribute("EntityKind") ~= "Hero" then return false end
	local player = Players:GetPlayerFromCharacter(model)
	local spawn = if player then player.RespawnLocation else nil
	local root = model:FindFirstChild("HumanoidRootPart")
	local center = model:GetAttribute("FountainCenter")
	if model:GetAttribute("TrainingBotId") and typeof(center) == "Vector3" and root and root:IsA("BasePart") then
		return Zone.Contains(center, root.Position, Config.SanctuaryRadius)
	end
	return spawn ~= nil and spawn:GetAttribute("FountainTeam") == model:GetAttribute("TeamId")
		and spawn:GetAttribute("FountainTeam") ~= nil and root ~= nil and root:IsA("BasePart")
		and Zone.Contains(Zone.Center(spawn), root.Position, Config.SanctuaryRadius)
end

return Zone
