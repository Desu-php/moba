--!strict
-- Run as a server Script in a Studio copy of the full place.
assert(game:GetService("RunService"):IsStudio())
local History = require(game.ServerScriptService.Server.Services.MeleeHistory)
local container = Instance.new("Folder")
container.Name = "MeleeHistoryTest"
container.Parent = workspace
local function test()
	local enemy = Instance.new("Model", container)
	local root = Instance.new("Part")
	root.Anchored = true
	root.Name = "HumanoidRootPart"
	root.Parent = enemy
	local origin = Vector3.new(0, 500, 0)
	local forward = Vector3.zAxis
	local function record(distance: number, at: number)
		root.Position = origin + forward * distance
		History.record(enemy, root, at)
	end
	local function near(limit: number): (Vector3) -> boolean
		return function(p: Vector3) return (p - origin).Magnitude <= limit end
	end
	-- A hero retreats at 16 studs/s, sampled at 50 Hz across the ring boundary.
	for i = 0, 50 do record(6.75 + i*.32, 9 + i*.02) end
	local now = 10
	assert(History.recent(enemy, now, .2, near(20)) ~= nil, "a position inside the window")
	assert(History.recent(enemy, now, .05, near(20)) == nil, "short latency cannot borrow a longer window")
	assert(History.recent(enemy, now, 5, near(12)) == nil, "the window never exceeds MaxAge")
	assert(History.recent(enemy, now, .35, near(18)) ~= nil, "up to MaxAge")
	local newest = History.recent(enemy, now, .35, function() return true end)
	assert(newest and (newest - (origin + forward*(6.75+50*.32))).Magnitude < 1e-3, "the newest match is preferred")
	assert(not History.jumped(enemy, 9, now, root.Position), "running through the ring is continuous")
	-- A teleport starts a new track: no rewind reaches the old ground.
	assert(History.jumped(enemy, 9.9, 10.02, origin + forward*60), "a blink before the next sample breaks contact")
	record(60, 10.02)
	assert(History.jumped(enemy, 9.9, 10.02, root.Position), "a recorded blink breaks contact")
	assert(not History.jumped(enemy, 10.02, 10.02, root.Position), "a new swing can start after the blink")
	assert(History.recent(enemy, 10.02, .35, near(30)) == nil, "cannot rewind across a teleport")
	-- A new life starts a new track.
	record(60.2, 10.04)
	enemy:SetAttribute("LifeId", 2)
	assert(History.recent(enemy, 10.04, .35, near(80)) == nil, "no stale life")
	record(60.4, 10.06)
	assert(History.recent(enemy, 10.06, .35, near(80)) ~= nil, "the new life records again")
	enemy:SetAttribute("ObitoPhase", true)
	record(60.6, 10.08)
	assert(History.recent(enemy, 10.08, .35, near(80)) == nil, "phased bodies are not recorded")
end
local ok, failure = pcall(test)
container:Destroy()
assert(ok, tostring(failure))
print("MeleeHistory PASS")
