--!strict
local Motion = require(script.Parent:WaitForChild("MinionMotionController"))
Motion.Start()
local camera = workspace.CurrentCamera
if camera then
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 14, -28), Vector3.new(0, 3, 0))
end
-- Verify controller stop restores motors and can be restarted during the full-cap batches.
task.wait(.6)
Motion.Stop()
for _, item in workspace:GetDescendants() do
	if item:IsA("Motor6D") and item:IsDescendantOf(workspace:WaitForChild("NPCs")) then
		assert(item.Transform == CFrame.identity, "stopped minion controller retained a pose")
	end
end
Motion.Start()
local folder = workspace.NPCs.SurvivalMinions
local deadline = os.clock() + 15
repeat
	task.wait(.1)
	local ready = #folder:GetChildren() == 4
	for _, model in folder:GetChildren() do
		if not model:FindFirstChild("MinionCosmetics") then ready = false end
	end
until ready or os.clock() > deadline
assert(#folder:GetChildren() == 4, "missing visual fixtures")
for _, model in folder:GetChildren() do
	local kind = model:GetAttribute("MinionType")
	local cosmetics = model:FindFirstChild("MinionCosmetics") :: Folder
	assert(#cosmetics:GetChildren() <= 18, "bounded primitive budget")
	for _, part in cosmetics:GetChildren() do
		assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery and part.Massless, "cosmetic cannot alter combat/physics")
	end
	if kind == "Ranged" then
		local arm = model:FindFirstChild("Left Arm") :: BasePart
		local pull = arm:FindFirstChild("BowPull")
		local strings = 0
		for _, part in cosmetics:GetChildren() do
			local line = part:FindFirstChild("ChakraString")
			if line and line:IsA("Beam") then
				assert(line.Attachment0 ~= nil and pull ~= nil and line.Attachment1 == pull, "both tips connect to the draw point")
				strings += 1
			end
		end
		assert(strings == 2, "ranged unit has a complete bow")
	end
	local before = #model:GetDescendants()
	assert(require(script.Parent.MinionAppearance).Apply(model :: Model))
	assert(#model:GetDescendants() == before, "duplicate cosmetics")
end
print("[MinionVisualClient] PASS local visuals, bow, idempotence and restart")
