--!strict
-- Both the cursor and the server project X/Z onto the current battlefield.
-- Room guests and materialising heroes also use the same clearance check.
local Valley = require("../Game/ValleyPlan")
local Reach = require("./AbilityReach")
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

local function arenaParts(): (Instance?, BasePart?, boolean)
	local map = workspace:FindFirstChild("Map")
	local ground = if map then map:FindFirstChild("Ground") else nil
	local arena = if ground then ground:FindFirstChild("Arena") else nil
	if not map or not arena or not arena:IsA("BasePart") then return nil, nil, false end
	return map, arena, map:GetAttribute("BattlefieldMode") == "SingleLane"
end

function Landing.clamp(point: Vector3): Vector3
	local map, arena, valley = arenaParts()
	local radius=map and map:GetAttribute("ArenaRadius")
	if typeof(radius)=="number" and arena then
		local v=(point-arena.Position)*Vector3.new(1,0,1)
		if v.Magnitude>radius-4 then v=v.Unit*(radius-4) end
		return Vector3.new(arena.Position.X+v.X,point.Y,arena.Position.Z+v.Z)
	end
	if not arena then return point end
	local center, half = arena.Position, arena.Size/2
	if valley then
		local x,z = Valley.clamp(point.X-center.X,point.Z-center.Z,2)
		return Vector3.new(center.X+x, point.Y, center.Z+z)
	end
	local x = math.clamp(point.X, center.X-half.X+2, center.X+half.X-2)
	local z = math.clamp(point.Z, center.Z-half.Z+2, center.Z+half.Z-2)
	return Vector3.new(x, point.Y, z)
end

function Landing.findFree(character: Model, point: Vector3, victim: Model?, ignored: {Instance}?): Vector3?
	local map, arena, valley = arenaParts()
	if not map or not arena or not arena.CanCollide then return nil end
	local center, half = arena.Position, arena.Size/2
	if not (math.abs(point.X-center.X) <= half.X and math.abs(point.Z-center.Z) <= half.Z
		and math.abs(point.Y) < math.huge) then return nil end
	-- Reject an off-map cast before searching. A request inside the valley
	-- may still need a nearby clear spot beside a boulder or occupied tile.
	if valley and not Valley.contains(point.X-center.X,point.Z-center.Z) then return nil end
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
	for _, offset in offsets do
		local x, z = point.X + offset.X, point.Z + offset.Z
		local radius=map:GetAttribute("ArenaRadius")
		if typeof(radius)=="number" and (x-center.X)^2+(z-center.Z)^2>(radius-4)^2 then continue end
		if math.abs(x-center.X) > half.X-2 or math.abs(z-center.Z) > half.Z-2 then continue end
		if valley and (not Valley.contains(x-center.X,z-center.Z,2)
			or Valley.inCover(x-center.X,z-center.Z,1.7)) then continue end
		local hit = workspace:Raycast(Vector3.new(x, floorY+32, z), -Vector3.yAxis*34, ray)
		-- Roads, both courtyard decks and spring paving sit up to 1.06 studs
		-- above Arena. Never accept a rampart, tower, rock or roof as a floor.
		if not hit or hit.Normal.Y < .65 or hit.Position.Y < floorY-.1 or hit.Position.Y > floorY+1.25 then continue end
		local root = hit.Position + Vector3.yAxis*3.5
		if #workspace:GetPartBoundsInBox(CFrame.new(root), clearance, overlap) > 0 then continue end
		return root
	end
	return nil
end

function Landing.resolve(character: Model, point: Vector3, victim: Model?, ignored: {Instance}?): Vector3?
	if victim then
		-- Turning inside Kamui does not change the orientation saved at entry.
		local facing = character:GetAttribute("ObitoKamuiFacing")
		if typeof(facing) ~= "Vector3" then return nil end
		point -= facing*(4 + Reach.radius(victim))
	end
	return Landing.findFree(character, point, victim, ignored)
end

return table.freeze(Landing)
