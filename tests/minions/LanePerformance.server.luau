--!nocheck
-- Isolated Studio fixture only. High HP keeps both sides active for 20 seconds.
-- "changes" counts presentation mutations, not network packets or bytes.
-- Compare peak per-frame AI cost separately from total work per cycle.
local Run = game:GetService("RunService")
assert(Run:IsStudio() and workspace:GetAttribute("DeveloperSoloMode"))
local services = game.ServerScriptService.Server.Services
local Match = require(services.MatchService)
local AI = require(services.MinionAIService)
local Spawn = require(services.MinionSpawnerService)
local state
local deadline = os.clock() + 40
repeat
	task.wait(.1)
	state = Match.GetState()
	assert(os.clock() < deadline, "No solo match")
until state and state.phase == "InProgress"
state.nextWaveAt = workspace:GetServerTimeNow() + 10000
local shots, changes = 0, 0
local times, frames, peaks, connections = {}, {}, {}, {}
local function record(model)
	table.insert(connections, model.AttributeChanged:Connect(function(key)
		if key == "MinionAim" or key == "MinionNextAttackAt" or key == "MinionAttackAt"
			or key == "MinionBackhand" or key == "MinionAttackDelay" then changes += 1 end
	end))
	table.insert(connections, model.ChildAdded:Connect(function(obj)
		if obj.Name ~= "MinionAimTarget" then return end
		changes += 1
		table.insert(connections, obj.Changed:Connect(function() changes += 1 end))
	end))
end
for i = 1, 18 do
	for _, lane in {"Top", "Mid", "Bottom"} do
		for _, id in {"Blue", "Red"} do
			local model = assert(Spawn.Spawn(id, lane, if i%4 == 0 then "Ranged" else "Melee", i))
			local unit = AI.GetAll()[model]
			local mid = math.ceil(#unit.route/2)
			local p = unit.route[mid]
			local along = ((unit.route[mid-1]-p)*Vector3.new(1,0,1)).Unit
			local side = Vector3.new(-along.Z,0,along.X)
			local dest = p + along*(12+math.floor((i-1)/3)*5) + side*((i-1)%3-1)*4.6
			model:PivotTo(CFrame.lookAlong(dest,-along))
			unit.lastPosition = unit.root.Position
			unit.humanoid.MaxHealth = 10000
			unit.humanoid.Health = 10000
			record(model)
		end
	end
end
assert(AI.GetCount() == 108)
table.insert(connections, AI.Shot.Event:Connect(function() shots += 1 end))
table.insert(connections, workspace:GetAttributeChangedSignal("SurvivalAIUpdateMs"):Connect(function()
	local ms = workspace:GetAttribute("SurvivalAIUpdateMs")
	table.insert(peaks, services.MatchService:GetAttribute("PeakAIFrameMs") or ms)
	table.insert(times, ms)
end))
local function summary(samples)
	local sorted = table.clone(samples)
	table.sort(sorted)
	local sum = 0
	for _, value in sorted do sum += value end
	return {n=#sorted, mean=sum/math.max(1,#sorted), p50=sorted[math.ceil(#sorted*.5)],
		p95=sorted[math.ceil(#sorted*.95)], max=sorted[#sorted]}
end
for i = 1, 4 do
	local start = os.clock()
	repeat
		local dt = Run.Heartbeat:Wait()
		table.insert(frames,dt*1000)
	until os.clock()-start >= 5
	local atk,moving = 0,0
	for _,unit in AI.GetAll() do
		if unit.mode == "Attacking" then atk += 1 elseif unit.mode == "Moving" then moving += 1 end
	end
	local report = game.HttpService:JSONEncode({alive=AI.GetCount(),atk=atk,moving=moving,
		shots=shots,changes=changes,peak=summary(peaks),ai=summary(times),frame=summary(frames)})
	workspace:SetAttribute("LaneProbe"..i, report)
	print("[LanePerformance]", i*5, report)
end
for _, connection in connections do connection:Disconnect() end
assert(shots > 0 and #times > 0, "No active combat samples")
