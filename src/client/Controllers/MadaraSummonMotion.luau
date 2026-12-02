--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local Encoding = game:GetService("EncodingService")
local characterPose = require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local clips = script.Parent:WaitForChild("MadaraDragonClips")
local cloneTag, dragonTag = "MadaraWoodClone", "MadaraWoodDragon"
type Rig = {
	root: BasePart, anchor: Part, joints: {Motor6D}, dragon: boolean,
	speed: number, phase: number, pose: CFrame
}
local rigs: {[Model]: Rig} = {}
local pending: {[Model]: boolean} = {}
local function read(name: string): {{CFrame}}
	local raw = Encoding:Base64Decode(buffer.fromstring((clips:WaitForChild(name) :: StringValue).Value))
	local frames: {{CFrame}} = {}
	-- Each Storm sample stores 18 rigid skin groups, in Dragon0..17 order.
	for offset = 0, buffer.len(raw)-1, 18*24 do
		local frame: {CFrame} = {}
		for i=0,17 do
			local function n(k:number):number
				return buffer.readi16(raw,offset+i*24+k*2)/(if k<3 then 1000 else 10000)
			end
			frame[i+1]=CFrame.new(n(0),n(1),n(2),n(3),n(4),n(5),n(6),n(7),n(8),n(9),n(10),n(11)):Orthonormalize()
		end
		table.insert(frames,frame)
	end
	return frames
end
local slither, bite = read("Slither"), read("Bite")
local strideLength = 21.67*characterPose.clip("Run").length
local function bind(model: Model, dragon: boolean): Rig?
	local root = model.PrimaryPart
	if not root or not model:IsDescendantOf(workspace) then return nil end
	local joints: {Motor6D} = {}
	if dragon then
		for i=0,#slither[1]-1 do
			local part = model:FindFirstChild("Dragon"..i)
			local joint = if part then part:FindFirstChild("DragonJoint") else nil
			if not joint or not joint:IsA("Motor6D") or not joint.Part1 then return nil end
			table.insert(joints,joint)
		end
	else
		local folder = model:FindFirstChild("HeroAppearance")
		if not folder then return nil end
		for _,id in characterPose.order do
			local bone = folder:FindFirstChild("Bone"..id)
			local joint = if bone then bone:FindFirstChild("StormJoint") else nil
			if not joint or not joint:IsA("Motor6D") or not joint.Part1 then return nil end
			table.insert(joints,joint)
		end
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
local function sample(frames:{{CFrame}}, phase:number, index:number):CFrame
	local cursor = math.clamp(phase,0,1)*(#frames-1)
	local left = math.floor(cursor)+1
	return frames[left][index]:Lerp(frames[math.min(left+1,#frames)][index],cursor%1)
end
local function animateDragon(model:Model,rig:Rig,dt:number,now:number)
	local stride = math.clamp(rig.speed/21.67,0,1.4)
	rig.phase = (rig.phase + dt*(.19+.64*stride))%1
	local at = model:GetAttribute("DragonBiteAt")
	local attack = if typeof(at)=="number" then math.clamp((now-at)/.65,0,1) else 1
	local weight = math.sin(attack*math.pi)
	for i,joint in rig.joints do
		local pose = sample(slither,rig.phase,i)
		if attack<1 then
			-- Advance the head into the bite and let the impulse taper along the spine.
			local reach = math.exp(-math.max(0,joint.C0.Z)*.19)*weight
			pose = CFrame.new(0,.32*reach,-1.25*reach)*pose*CFrame.identity:Lerp(sample(bite,attack,i),weight)
		end
		joint.Transform = pose
	end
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
	Run.PreSimulation:Connect(function(dt)
		for model,dragon in pending do
			local rig = bind(model,dragon)
			if rig then rigs[model]=rig;pending[model]=nil end
		end
		local now=workspace:GetServerTimeNow()
		for model,rig in rigs do
			if rig.dragon then animateDragon(model,rig,dt,now) end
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
