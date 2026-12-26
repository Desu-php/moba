-- Studio Play, client datamodel. Checks the shared effect pool with the wall sets.
local player = game:GetService("Players").LocalPlayer
local Fx = player.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers"):WaitForChild("Fx", 5)
assert(Fx, "Fx folder is missing")
local Core = require(Fx.Core)
local Earth = require(Fx.Earth)
local function now() return workspace:GetServerTimeNow() end
local camera = workspace.CurrentCamera
local kind, frame = camera.CameraType, camera.CFrame
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = CFrame.lookAt(Vector3.new(0, 45, 45), Vector3.new(0, 5, 0))
local owner
local base = CFrame.new(0, 5, 0)
local report = {}
local function check(name, ok, detail)
	table.insert(report, (ok and "PASS " or "FAIL ") .. name .. (detail and (" " .. tostring(detail)) or ""))
end

local Water = require(Fx.Water)
for label, set in { earth = Earth, water = Water } do
	owner = Instance.new("Folder")
	owner.Parent = workspace
	set.wall(owner, base, 24, 7, now(), .5)
	task.wait(.2)
	check(label .. ": parts exist while active", Core.count() > 0, Core.count())
	task.wait(.6)
	check(label .. ": all returned after the end", Core.count() == 0, Core.count())

	set.wall(owner, base, 24, 7, now(), 5)
	task.wait(.2)
	Core.cancel(owner)
	check(label .. ": cancel returns parts", Core.count() == 0, Core.count())

	for _ = 1, 40 do set.wall(owner, base, 24, 7, now(), 3) end
	task.wait(.5)
	local total = Core.count()
	check(label .. ": part budget holds", total > 0 and total <= Core.MaxParts + 40 * set.Required, total)
	Core.cancel(owner)

	set.wall(owner, base, 24, 7, now() - 1.5, 5)
	task.wait(.1)
	local folder = workspace:FindFirstChild("AbilityFx")
	local first = folder and (folder:FindFirstChild("Slab1") or folder:FindFirstChild("Sheet"))
	check(label .. ": late viewer sees the risen wall", first ~= nil and first.Position.Y > 5, first and first.Position.Y)
	owner:Destroy()
	task.wait(.1)
	check(label .. ": removed owner returns parts", Core.count() == 0, Core.count())
end

-- Water is one smooth shape: no block parts anywhere in it.
local smoothOwner = Instance.new("Folder")
smoothOwner.Parent = workspace
Water.wall(smoothOwner, base, 24, 7, now() - 1, 5)
task.wait(.2)
local blocks = {}
for _, part in workspace.AbilityFx:GetChildren() do
	if part:IsA("Part") and part.Shape == Enum.PartType.Block then table.insert(blocks, part.Name) end
end
check("water: no block parts", #blocks == 0, table.concat(blocks, ","))
local body = workspace.AbilityFx:FindFirstChild("Sheet")
check("water: the sheet is a mesh", body ~= nil and body:IsA("MeshPart"), body and body.ClassName)
smoothOwner:Destroy()

local Lightning = require(Fx.Lightning)
local spark = Instance.new("Folder")
spark.Parent = workspace
Lightning.burst(spark, Vector3.new(0, 8, 0), 1, now())
task.wait(.15)
check("lightning: burst exists", Core.count() > 0, Core.count())
task.wait(.7)
check("lightning: all returned", Core.count() == 0, Core.count())
for _ = 1, 40 do Lightning.burst(spark, Vector3.new(0, 8, 0), 1.5, now()) end
task.wait(.1)
check("lightning: part budget holds", Core.count() > 0 and Core.count() <= Core.MaxParts + 40 * Lightning.Required, Core.count())
Core.cancel(spark)
check("lightning: cancel returns parts", Core.count() == 0, Core.count())
spark:Destroy()

local Dust, Chakra, Wind = require(Fx.Dust), require(Fx.Chakra), require(Fx.Wind)
local here = function(): Vector3? return Vector3.new(0, 8, 0) end
local facing = function(): CFrame? return CFrame.new(0, 8, 0) end
local cases = {
	streak = { function(o) Lightning.streak(o, Vector3.new(-6, 8, 0), Vector3.new(6, 8, 0), now(), .2) end, Lightning.Required },
	link = { function(o) Lightning.link(o, function(): (Vector3?, Vector3?) return Vector3.new(-6, 8, 0), Vector3.new(6, 8, 0) end, now(), .6) end, Lightning.Required },
	hand = { function(o) Lightning.hand(o, here, now(), .6) end, Lightning.Required },
	dust = { function(o) Dust.puff(o, Vector3.new(0, 5, 0), 4, now(), true) end, Dust.Required },
	wind = { function(o) Wind.burst(o, function() return Vector3.new(0, 8, 0) end, function() return 5 end, now(), .6, true) end, Wind.Required },
	pulse = { function(o) Chakra.pulse(o, facing, Color3.new(1, 0, 0), now()) end, 12 },
	swirl = { function(o) Chakra.swirl(o, here, Color3.new(1, 0, 0), 3, now(), .6, true) end, Chakra.Required + 1 },
}
for label, case in cases do
	local o = Instance.new("Folder")
	o.Parent = workspace
	case[1](o)
	task.wait(.15)
	check(label .. ": draws", Core.count() > 0, Core.count())
	task.wait(.8)
	check(label .. ": all returned", Core.count() == 0, Core.count())
	for _ = 1, 40 do case[1](o) end
	task.wait(.1)
	check(label .. ": part budget holds", Core.count() <= Core.MaxParts + 40 * case[2], Core.count())
	Core.cancel(o)
	o:Destroy()
end

camera.CameraType, camera.CFrame = kind, frame
return table.concat(report, "\n")
