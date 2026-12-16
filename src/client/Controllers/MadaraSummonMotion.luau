--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local characterPose = require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local dragonMotion = game.ReplicatedStorage.Shared.Combat.WoodDragonMotion
local dragonTag = "MadaraWoodDragon"
local Views=require(script.Parent.NpcViews)
type Rig = {
	root: BasePart, anchor: Part, joints: {Motor6D}, pose: CFrame
}
local rigs: {[Model]: Rig} = {}
local pending: {[Model]: boolean} = {}
local strideLength = 21.67*characterPose.clip("Run").length
local function bind(model: Model): Rig?
	local root = model.PrimaryPart
	if not root or not model:IsDescendantOf(workspace) then return nil end
	local joints=require(dragonMotion).joints(model)
	if not joints then return nil end
	-- Only cosmetic joints move to this client-owned anchor. The combat root stays authoritative.
	local anchor = Instance.new("Part")
	anchor.Name = "SummonVisualRoot"
	anchor.Size = Vector3.one*.1
	anchor.Transparency,anchor.Anchored,anchor.CanCollide,anchor.CanTouch,anchor.CanQuery = 1,true,false,false,false
	anchor.CFrame = root.CFrame
	anchor.Parent = model
	for _,joint in joints do joint.Part0 = anchor end
	return {root=root,anchor=anchor,joints=joints,pose=root.CFrame}
end
local function remove(item:Instance)
	if not item:IsA("Model") then return end
	pending[item] = nil
	local rig = rigs[item]
	if not rig then return end
	for _,joint in rig.joints do
		if joint.Parent and joint.Part0==rig.anchor then joint.Part0=rig.root end
	end
	rig.anchor:Destroy()
	rigs[item] = nil
end
local function start()
	do
		local tag=dragonTag
		local function add(item:Instance)
			if item:IsA("Model") then pending[item] = true end
		end
		Collection:GetInstanceAddedSignal(tag):Connect(add)
		Collection:GetInstanceRemovedSignal(tag):Connect(remove)
		for _,item in Collection:GetTagged(tag) do add(item) end
	end
	Run.PreSimulation:Connect(function()
		for model in pending do
			local rig = bind(model)
			if rig then rigs[model]=rig;pending[model]=nil end
		end
		local now=workspace:GetServerTimeNow()
		for model,rig in rigs do
			require(dragonMotion).animate(model,rig.joints,now)
		end
	end)
	Run.PreRender:Connect(function(dt)
		for _,rig in rigs do
			local target = rig.root.CFrame
			local delta = target.Position-rig.pose.Position
			rig.pose = if delta.Magnitude>14 or dt>.25 then target else rig.pose:Lerp(target,1-math.exp(-19*dt))
			rig.anchor.CFrame = rig.pose
		end
	end)
end
return {Start=start, gait=function(model:Model):(number, number)
	return Views.gait(model,strideLength)
end}
