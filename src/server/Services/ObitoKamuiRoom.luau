--!strict
local Map = require(game.ReplicatedStorage.Shared.Config.MapConfig)
local Room = {}
local slots: {[number]: Model} = {}

local function block(parent: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.Slate
	part.Parent = parent
	return part
end

function Room.open(character: Model): (Model, CFrame)
	local slot = 1
	while slots[slot] do slot += 1 end
	local center = Map.Origin + Vector3.new(2000 + slot * 240, 350, 0)
	local room = Instance.new("Model")
	room.Name = "ObitoKamui_" .. character.Name
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local stone = Color3.fromRGB(54, 57, 64)
	local darkness = Color3.fromRGB(22, 23, 30)
	block(room, "Floor", Vector3.new(100, 8, 100), center - Vector3.yAxis * 4, stone)
	for _, side in {-1, 1} do
		block(room, "Wall", Vector3.new(102, 62, 2), center + Vector3.new(0, 29, side * 50), darkness)
		block(room, "Wall", Vector3.new(2, 62, 102), center + Vector3.new(side * 50, 29, 0), darkness)
		for i = -2, 2 do
			local height = 6 + ((i + 2) * 7 + side * 2) % 20
			block(room, "Pillar", Vector3.new(11, height, 11), center + Vector3.new(i * 17, height / 2, side * 31), stone)
		end
	end
	block(room, "Ceiling", Vector3.new(102, 2, 102), center + Vector3.yAxis * 60, darkness)
	local floor = block(room, "Arrival", Vector3.new(16, 2, 16), center + Vector3.yAxis, Color3.fromRGB(81, 81, 88))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(201, 203, 231)
	light.Brightness = 2
	light.Range = 54
	light.Parent = floor
	slots[slot] = room
	room.Destroying:Once(function() slots[slot] = nil end)
	room.Parent = workspace
	return room, CFrame.new(center + Vector3.yAxis * 5)
end

-- Project map coordinates onto the arena and check standing clearance independently of client Y.
function Room.landing(character: Model, point: Vector3, victim: Model?): Vector3?
	local map = workspace:FindFirstChild("Map")
	local floor = if map then map:FindFirstChild("Ground") else nil
	if not floor or not (math.abs(point.X - Map.Origin.X) <= Map.GroundSize.X / 2
		and math.abs(point.Z - Map.Origin.Z) <= Map.GroundSize.Z / 2) then return nil end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = {floor}
	ray.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = if victim then {character, victim} else {character}
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	for _, radius in {0, 4, 8, 14, 22} do
		for i = 1, if radius == 0 then 1 else 8 do
			local angle = i * math.pi / 4
			local top = Vector3.new(point.X + math.cos(angle)*radius, Map.Origin.Y + 32, point.Z + math.sin(angle)*radius)
			if math.abs(top.X-Map.Origin.X) > Map.GroundSize.X/2-2 or math.abs(top.Z-Map.Origin.Z) > Map.GroundSize.Z/2-2 then continue end
			local hit = workspace:Raycast(top, -Vector3.yAxis * 70, ray)
			if not hit or hit.Normal.Y < .65 then continue end
			local center = hit.Position + Vector3.yAxis * 3.5
			if #workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(3.4, 5.4, 3.4), overlap) == 0 then return center end
		end
	end
	return nil
end
return Room
