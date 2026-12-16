--!strict
-- Roblox terrain adapter. Distances arrive in Warcraft units; timing stays in seconds.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Units = require(Shared.Abilities.WorldUnits)
type Push = { caster: Model, target: Model, startedAt: number, nextTick: number, totalTicks: number, switchAfter: number,
	fixedDirection: Vector3?, direction: Vector3, height: number, first: number, second: number, interval: number, valid: () -> boolean, finished: (() -> ())?, trail: (() -> ())? }
local Service = {}
local pushes: { Push } = {}
function Service.Begin(caster: Model, target: Model, now: number, duration: number, switchAfter: number,
	firstStepWarcraft: number, secondStepWarcraft: number, interval: number, valid: () -> boolean, finished: (() -> ())?, trail: (() -> ())?, fixedDirection: Vector3?)
	local facing = caster:GetPivot().LookVector * Vector3.new(1, 0, 1)
	table.insert(pushes, { fixedDirection = fixedDirection, direction = if facing.Magnitude > .001 then facing.Unit else Vector3.zAxis,
		height = target:GetPivot().Position.Y, caster = caster, target = target, startedAt = now, nextTick = 1,
		totalTicks = math.floor(duration / interval + 1e-9), switchAfter = switchAfter,
		first = firstStepWarcraft, second = secondStepWarcraft, interval = interval, valid = valid, finished = finished, trail = trail })
end
function Service.Reset() table.clear(pushes) end
-- Troops in the lane should not absorb another unit's forced movement.
-- Keep terrain, walls and buildings solid throughout the sweep.
local function clearDistance(root: BasePart, move: Vector3, caster: Model, target: Model): number
	-- A cast ending exactly flush with a wall may report no contact. Probe
	-- through the endpoint so the next tick never starts inside the wall.
	local distance = move.Magnitude
	if distance < 1e-6 then return 0 end
	local padding = .01
	local sweep = move.Unit * (distance + padding)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {caster, target}
	params.RespectCanCollide = true
	while true do
		local hit = workspace:Blockcast(root.CFrame, root.Size, sweep, params)
		if not hit then return distance end
		local actor = hit.Instance:FindFirstAncestorOfClass("Model")
		while actor and actor:GetAttribute("EntityKind") == nil do
			actor = actor:FindFirstAncestorOfClass("Model")
		end
		local kind = if actor then actor:GetAttribute("EntityKind") else nil
		if actor and (kind == "Hero" or kind == "Minion" or kind == "Summon") then
			params:AddToFilter(actor)
		else
			return math.clamp(hit.Distance - padding, 0, distance)
		end
	end
end
function Service.Step(caster: Model,target: Model,direction: Vector3,distance: number)
	local root=target:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local move=direction*Units.toStuds(distance)
	target:PivotTo(target:GetPivot()+direction*clearDistance(root,move,caster,target))
end
function Service.Update(now: number)
	for index = #pushes, 1, -1 do
		local push = pushes[index]
		local root = push.target:FindFirstChild("HumanoidRootPart")
		local origin = push.caster:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not origin or not origin:IsA("BasePart") or not push.valid() then
			table.remove(pushes, index); continue
		end
		while push.nextTick <= push.totalTicks and push.startedAt + push.nextTick * push.interval <= now do
			local delta = (root.Position - origin.Position) * Vector3.new(1, 0, 1)
			if push.fixedDirection then push.direction=push.fixedDirection elseif delta.Magnitude > .001 then push.direction = delta.Unit end
			local elapsed = push.nextTick * push.interval
			local step = Units.toStuds(if elapsed < push.switchAfter then push.first else push.second)
			if step > 0 then
				local distance = clearDistance(root, push.direction * step, push.caster, push.target)
				local pivot = push.target:GetPivot()
				local humanoid = push.target:FindFirstChildOfClass("Humanoid")
				local lift = 0
				if humanoid and humanoid.Health <= 0 then
					-- Dead lane troops have collision disabled and would fall through the floor mid-flight.
					lift = push.height - pivot.Position.Y
					root.AssemblyLinearVelocity = Vector3.zero
				else
					push.height = pivot.Position.Y
				end
				push.target:PivotTo(pivot + push.direction * distance + Vector3.yAxis * lift)
				if push.trail and elapsed >= push.switchAfter then
					root.CFrame *= CFrame.Angles(0, math.pi * 4 * push.interval, 0)
					if push.nextTick % 6 == 0 then push.trail() end
				end
			end
			push.nextTick += 1
		end
		if push.nextTick > push.totalTicks then table.remove(pushes, index); if push.finished then push.finished() end end
	end
end
return Service
