--!strict
local Appearance=require(script.Parent.MinionAppearance)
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
local folder = workspace:WaitForChild("NPCs"):WaitForChild("SurvivalMinions")
local deadline = os.clock() + 15
repeat
	task.wait(.1)
	local ready = #folder:GetChildren() == 4
	for _, model in folder:GetChildren() do
		if not Appearance.Skin(model :: Model) then ready = false end
	end
until ready or os.clock() > deadline
assert(#folder:GetChildren() == 4, "missing visual fixtures")
for _, model in folder:GetChildren() do
	local kind = model:GetAttribute("MinionType")
	local cosmetics = Appearance.Skin(model :: Model) :: Folder
	assert(#cosmetics:GetChildren() <= 18, "bounded primitive budget")
	for _, part in cosmetics:GetChildren() do
		assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery and part.Massless, "cosmetic cannot alter combat/physics")
	end
	if kind == "Ranged" then
		local pull = Appearance.Pull(model :: Model)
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
-- While the observer is in Kamui, keeping the lens on the wave must not
-- give vision. A living allied wave in the same round reveals it again.
local viewer=game:GetService("Players").LocalPlayer
local hero=viewer.Character or viewer.CharacterAdded:Wait()
local state=game:GetService("ReplicatedStorage"):WaitForChild("SurvivalState")
local function verify(revealed: boolean)
	local untilAt=os.clock()+2
	repeat
		task.wait(.05)
		local count=0
		for _,item in folder:GetChildren() do
			if item:IsA("Model") and item:GetAttribute("TeamId")=="Red" then
				local torso=item:FindFirstChild("Torso") :: BasePart
				if torso.LocalTransparencyModifier==(if revealed then 0 else 1)
					and (Appearance.Skin(item)~=nil)==revealed then count+=1 end
			end
		end
		if count==2 then return end
	until os.clock()>untilAt
	error(if revealed then "allied sight did not restore both rigs" else "enemy body or pooled weapon visible through fog")
end
viewer:SetAttribute("TeamId","Blue")
hero:SetAttribute("TeamId","Blue")
hero:SetAttribute("RoundId",1)
hero:SetAttribute("ObitoRealm",1)
hero:SetAttribute("ObitoDimension",true)
viewer:SetAttribute("KamuiAiming",true)
state:SetAttribute("Phase","InProgress")
for _,item in folder:GetChildren() do
	if item:GetAttribute("TeamId")=="Red" then item:SetAttribute("RoundId",1) end
end
verify(false)
for _,item in folder:GetChildren() do item:SetAttribute("RoundId",1) end
verify(true)
for _,item in folder:GetChildren() do item:SetAttribute("RoundId",nil) end
viewer:SetAttribute("KamuiAiming",nil)
hero:SetAttribute("ObitoRealm",nil)
hero:SetAttribute("ObitoDimension",nil)
hero:SetAttribute("RoundId",nil)
hero:SetAttribute("TeamId",nil)
viewer:SetAttribute("TeamId",nil)
state:SetAttribute("Phase",nil)
print("[MinionVisualClient] PASS local visuals, bow, idempotence, restart and Kamui team sight")
