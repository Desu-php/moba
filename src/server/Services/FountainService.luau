--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.FountainConfig)
local Mode = require(Shared.Config.GameModeConfig)
local Bases = require(script.Parent.BaseService)
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Resources = require(script.Parent.NarutoAbilityService)
local Teams = require(script.Parent.TeamService)
local Zone = require(script.Parent.FountainZone)
local Fountain = {}
local spawns: { [string]: SpawnLocation } = {}
local nextTick = 0

function Fountain.Reset()
	nextTick = 0
end

local function disk(parent: BasePart, name: string, diameter: number, y: number, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.12, diameter, diameter)
	part.CFrame = CFrame.new(parent.Position + Vector3.yAxis * y) * CFrame.Angles(0, 0, math.pi / 2)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Parent = parent
	return part
end

function Fountain.Start(map: Folder)
	if next(spawns) then return end
	local points = map:FindFirstChild("SpawnPoints")
	assert(points)
	for _, team in Mode.Teams do
		local side = points:FindFirstChild(team.Id)
		local spawn = if side then side:FindFirstChild("Hero") else nil
		assert(spawn and spawn:IsA("SpawnLocation"))
		spawns[team.Id] = spawn
		spawn:SetAttribute("FountainTeam", team.Id)
		local water: BasePart = spawn
		if spawn:GetAttribute("FountainCenter") == nil then
			disk(spawn, "DefenseRadius", Config.AttackRadius * 2, 0, team.Color, 0.87)
			water = disk(spawn, "HealingPool", Config.SanctuaryRadius * 2, spawn.Size.Y / 2 + 0.08, Color3.fromRGB(90, 233, 221), 0.35)
		end
		local spray = Instance.new("ParticleEmitter")
		spray.Color = ColorSequence.new(if team.Id == "Red" then Color3.fromRGB(218, 163, 255) else Color3.fromRGB(190, 255, 250))
		spray.LightEmission = 0.8
		spray.Size = NumberSequence.new(0.3)
		spray.Rate = 28
		spray.Lifetime = NumberRange.new(0.8, 1.1)
		spray.Speed = NumberRange.new(7, 10)
		spray.Acceleration = Vector3.new(0, -16, 0)
		spray.SpreadAngle = Vector2.new(16, 16)
		local nozzle = Instance.new("Attachment")
		nozzle.Parent = water
		nozzle.WorldCFrame = CFrame.new(if water == spawn then Zone.Center(spawn) else water.Position)
		spray.Parent = nozzle
	end
end

function Fountain.Update(now: number, sendShot: (string, Model, Vector3, Vector3, string, string, number) -> ())
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or now < nextTick then return end
	nextTick = now + Config.Interval
	for teamId, spawn in spawns do
		local center = Zone.Center(spawn)
		local base = Bases.Get(teamId)
		if not base or not Damage.CanAct(base.model) then continue end
		local target: Fighters.Fighter? = nil
		local bestPriority, bestDistance = math.huge, math.huge
		for model, fighter in Fighters.GetAll() do
			local position = fighter.root.Position
			if not Zone.Contains(center, position, Config.AttackRadius) then continue end
			if Teams.GetId(model) == teamId then
				if Zone.Protects(model) and Damage.CanAct(model) then
					local hp = fighter.humanoid
					hp.Health = math.min(hp.MaxHealth, hp.Health + hp.MaxHealth * Config.HealPerSecond * Config.Interval)
					local session = if fighter.player then Resources.Get(fighter.player) else nil
					if session and session.character == model then
						local pool = session.pool
						pool.mana = math.min(pool.maximum, pool.mana + pool.maximum * Config.ChakraPerSecond * Config.Interval)
					end
				end
			elseif Damage.CanDamage(base.model, model) then
				local priority = if fighter.player or model:GetAttribute("TrainingBotId") then 0 else 1
				local distance = (position - center).Magnitude
				if priority < bestPriority or (priority == bestPriority and distance < bestDistance) then
					target, bestPriority, bestDistance = fighter, priority, distance
				end
			end
		end
		if target then
			local destination = target.root.Position
			if Damage.Apply(base.model, target.humanoid, target.humanoid.MaxHealth * Config.DamagePerShot, "Pure") > 0 then
				sendShot("FountainShot", base.model, center + Vector3.yAxis * 4, destination, teamId, "", state.roundId)
			end
		end
	end
end
return Fountain
