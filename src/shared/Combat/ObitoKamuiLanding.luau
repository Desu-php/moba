--!strict
-- Both the cursor and the server project X/Z onto the current battlefield.
-- Room guests and materialising heroes also use the same clearance check.
local Landing = {}
local clearance = Vector3.new(3.4, 5.4, 3.4)
local offsets = {Vector3.zero}
for _, radius in {4, 8, 14, 22} do
	for i = 1, 8 do
		local angle = i * math.pi / 4
		table.insert(offsets, Vector3.new(math.cos(angle)*radius, 0, math.sin(angle)*radius))
	end
end

local function include(folder: Instance): RaycastParams
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = {folder}
	ray.RespectCanCollide = true
	ray.CollisionGroup = "SurvivalHeroes"
	return ray
end

local function arenaParts(): (Instance?, BasePart?, RaycastParams?)
	local map = workspace:FindFirstChild("Map")
	local ground = if map then map:FindFirstChild("Ground") else nil
	local arena = if ground then ground:FindFirstChild("Arena") else nil
	if not ground or not arena or not arena:IsA("BasePart") then return nil, nil, nil end
	return map, arena, if ground:FindFirstChild("CanyonWall") then include(ground) else nil
end

-- The single-lane floor extends *behind* the canyon. Its centre axis is
-- always in the playable corridor. Trace outwards to the actual inner wall,
-- including bends and the wider courtyards, without guessing lane widths.
local function wallAt(arena: BasePart, canyon: RaycastParams, x: number, z: number): RaycastResult?
	local origin = Vector3.new(x, arena.Position.Y + arena.Size.Y/2 + 3.5, arena.Position.Z)
	if z == origin.Z then return nil end
	return workspace:Raycast(origin, Vector3.new(0, 0, z-origin.Z), canyon)
end

function Landing.clamp(point: Vector3): Vector3
	local _, arena, canyon = arenaParts()
	if not arena then return point end
	local center, half = arena.Position, arena.Size/2
	local x = math.clamp(point.X, center.X-half.X+2, center.X+half.X-2)
	local z = math.clamp(point.Z, center.Z-half.Z+2, center.Z+half.Z-2)
	if canyon then
		local margin = 2*math.sign(z-center.Z)
		local hit = wallAt(arena, canyon, x, z+margin)
		if hit then z = hit.Position.Z - margin end
	end
	return Vector3.new(x, point.Y, z)
end

function Landing.findFree(character: Model, point: Vector3, victim: Model?, ignored: {Instance}?): Vector3?
	local map, arena, canyon = arenaParts()
	if not map or not arena or not arena.CanCollide then return nil end
	local center, half = arena.Position, arena.Size/2
	if not (math.abs(point.X-center.X) <= half.X and math.abs(point.Z-center.Z) <= half.Z
		and math.abs(point.Y) < math.huge) then return nil end
	if canyon and wallAt(arena, canyon, point.X, point.Z) then return nil end
	local ray = include(map)
	-- Only the cursor omits hidden bodies so their positions cannot be
	-- inferred from the marker. The server checks all physical obstacles.
	local exclude: {Instance} = if ignored then table.clone(ignored) else {}
	table.insert(exclude, character)
	if victim then table.insert(exclude, victim) end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = exclude
	overlap.RespectCanCollide = true
	overlap.CollisionGroup = "SurvivalHeroes"
	overlap.MaxParts = 1
	local floorY = center.Y + half.Y
	for i, offset in offsets do
		local x, z = point.X + offset.X, point.Z + offset.Z
		if math.abs(x-center.X) > half.X-2 or math.abs(z-center.Z) > half.Z-2 then continue end
		local hit = workspace:Raycast(Vector3.new(x, floorY+32, z), -Vector3.yAxis*34, ray)
		-- Roads, both courtyard decks and spring paving sit up to 1.06 studs
		-- above Arena. Never accept a rampart, tower, rock or roof as a floor.
		if not hit or hit.Normal.Y < .65 or hit.Position.Y < floorY-.1 or hit.Position.Y > floorY+1.25 then continue end
		local root = hit.Position + Vector3.yAxis*3.5
		if #workspace:GetPartBoundsInBox(CFrame.new(root), clearance, overlap) > 0 then continue end
		if i > 1 and canyon and wallAt(arena, canyon, x, z) then continue end
		return root
	end
	return nil
end

function Landing.resolve(character: Model, point: Vector3, victim: Model?, ignored: {Instance}?): Vector3?
	if victim then
		-- Turning inside Kamui does not change the orientation saved at entry.
		local facing = character:GetAttribute("ObitoKamuiFacing")
		if typeof(facing) ~= "Vector3" then return nil end
		point -= facing*4
	end
	return Landing.findFree(character, point, victim, ignored)
end

return table.freeze(Landing)
