--!strict
local Visual = require(script.Parent.ObitoRigVisual)
local Pose = require(game.ReplicatedStorage.Shared.Combat.ObitoPose)

local hipPivot = Vector3.new(0, .49, 0)
type Joint = { motor: Motor6D, bone: number, parent: string, child: string, pivot: CFrame, bind: CFrame }
type Rig = { joints: {Joint}, visuals: {BasePart}, rotations: {[string]: CFrame}, skin: {Visual.Binding} }
local rigs: {[Model]: Rig} = {}

local function bind(rig: Model): Rig?
	local joints, visuals = {}, {}
	for _, item in rig:GetDescendants() do
		if item:IsA("Motor6D") then
			local parent, child = item.Part0, item.Part1
			if not parent or not child then continue end
			local track = child:FindFirstChild("ClipBone")
			local basis = child:FindFirstChild("ClipBasis")
			local index = if track and track:IsA("IntValue") then table.find(Pose.bones, track.Value) else nil
			local rest = parent:GetAttribute("PortraitFrame")
			if index and typeof(rest) == "CFrame" then
				table.insert(joints, {motor = item, bone = index, parent = parent.Name, child = child.Name,
					pivot = (rest * item.C0).Rotation, bind = if basis and basis:IsA("CFrameValue") then basis.Value else CFrame.identity})
			end
		elseif item:IsA("BasePart") then
			table.insert(visuals, item)
		end
	end
	if #joints ~= #rig:GetChildren() - 1 then return nil end
	local state: Rig = {joints = joints, visuals = visuals, rotations = {}, skin = {}}
	rigs[rig] = state
	rig.Destroying:Once(function() rigs[rig] = nil end)
	task.defer(function()
		state.visuals, state.skin = Visual.fit(rig)
	end)
	return state
end

local Retarget = {}
function Retarget.apply(rig: Model, bytes: buffer, frame: number, count: number, phased: boolean)
	local state = rigs[rig] or bind(rig)
	if not state then return end
	local lower = math.floor(frame)
	local upper = math.min(lower + 1, count - 1)
	local hip = Vector3.zero
	for _, joint in state.joints do
		local sample = Pose.frame(bytes, lower, joint.bone):Lerp(Pose.frame(bytes, upper, joint.bone), frame - lower)
		state.rotations[joint.child] = sample.Rotation * joint.bind
		if joint.child == "LowerTorso" then hip = sample * hipPivot - hipPivot end
	end
	for _, joint in state.joints do
		local parent = state.rotations[joint.parent] or CFrame.identity
		local relative = parent:Inverse() * state.rotations[joint.child]
		local rotation = joint.pivot:Inverse() * relative * joint.pivot
		joint.motor.Transform = if joint.child == "LowerTorso"
			then CFrame.new((joint.pivot:VectorToObjectSpace(hip) :: Vector3)) * rotation else rotation
	end
	Visual.update(state.skin)
	for _, item in state.visuals do
		item.LocalTransparencyModifier = if phased then .42 else 0
	end
end
return Retarget
