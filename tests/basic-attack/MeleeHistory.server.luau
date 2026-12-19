--!strict
-- Run as a server Script in a Studio copy of the full place.
assert(game:GetService("RunService"):IsStudio())
local History = require(game.ServerScriptService.Server.Services.MeleeHistory)
local profile = require(game.ReplicatedStorage.Shared.Config.CombatConfig).Profiles.OrangeNinja
local container = Instance.new("Folder")
container.Name = "MeleeHistoryTest"
container.Parent = workspace
local function test()
	local attacker = Instance.new("Model", container)
	local enemy = Instance.new("Model", container)
	local root = Instance.new("Part")
	root.Anchored = true
	root.Name = "HumanoidRootPart"
	root.Parent = enemy
	local hp = Instance.new("Humanoid", enemy)
	hp.RequiresNeck = false
	hp.WalkSpeed = 17
	local origin = CFrame.new(0, 500, 0)
	local forward = origin.LookVector
	local function contact(age: number): boolean
		return History.contact(attacker, enemy, origin, profile, forward, 10, age) == hp
	end
	local function record(distance: number, at: number)
		root.Position = origin.Position + forward * distance
		History.record(enemy, root, at)
	end
	for i=0,50 do record(6.75 - (50-i)*.32, 9 + i*.02) end
	assert(contact(.15), "interpolate a retreating hero across the ring boundary")
	assert(not contact(.02), "short ping cannot borrow a longer window")
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(6,6,.5)
	wall.Position = origin.Position + forward*3
	wall.Parent = container
	assert(not contact(.15), "wall blocks historical contact")
	wall.Position = origin.Position + forward*5.75
	assert(not contact(.15), "wall blocks current line of sight")
	wall:Destroy()
	local shield = Instance.new("ForceField", enemy)
	assert(not contact(.15), "current spawn protection")
	shield:Destroy()
	root.Position = origin.Position - forward
	assert(not contact(.15), "cannot hit behind")
	root.Position = origin.Position + forward*15
	assert(not contact(.15), "cannot catch a teleport")
	enemy:SetAttribute("LifeId", 2)
	root.Position = origin.Position + forward*6.75
	assert(not contact(.15), "no stale life")
	record(6.75,10.03)
	assert(not contact(.15), "no previous life after respawn")
	enemy:SetAttribute("LifeId", 3)
	for i=0,10 do
		root.Position = origin.Position + forward * 3 + Vector3.xAxis * 2.5
		History.record(enemy, root, 10.1 + i*.02)
	end
	assert(not History.contact(attacker, enemy, origin, profile, forward, 10.3, .15),
		"rewind cannot hit a side target outside the strike arc")
end
local ok, failure = pcall(test)
container:Destroy()
assert(ok, tostring(failure))
print("MeleeHistory PASS")
