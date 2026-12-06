--!strict
local Visual = require(script.Parent.ObitoRigVisual)
local Pose = require(game.ReplicatedStorage.Shared.Combat.ObitoPose)

local hipPivot = Vector3.new(0, .49, 0)
type Joint = {motor: Motor6D, bone: number, native: number, parent: string, child: string,
	pivot: CFrame, bind: CFrame, sample: CFrame, previous: CFrame, displayed: CFrame}
type Rig = {joints: {Joint}, visuals: {BasePart}, rotations: {[string]: CFrame}, skin: {Visual.Binding},
	clip: string?, started: number?, changedAt: number, blendTime: number}
local rigs: {[Model]: Rig} = {}

local function bind(rig: Model): Rig?
	local joints, visuals = {}, {}
	for _, item in rig:GetDescendants() do
		if item:IsA("Motor6D") then
			local parent, child = item.Part0, item.Part1
			if not parent or not child then return nil end
			local track = child:FindFirstChild("ClipBone")
			local basis = child:FindFirstChild("ClipBasis")
			local index = if track and track:IsA("IntValue") then table.find(Pose.bones, track.Value) else nil
			local native = table.find(Pose.joints, child.Name)
			local rest = parent:GetAttribute("PortraitFrame")
			if not index or not native or typeof(rest) ~= "CFrame" then return nil end
			table.insert(joints, {motor = item, bone = index, native = native, parent = parent.Name, child = child.Name,
				pivot = (rest * item.C0).Rotation, bind = if basis and basis:IsA("CFrameValue") then basis.Value else CFrame.identity,
				sample = CFrame.identity, previous = CFrame.identity, displayed = CFrame.identity})
		elseif item:IsA("BasePart") then
			table.insert(visuals, item)
		end
	end
	if #joints ~= #Pose.joints then return nil end
	local state: Rig = {joints = joints, visuals = visuals, rotations = {}, skin = {}, clip = nil, changedAt = 0, blendTime = 0}
	rigs[rig] = state
	rig.Destroying:Once(function() rigs[rig] = nil end)
	task.defer(function() state.visuals, state.skin = Visual.fit(rig) end)
	return state
end

local Motion = {}
function Motion.apply(rig: Model, name: string, clip: Pose.Clip, frame: number, now: number, fade: number, phased: boolean, started: number?)
	local state = rigs[rig] or bind(rig)
	if not state then return end
	if state.clip ~= name or state.started ~= started then
		state.started = started
		state.blendTime = if state.clip then fade else 0
		state.clip, state.changedAt = name, now
		for _, joint in state.joints do joint.previous = joint.displayed end
	end
	local alpha = if state.blendTime > 0 then math.clamp((now - state.changedAt) / state.blendTime, 0, 1) else 1
	alpha = alpha * alpha * (3 - 2 * alpha)
	local lower = math.floor(frame)
	local upper = math.min(lower + 1, clip.frames - 1)
	local hip = Vector3.zero
	for _, joint in state.joints do
		local index = if clip.native then joint.native else joint.bone
		local sample = Pose.frame(clip, lower, index):Lerp(Pose.frame(clip, upper, index), frame - lower)
		joint.sample = sample
		if not clip.native then
			state.rotations[joint.child] = sample.Rotation * joint.bind
			if joint.child == "LowerTorso" then hip = sample * hipPivot - hipPivot end
		end
	end
	for _, joint in state.joints do
		local target = joint.sample
		if not clip.native then
			local parent = state.rotations[joint.parent] or CFrame.identity
			target = joint.pivot:Inverse() * parent:Inverse() * state.rotations[joint.child] * joint.pivot
			if joint.child == "LowerTorso" then
				local offset: Vector3 = joint.pivot:VectorToObjectSpace(hip)
				target = CFrame.new(offset) * target
			end
		end
		joint.displayed = if alpha == 1 then target else joint.previous:Lerp(target, alpha)
		joint.motor.Transform = joint.displayed
	end
	for _, item in state.visuals do item.LocalTransparencyModifier = if phased then .42 else 0 end
end

-- Motor6D transforms are applied by the engine between PreSimulation and PostSimulation.
function Motion.updateSkins()
	for _, state in rigs do Visual.update(state.skin) end
end
return Motion
