--!strict
-- Studio LocalScript, before NpcMatch.server (Cycles=1, Gather=false).
-- Exercise a full layer of chakra particles on the same 30 clones, regardless
-- of hero progression. The override is local to the test client.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient())
local stats = game:GetService("Stats")
local pack = assert(workspace:WaitForChild("HeroSummons",60))
local expected = require(game.ReplicatedStorage.Shared.Abilities.NarutoDefinitions).Clones.MassCount
local deadline = os.clock() + 60
local clones: {Model} = {}
local original: {[Model]:any} = {}
repeat
	task.wait(.1)
	table.clear(clones)
	for _, m in pack:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("NativeNarutoClone") then table.insert(clones, m) end
	end
	assert(os.clock() < deadline, "No full cast")
until #clones == expected
local views = workspace:WaitForChild("LocalNpcViews")
local fx = workspace:WaitForChild("LocalHeroVFX")
local offset = Vector3.zero
local function sample(label: string, shift: number)
	offset = Vector3.xAxis * shift
	task.wait(1)
	local frames = {}
	local start = os.clock()
	repeat
		table.insert(frames, run.PreRender:Wait()*1000)
	until os.clock()-start > 2
	table.sort(frames)
	local streams = 0
	for _, obj in fx:GetDescendants() do
		if obj.Name == "ChakraStream" then streams += 1 end
	end
	local bodies = 0
	for _, m in clones do if m.Parent then bodies += 1 end end
	local result = string.format("bodies=%d views=%d streams=%d frames=%d p50=%.2f p95=%.2f p99=%.2f MB=%.1f",
		bodies,#views:GetChildren(),streams,#frames,frames[math.ceil(#frames*.5)],frames[math.ceil(#frames*.95)],
		frames[math.ceil(#frames*.99)],stats:GetTotalMemoryUsageMb())
	script:SetAttribute(label,result)
	print(label,result)
	assert(bodies == expected)
end
local ok, message = pcall(function()
	for _, m in clones do
		original[m] = m:GetAttribute("KcmActive")
		m:SetAttribute("KcmActive", true)
	end
	-- CameraController writes a new CFrame every frame. Preserve its Focus
	-- exactly as Alt does and move only the rendered window.
	run:BindToRenderStep("CameraLoad", Enum.RenderPriority.Camera.Value+2, function()
		local camera = workspace.CurrentCamera
		if camera then camera.CFrame += offset end
	end)
	sample("Home",0)
	sample("Scout",require(game.ReplicatedStorage.Shared.Config.CameraConfig).ScoutRange)
	sample("Return",0)
end)
run:UnbindFromRenderStep("CameraLoad")
for _,m in clones do if m.Parent then m:SetAttribute("KcmActive",original[m]) end end
assert(ok,tostring(message))
task.wait(12)
script:SetAttribute("AfterExpiry",#views:GetChildren())
