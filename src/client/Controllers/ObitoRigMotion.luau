--!strict
local localFade=require(script.Parent.HeroAppearanceTransition).localFade
local bones: {[string]: number} = {
	LowerTorso = 0, UpperTorso = 1, Head = 29,
	RightUpperArm = 3, RightLowerArm = 28, RightHand = 4,
	LeftUpperArm = 6, LeftLowerArm = 7, LeftHand = 8,
	RightUpperLeg = 10, RightLowerLeg = 11, RightFoot = 12,
	LeftUpperLeg = 14, LeftLowerLeg = 15, LeftFoot = 16,
}
local Pose = require(game.ReplicatedStorage.Shared.Combat.ObitoPose)

local hipPivot = Vector3.new(0, .49, 0)
type Joint = {motor: Motor6D, bone: number, native: number, parent: string, child: string,
	pivot: CFrame, bind: CFrame, nativeBind: CFrame, sample: CFrame, previous: CFrame, displayed: CFrame}
type Rig = {joints: {Joint}, visuals: {BasePart | Decal}, rotations: {[string]: CFrame},
	clip: string?, started: number?, changedAt: number, blendTime: number}
local rigs: {[Model]: Rig} = {}

local function bind(rig: Model): Rig?
	local joints, visuals = {}, {}
	for _, item in rig:GetDescendants() do
		if item:IsA("Motor6D") then
			local parent, child = item.Part0, item.Part1
			if not parent or not child then return nil end
			local index = table.find(Pose.bones, bones[child.Name])
			local native = table.find(Pose.joints, child.Name)
			local rest = parent:GetAttribute("PortraitFrame")
			if not index or not native or typeof(rest) ~= "CFrame" then return nil end
			local side = if child.Name:find("Arm") or child.Name:find("Hand") then
				(if child.Name:sub(1,5) == "Right" then 1 else -1) else 0
			table.insert(joints, {motor = item, bone = index, native = native, parent = parent.Name, child = child.Name,
				pivot = (rest * item.C0).Rotation, bind = CFrame.Angles(0, 0, side * math.pi / 2), nativeBind = CFrame.Angles(0, 0, side * math.pi / 4),
				sample = CFrame.identity, previous = CFrame.identity, displayed = CFrame.identity})
		elseif item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(visuals, item)
		end
	end
	if #joints ~= 15 then return nil end
	local state: Rig = {joints = joints, visuals = visuals, rotations = {}, clip = nil, changedAt = 0, blendTime = 0}
	rigs[rig] = state
	rig.Destroying:Once(function() rigs[rig] = nil end)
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
		if clip.native then
			local parentBasis = if joint.parent:find("Arm") then joint.nativeBind else CFrame.identity
			target = parentBasis:Inverse() * joint.sample.Rotation * joint.nativeBind
			if joint.child == "LowerTorso" then target = CFrame.new(joint.sample.Position) * target end
		else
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
	for _, item in state.visuals do localFade(item,if phased then .42 else 0) end
end

return Motion
