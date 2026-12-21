-- Solo Play. Start this LocalScript before TouchChase.server. The default
-- follows a fleeing target. MoveStick holds +X. ReverseOnHit changes to -X
-- during the follow-through (use TapOnly + FleeOnTap on the server).
local run = game:GetService("RunService")
local input = game:GetService("UserInputService")
assert(run:IsStudio() and run:IsClient())
local player = game.Players.LocalPlayer
local controllers = player.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
local melee = require(controllers:WaitForChild("MeleeController"))
local camera = require(controllers.CameraController)
local targeting = require(controllers.AbilityTargeting)
local animation = require(controllers.AnimationController)
local target = assert(workspace:WaitForChild("ChaseOpponent",120))
local actor = assert(player.Character)
local hp, root = actor.Humanoid, actor.HumanoidRootPart
local counter = actor:GetAttribute("CombatAttackSerial") or 0
local plays = animation.GetLogicalPlayCount()
local shoulder = actor:FindFirstChild("RightShoulder",true)
local touch = input.PreferredInput == Enum.PreferredInput.Touch
local reverse = script:GetAttribute("ReverseOnHit") == true
local manual = reverse or script:GetAttribute("MoveStick") == true
local tap = target:GetAttribute("TapOnly")
local shouldResume = manual or (not tap and target:GetAttribute("Flee"))
local flat = Vector3.new(1,0,1)
local oldAim, oldDirection = camera.CanAim, camera.MoveDirection
local bindings = {}
local sign = 0

-- Drive the game's own InputContext on desktop. On touch substitute just
-- the idle thumb sample, preserving the camera's own basis and aim math.
local function steer(value)
	sign = value
	if touch then
		camera.MoveDirection = function(x,z)
			if x == 0 and z == 0 then return Vector3.xAxis * sign end
			return oldDirection(x,z)
		end
		return
	end
	local context = assert(game.ReplicatedStorage:FindFirstChild("CombatMovement"))
	for key,axis in {W=oldDirection(0,-1), S=oldDirection(0,1), A=oldDirection(-1,0), D=oldDirection(1,0)} do
		local binding = bindings[key]
		if not binding then
			binding = Instance.new("InputBinding")
			binding.Type = Enum.InputBindingType.Scriptable
			binding.Parent = assert(context:FindFirstChild(key))
			bindings[key] = binding
		end
		binding:Fire(axis.X * sign > .01)
	end
end

local function test()
	local deadline = os.clock() + 3
	while os.clock() < deadline and (not camera.CanMove() or targeting.PickMelee(root.Position,22,"Main",nil,nil) ~= target) do
		task.wait()
	end
	assert(camera.CanMove(), "enter a solo match with the viewport focused")
	assert(targeting.PickMelee(root.Position,22,"Main",nil,nil) == target, "opponent not selectable")
	melee.Cancel(true)
	if not touch then
		-- The Studio mouse may be over a toolbar. Only bypass the pointer
		-- hover check during target selection, never the movement gate.
		camera.CanAim = camera.CanMove
		melee.TogglePin(target)
		assert(targeting.MeleeLock() == target, "could not pin desktop opponent")
	end
	if manual then steer(1) end
	melee.Begin("Main",not tap)
	camera.CanAim = oldAim
	local started = os.clock()
	local jointFrames, swinging, moving, afterHit, resumed = 0, 0, 0, 0, 0
	local serial, origin, previous, firstEnd, firstPosition
	local drift, followDrift, travel = 0, 0, 0
	local facing, running = 1, 1
	local impactPosition
	while target.Parent and os.clock()-started < 8 do
		run.PostSimulation:Wait()
		local now = workspace:GetServerTimeNow()
		local ends = actor:GetAttribute("CombatAttackEndsAt") or 0
		local hit = actor:GetAttribute("CombatAttackHitAt") or 0
		local swing = actor:GetAttribute("CombatAttackSerial") or 0
		local position = root.Position * flat
		if actor:GetAttribute("CombatState") == "Attacking" and swing > counter and now < ends then
			if serial ~= swing then
				serial, origin, impactPosition = swing, position, nil
				if not firstEnd then firstEnd, firstPosition = ends, position end
			end
			swinging += 1
			if hp.MoveDirection.Magnitude > .05 then moving += 1 end
			drift = math.max(drift, (position-origin).Magnitude)
			if now >= hit then
				afterHit += 1
				facing = math.min(facing, root.CFrame.LookVector.X)
				impactPosition = impactPosition or position
				followDrift = math.max(followDrift, (position-impactPosition).Magnitude)
				if reverse and sign == 1 then steer(-1) end
			end
			if shoulder and (shoulder:IsA("AnimationConstraint") or shoulder:IsA("Motor6D")) then
				local pose = shoulder.Transform
				if previous and previous ~= pose then jointFrames += 1 end
				previous = pose
			end
		elseif firstEnd and now >= firstEnd and target.Parent then
			local expected = if reverse then -1 else 1
			if hp.MoveDirection.X * expected > .8 then
				resumed += 1
				running = math.min(running, root.CFrame.LookVector:Dot(hp.MoveDirection.Unit))
			end
			travel = math.max(travel, (position.X-firstPosition.X)*expected)
		end
	end
	script:SetAttribute("Count",(actor:GetAttribute("CombatAttackSerial") or 0)-counter)
	script:SetAttribute("SwingsPlayed",animation.GetLogicalPlayCount()-plays)
	script:SetAttribute("ArmPoseChanges",jointFrames)
	script:SetAttribute("SwingFrames",swinging)
	script:SetAttribute("MovingSwingFrames",moving)
	script:SetAttribute("AfterHitFrames",afterHit)
	script:SetAttribute("ResumedFrames",resumed)
	script:SetAttribute("MaxDrift",drift)
	script:SetAttribute("AfterHitDrift",followDrift)
	script:SetAttribute("ResumedDistance",travel)
	script:SetAttribute("AttackFacing",facing)
	script:SetAttribute("RunFacing",running)
	assert(script:GetAttribute("SwingsPlayed") == script:GetAttribute("Count"), "duplicate or missing local windup")
	assert(swinging > 1 and afterHit > 0, "no confirmed swing through follow-through")
	assert(moving == 0, "movement input leaked into a committed swing")
	assert(drift <= .45 and followDrift <= .15, "hero slid during swing or recovery")
	assert(facing > .95 and running > .95, "hero lost its target or ran backwards")
	if shouldResume then
		assert(resumed > 0 and travel > 1, "current input or pursuit failed to resume")
	else
		assert(resumed == 0 and travel <= .45, "unexpected pursuit after a tap or between stationary swings")
	end
end

local ok, failure = pcall(test)
camera.CanAim, camera.MoveDirection = oldAim, oldDirection
for _,binding in bindings do
	binding:Fire(false)
	binding:Destroy()
end
melee.Cancel(true)
assert(ok, tostring(failure))
script:SetAttribute("Completed",true)
print("PASS planted melee", if touch then "touch" else "desktop", "follow-through and resume")
