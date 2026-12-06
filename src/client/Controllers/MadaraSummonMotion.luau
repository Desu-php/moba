--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local characterPose = require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local dragonMotion = game.ReplicatedStorage.Shared.Combat.WoodDragonMotion
local cloneTag, dragonTag = "MadaraWoodClone", "MadaraWoodDragon"
type Rig = {
	root: BasePart, anchor: Part, joints: {Motor6D}, dragon: boolean,
	speed: number, phase: number, pose: CFrame
}
local rigs: {[Model]: Rig} = {}
local pending: {[Model]: boolean} = {}
local strideLength = 21.67*characterPose.clip("Run").length
local function bind(model: Model, dragon: boolean): Rig?
	local root = model.PrimaryPart
	if not root or not model:IsDescendantOf(workspace) then return nil end
	local joints: {Motor6D} = {}
	if dragon then
		local body = require(dragonMotion).joints(model)
		if not body then return nil end
		joints = body
	else
		local folder = model:FindFirstChild("HeroAppearance")
		local mount = if folder then folder:FindFirstChild("AppearanceMount") else nil
		if not mount or not mount:IsA("Motor6D") or not mount.Part1 then return nil end
		table.insert(joints, mount)
	end
	-- Only cosmetic joints move to this client-owned anchor. The combat root stays authoritative.
	local anchor = Instance.new("Part")
	anchor.Name = "SummonVisualRoot"
	anchor.Size = Vector3.one*.1
	anchor.Transparency,anchor.Anchored,anchor.CanCollide,anchor.CanTouch,anchor.CanQuery = 1,true,false,false,false
	anchor.CFrame = root.CFrame
	anchor.Parent = model
	for _,joint in joints do joint.Part0 = anchor end
	return {root=root,anchor=anchor,joints=joints,dragon=dragon,speed=0,phase=0,pose=root.CFrame}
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
	for _,tag in {cloneTag,dragonTag} do
		local function add(item:Instance)
			if item:IsA("Model") then pending[item] = tag==dragonTag end
		end
		Collection:GetInstanceAddedSignal(tag):Connect(add)
		Collection:GetInstanceRemovedSignal(tag):Connect(remove)
		for _,item in Collection:GetTagged(tag) do add(item) end
	end
	Run.PreSimulation:Connect(function()
		for model,dragon in pending do
			local rig = bind(model,dragon)
			if rig then rigs[model]=rig;pending[model]=nil end
		end
		local now=workspace:GetServerTimeNow()
		for model,rig in rigs do
			if rig.dragon then require(dragonMotion).animate(model,rig.joints,now) end
		end
	end)
	Run.PreRender:Connect(function(dt)
		for _,rig in rigs do
			local target = rig.root.CFrame
			local delta = target.Position-rig.pose.Position
			if delta.Magnitude>14 or dt>.25 then
				rig.pose,rig.speed = target,0
			else
				-- Filter incoming anchored-root snapshots at render frequency, including heading changes.
				local previous = rig.pose.Position
				rig.pose = rig.pose:Lerp(target,1-math.exp(-19*dt))
				local step = rig.pose.Position-previous
				local speed = Vector2.new(step.X,step.Z).Magnitude/math.max(dt,.001)
				rig.speed += (speed-rig.speed)*(1-math.exp(-12*dt))
				if not rig.dragon then rig.phase = (rig.phase + speed*dt/strideLength)%1 end
			end
			rig.anchor.CFrame = rig.pose
		end
	end)
end
return {Start=start, gait=function(model:Model):(number, number)
	local rig=rigs[model]
	if not rig then return 0,0 end
	return rig.speed,rig.phase
end}
