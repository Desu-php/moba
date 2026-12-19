--!strict
-- Standalone Luau CLI. Only the camera transform is mocked.
local Rules = require("../src/shared/Combat/CombatCameraRules")
local Config = require("../src/shared/Config/CameraConfig")
local Plan = require("../src/shared/Game/MapSceneryPlan")
local V = vector.create
local zero = V(0, 0, 0)
local camera = {
	CFrame = {Position = zero, PointToObjectSpace = function(_, point: vector) return point end},
	ViewportSize = V(1600, 800, 0),
	FieldOfView = 90,
}

assert(Rules.view(nil) == nil)
assert(Rules.intersects(nil, V(0, 0, 10), 0))
assert(Rules.crosses(nil, zero, V(0, 0, 10), 0))
local view = assert(Rules.view(camera))
assert(Rules.view(camera) == view, "a static camera should reuse its snapshot")
-- At depth 10 the half extents are 20 x 10. A sphere can touch the
-- sloping side plane even when its center is over a radius past the edge.
for _, sign in {-1, 1} do
	assert(Rules.intersects(view, V(19.99 * sign, 9.99 * sign, -10), 0))
	assert(not Rules.intersects(view, V(20.1 * sign, 0, -10), 0))
	assert(not Rules.intersects(view, V(0, 10.1 * sign, -10), 0))
	assert(Rules.intersects(view, V(22 * sign, 0, -10), 1))
	assert(not Rules.intersects(view, V(22.5 * sign, 0, -10), 1))
	assert(Rules.intersects(view, V(0, 11.3 * sign, -10), 1))
	assert(not Rules.crosses(view, V(0, 21 * sign, -10), V(1, 22 * sign, -10), 1))
	assert(not Rules.crosses(view, V(50 * sign, 0, -10), V(53 * sign, 0, -10), 2))
end
assert(not Rules.intersects(view, V(0, 0, 5), 1))
assert(Rules.crosses(view, V(-30, 0, -10), V(30, 0, -10), 0))
assert(Rules.crosses(view, V(0, 20, -10), V(0, -20, -10), 0))
assert(Rules.crosses(view, V(0, 0, 8), V(0, 0, -8), 0))
assert(Rules.crosses(view, V(21, 0, -10), V(21, 0, -10), 1))
assert(not Rules.crosses(view, V(0, 0, 5), V(1, 0, 5), 1))

-- Reuse the same camera while resizing, zooming and moving it.
for _, size in {V(0, 800, 0), V(800, 0, 0), V(1, 1, 0)} do
	camera.ViewportSize = size
	assert(Rules.view(camera) == nil)
end
camera.ViewportSize = V(800, 1600, 0)
assert(not Rules.intersects(Rules.view(camera), V(6, 0, -10), 0))
assert(Rules.intersects(Rules.view(camera), V(0, 8, -10), 0))
camera.FieldOfView = Config.FieldOfView
assert(not Rules.intersects(Rules.view(camera), V(0, 8, -10), 0))
camera.ViewportSize = V(1920, 1080, 0)

local function tactical(side: number, distance: number, offset: vector)
	local yaw, pitch = math.rad(Config.Yaw), math.rad(Config.Depression)
	local right = V(math.cos(yaw), 0, -math.sin(yaw)) * side
	local forward = V(-math.sin(yaw), 0, -math.cos(yaw)) * side
	local up = forward * math.sin(pitch) + V(0, math.cos(pitch), 0)
	local look = forward * math.cos(pitch) - V(0, math.sin(pitch), 0)
	local eye = offset - up * Rules.lift(distance, Config.FieldOfView, Config.HeroScreenY) - look * distance
	camera.CFrame = {Position = eye, PointToObjectSpace = function(_, point: vector)
		local delta = point - eye
		return V(vector.dot(delta, right), vector.dot(delta, up), -vector.dot(delta, look))
	end}
	return assert(Rules.view(camera)), right, forward
end
for _, side in {1, -1} do
	local near, right, forward = tactical(side, Config.MinimumDistance, zero)
	assert(Rules.intersects(near, zero, 0))
	assert(not Rules.intersects(near, right * 55, 0))
	local far = tactical(side, Config.MaximumDistance, zero)
	assert(Rules.intersects(far, right * 55, 0))
	local corner = right * 95 + forward * 55
	local pan = vector.normalize(corner) * Config.ScoutRange
	local scout = tactical(side, Config.MaximumDistance, pan)
	assert(vector.magnitude(pan + corner) > 240)
	assert(Rules.intersects(scout, pan + corner, 0))
	assert(not Rules.intersects(scout, zero, 8))
	assert(Rules.intersects(far, zero, 0), "moving a camera must preserve previous snapshots")
	local giant = tactical(side, Config.MaximumDistance * Config.KuramaScale, pan)
	assert(Rules.intersects(giant, pan + corner * 1.5, 0))
end

-- Deterministic workload, 36 positions per lane. Count eligible regular
-- rigs, comparing identical positions with the old 240-stud hero radius.
-- This measures filtering only, not frame time or network throughput.
local crowd: {vector} = {}
for _, route in Plan.Routes do
	for i = 0, 35 do
		local t = (i + .5) * (#route - 1) / 36
		local j = math.floor(t) + 1
		local a, b = route[j], route[j + 1]
		table.insert(crowd, vector.lerp(V(a[1], 0, a[2]), V(b[1], 0, b[2]), t % 1))
	end
end
assert(#crowd == 108)
for _, offset in {zero, V(Config.ScoutRange, 0, 0)} do
	local frame = tactical(1, Config.Distance, offset)
	local old, current, onscreen = 0, 0, 0
	for _, point in crowd do
		if vector.magnitude(point) <= 240 then old += 1 end
		local eligible = Rules.intersects(frame, point, 8)
		if eligible then current += 1 end
		local localPoint = camera.CFrame:PointToObjectSpace(point)
		local halfHeight = -localPoint.z * math.tan(math.rad(Config.FieldOfView) / 2)
		if math.abs(localPoint.x) <= halfHeight * 16/9 and math.abs(localPoint.y) <= halfHeight then
			assert(eligible, "missed a projected on-screen unit")
			onscreen += 1
		end
	end
	assert(onscreen > 0 and current < old)
	print(string.format("CameraView pan=%d, eligible rigs %d -> %d of %d (%d centers on screen)",
		offset.x, old, current, #crowd, onscreen))
end
print("PASS CameraView: bounds, swept shots, resize, FOV, mirrored teams, scout and zoom")
