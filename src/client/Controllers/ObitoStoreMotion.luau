--!strict
local Visual = require(script.Parent.ObitoStoreVisual)
local Pose = require(game.ReplicatedStorage.Shared.Combat.ObitoPose)

-- Obito2 has a T-shaped bind pose. The Store rig has its arms at its sides.
local rightArm = CFrame.Angles(0, 0, math.pi / 2)
local leftArm = rightArm:Inverse()
local bones: {[string]: number} = {
	LowerTorso = 0, UpperTorso = 1, Head = 29,
	RightUpperArm = 3, RightLowerArm = 28, RightHand = 4,
	LeftUpperArm = 6, LeftLowerArm = 7, LeftHand = 8,
	RightUpperLeg = 10, RightLowerLeg = 11, RightFoot = 12,
	LeftUpperLeg = 14, LeftLowerLeg = 15, LeftFoot = 16,
}
local armBind: {[string]: CFrame} = {
	RightUpperArm = rightArm, RightLowerArm = rightArm, RightHand = rightArm,
	LeftUpperArm = leftArm, LeftLowerArm = leftArm, LeftHand = leftArm,
}
local hipPivot = Vector3.new(0, .49, 0)
type Joint = { motor: Motor6D, bone: number, parent: string, child: string, pivot: CFrame, bind: CFrame }
type Rig = { joints: {Joint}, visuals: {BasePart | Decal}, rotations: {[string]: CFrame} }
local rigs: {[Model]: Rig} = setmetatable({}, {__mode = "k"}) :: any

local function bind(rig: Model): Rig?
	local joints, visuals = {}, {}
	for _, item in rig:GetDescendants() do
		if item:IsA("Motor6D") then
			local parent, child = item.Part0, item.Part1
			if not parent or not child then continue end
			local index = table.find(Pose.bones, bones[child.Name])
			local rest = parent:GetAttribute("PortraitFrame")
			if index and typeof(rest) == "CFrame" then
				table.insert(joints, {motor = item, bone = index, parent = parent.Name, child = child.Name,
					pivot = (rest * item.C0).Rotation, bind = armBind[child.Name] or CFrame.identity})
			end
		elseif item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(visuals, item)
		end
	end
	if #joints ~= 15 then return nil end
	local state: Rig = {joints = joints, visuals = visuals, rotations = {}}
	rigs[rig] = state
	task.defer(function()
		Visual.fit(rig)
		for _, item in rig:GetDescendants() do
			if item:IsA("BasePart") and item.Name == "StoreSurface" then table.insert(visuals, item) end
		end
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
	for _, item in state.visuals do
		item.LocalTransparencyModifier = if phased then .42 else 0
	end
end
return Retarget
