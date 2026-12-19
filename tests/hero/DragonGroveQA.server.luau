-- Fresh solo Studio Play, InProgress, any hero. Run as a temporary server Script.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning() and run:IsServer())
local players = game.Players:GetPlayers()
local services = game.ServerScriptService.Server.Services
local fighters = require(services.FighterStateService)
local field = require(services.MadaraField)
assert(#players == 1 and require(services.TeamService).GetState().phase == "InProgress")
assert(not workspace:FindFirstChild("WoodDragonGrove"))
local hero = assert(players[1].Character)
local h, root = hero.Humanoid, hero.HumanoidRootPart
local fighter = fighters.GetOrCreate(hero)
local start, auto, owner = hero:GetPivot(), root:GetNetworkOwnershipAuto(), root:GetNetworkOwner()
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(100,1,100)
floor.Position = Vector3.new(0,149,0)
floor.Parent = workspace
local alive = true
local context = { model = hero, alive = function() return alive end, emit = function() end }
local function reset()
	root:SetNetworkOwner(nil)
	hero:PivotTo(CFrame.new(0,153,0))
	root.AssemblyLinearVelocity = Vector3.zero
	h:Move(Vector3.zero)
	task.wait(.35)
end
local function checkGrounded()
	assert(not h.AutoJumpEnabled and h.JumpHeight == 0 and h.JumpPower == 0)
	assert(not h:GetStateEnabled(Enum.HumanoidStateType.Jumping))
	assert(h:GetStateEnabled(Enum.HumanoidStateType.Freefall))
end
local function capture()
	reset()
	local center = root.Position
	fighters.StunSpell(fighter, 2)
	field.dragonGrove(context,hero,center)
	task.wait(.1)
	checkGrounded()
	local grove = assert(workspace:WaitForChild("WoodDragonGrove", 3))
	task.wait(.1)
	assert(#grove:GetChildren() == 15)
	task.wait(1)
	assert(h.WalkSpeed > 0, "stun did not end")
	checkGrounded()
	return grove, center
end
local ok, reason = pcall(function()
	reset()
	checkGrounded()
	local y, rise = root.Position.Y, 0
	h.Jump = true
	local untilAt = os.clock() + .5
	repeat
		run.Heartbeat:Wait()
		rise = math.max(rise, root.Position.Y - y)
	until os.clock() > untilAt
	script:SetAttribute("Rise",rise)
	h.Jump = false
	assert(rise < .3, "default jump still active")
	local grove, center = capture()
	local ray = RaycastParams.new()
	ray.CollisionGroup = "SurvivalHeroes"
	ray.IncludeInstances = {grove}
	ray.RespectCanCollide = true
	for degrees=0,359 do
		local angle = math.rad(degrees)
		local delta = Vector3.new(math.cos(angle),0,math.sin(angle))*16
		assert(workspace:Raycast(center,delta,ray), "gap at "..degrees)
	end
	-- Aim at a seam between adjacent trunks while holding jump.
	local dir = Vector3.new(math.cos(math.rad(12)),0,math.sin(math.rad(12)))
	untilAt = os.clock() + 2
	repeat
		h:Move(dir)
		h.Jump = true
		run.Heartbeat:Wait()
		assert((root.Position-center).Magnitude < 12.5, "escaped through a seam")
		assert(root.Position.Y-center.Y < .5, "jumped inside the cage")
	until os.clock() > untilAt
	assert((root.Position-center).Magnitude > 6, "could not walk inside the cage")
	h.Jump = false
	h:Move(Vector3.zero)
	task.wait(4.3)
	assert(not grove.Parent)
	checkGrounded()
	local broken = capture()
	broken:GetChildren()[1]:Destroy()
	task.wait(.2)
	checkGrounded()
	broken:Destroy()
	local escaped, origin = capture()
	hero:PivotTo(CFrame.new(origin + Vector3.xAxis*22))
	task.wait(.4)
	checkGrounded()
	escaped:Destroy()
	script:SetAttribute("Completed",true)
end)
alive = false
local leftover = workspace:FindFirstChild("WoodDragonGrove")
if leftover then leftover:Destroy() end
h.Jump = false
h:Move(Vector3.zero)
hero:PivotTo(start)
root.AssemblyLinearVelocity = Vector3.zero
if auto then root:SetNetworkOwnershipAuto() else root:SetNetworkOwner(owner) end
floor:Destroy()
assert(ok,tostring(reason))
print("PASS Dragon Grove: no jump, 360 rays, movement after stun, expiry, broken trunk and teleport")
