--!strict
local Controllers = script.Parent:WaitForChild("Client"):WaitForChild("Controllers")
local Views = require(Controllers.NpcViews)
local Motion = require(Controllers.MinionMotionController)
local function skin(model: Model): Folder?
	return Views.get(model):FindFirstChild("MinionCosmetics") :: Folder?
end
Motion.Start()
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
local storage = game:GetService("ReplicatedStorage")
assert(storage:WaitForChild("NpcSkins"):WaitForChild("BaseShinobi",20), "missing skeleton")
local camera = assert(workspace.CurrentCamera)
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = CFrame.lookAt(Vector3.new(1, 7, -27), Vector3.new(0, 3, -3))
camera.Focus = CFrame.new(0,3,-3)
camera.FieldOfView = 43
local deadline = os.clock() + 15
repeat
	task.wait(.1)
	local ready = #folder:GetChildren() == 4
	for _, model in folder:GetChildren() do
		if not skin(model :: Model) then ready = false end
	end
until ready or os.clock() > deadline
assert(#folder:GetChildren() == 4, "missing visual fixtures")
assert(os.clock()<=deadline, "models never entered frame")
local shown: {[Model]:Model} = {}
for _, item in folder:GetChildren() do
	local model = item :: Model
	local rig = Views.get(model)
	shown[model] = rig
	assert(rig~=model and #Views.joints(rig)==15, "missing client R15")
	assert(rig.Name==tostring(model:GetAttribute("MinionVisual"))..tostring(model:GetAttribute("MinionType")), "wrong costume")
	local cosmetics = assert(skin(model))
	assert(#cosmetics:GetChildren() <= (if cosmetics:GetAttribute("Detailed") then 9 else 18), "detail budget")
	local grip = false
	for _,part in cosmetics:GetChildren() do
		assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery and part.Massless)
		if part:GetAttribute("CosmeticBody")=="RightHand" then grip = true end
		assert(not part.Name:match("^Bow") and not part:FindFirstChildOfClass("Beam"), "archery gear")
	end
	if model:GetAttribute("MinionType")=="Ranged" then assert(grip,"missing throwable") end
end
Motion.Stop()
for model,rig in shown do
	assert(Views.get(model)==model and rig.Parent==nil, "held a released visual")
	for _,entry in Views.joints(rig) do assert(entry.joint.Transform==CFrame.identity, "stale pose") end
end
Motion.Start()
task.wait(.35)
for model,rig in shown do assert(Views.get(model)==rig, "failed to reuse a costume") end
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
				if torso.Transparency==1
					and (skin(item)~=nil)==revealed then count+=1 end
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
print("[MinionVisualClient] PASS R15, throwables, pooling, restart and Kamui team sight")
