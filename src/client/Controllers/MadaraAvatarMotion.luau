--!strict
local Encoding = game:GetService("EncodingService")
local library = script.Parent:WaitForChild("MadaraAvatarClips")
local Views = require(script.Parent.NpcViews)
local Motion = {}
type Frames = {{CFrame}}
type Clips = {idle: Frames, run: Frames?, strikes: {Frames}, contacts: {number}}
type Rig = {joints: {Motor6D}, clips: Clips, position: Vector3, stride: number, movement: number}
local clipsByForm: {[string]: Clips} = {}
local rigs: {[Instance]: Rig} = {}
local samples = 25

local function decode(source: Instance, name: string): Frames
	local bytes = Encoding:Base64Decode(buffer.fromstring((source:WaitForChild(name) :: StringValue).Value))
	local count = buffer.len(bytes)/(samples*24)
	local frames: Frames = {}
	for frame=0,samples-1 do
		local row: {CFrame} = {}
		for bone=0,count-1 do
			local offset = (frame*count+bone)*24
			local function n(k: number): number
				return buffer.readi16(bytes,offset+k*2)/(if k<3 then 256 else 10000)
			end
			row[bone+1] = CFrame.new(n(0),n(1),n(2),n(3),n(4),n(5),n(6),n(7),n(8),n(9),n(10),n(11)):Orthonormalize()
		end
		frames[frame+1] = row
	end
	return frames
end

local function bind(folder: Instance, root: BasePart, form: number): Rig?
	local name = if form==3 then "Perfect" else "Susanoo"
	local clips = clipsByForm[name]
	if not clips then
		local source = library:WaitForChild(name)
		clips = {idle=decode(source,"Idle"),run=if form==3 then decode(source,"Run") else nil,
			strikes={decode(source,"Strike1"),decode(source,"Strike2")},
			contacts={(source:WaitForChild("Strike1Contact") :: NumberValue).Value,
				(source:WaitForChild("Strike2Contact") :: NumberValue).Value}}
		clipsByForm[name] = clips
	end
	local joints: {Motor6D} = {}
	for i=1,#clips.idle[1] do
		local driver = folder:FindFirstChild(name..(i-1))
		local joint = if driver then driver:FindFirstChild("AvatarJoint") else nil
		if not joint or not joint:IsA("Motor6D") or not joint.Part1 then return nil end
		joints[i] = joint
	end
	local rig = {joints=joints,clips=clips,position=root.Position,stride=0,movement=0}
	rigs[folder] = rig
	folder.Destroying:Once(function() rigs[folder]=nil end)
	return rig
end

local function sample(frames: Frames, t: number, bone: number): CFrame
	local index = math.clamp(t,0,1)*(#frames-1)
	local left = math.floor(index)+1
	return frames[left][bone]:Lerp(frames[math.min(#frames,left+1)][bone],index%1)
end

function Motion.update(model: Model, now: number, dt: number)
	local form = model:GetAttribute("MadaraForm")
	local folder = Views.get(model):FindFirstChild("MadaraAvatar")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not folder or folder:GetAttribute("AvatarForm")~=form or not root or not root:IsA("BasePart") then return end
	local rig = rigs[folder] or bind(folder,root,form :: number)
	if not rig then return end

	if model:HasTag("MadaraWoodClone") then
		local speed,phase=Views.gait(model,15)
		rig.stride,rig.movement=phase,math.clamp(speed/12,0,1)
	else
		local distance = ((root.Position-rig.position)*Vector3.new(1,0,1)).Magnitude
		rig.position = root.Position
		if distance>6 then distance=0 end
		rig.stride = (rig.stride+distance/15)%1
		rig.movement += (math.clamp(distance/math.max(.001,dt*12),0,1)-rig.movement)*(1-math.exp(-dt*12))
	end

	local start = (model:GetAttribute("CombatLastAttackAt") or 0) :: number
	local hit = (model:GetAttribute("CombatAttackHitAt") or 0) :: number
	local finish = (model:GetAttribute("CombatAttackEndsAt") or 0) :: number
	local variant = 1+(((model:GetAttribute("CombatAttackSerial") or 0) :: number)+1)%2
	local castAt = (model:GetAttribute("MadaraAvatarCastAt") or 0) :: number
	if castAt>start then
		local cleave = model:GetAttribute("MadaraAvatarCast")=="SwordCleave"
		start,hit,finish = castAt,castAt+(if cleave then .5 else .4),castAt+(if cleave then .95 else .8)
		variant = if cleave then 2 else 1
	end
	local t, weight = 0,0
	if now>=start and now<finish and hit>start then
		local contact = rig.clips.contacts[variant]
		if now<hit then t=contact*math.clamp((now-start)/(hit-start),0,1)
		else t=contact+(1-contact)*math.clamp((now-hit)/math.max(.001,finish-hit),0,1) end
		weight=math.min(1,(now-start)/math.max(.001,(hit-start)*.35),(finish-now)/math.max(.001,(finish-hit)*.4))
	end
	local idlePhase = (now/(if form==3 then 2 else 2.6))%1
	local sway = if form==2 then CFrame.Angles(0,0,math.sin(rig.stride*2*math.pi)*.05*rig.movement) else CFrame.identity
	for i,joint in rig.joints do
		local pose = sample(rig.clips.idle,idlePhase,i)
		if rig.clips.run and rig.movement>.001 then
			pose=pose:Lerp(sample(rig.clips.run,rig.stride,i),rig.movement)
		elseif form==2 then
			pose=joint.C0:Inverse()*sway*joint.C0*pose
		end
		if weight>0 then pose=pose:Lerp(sample(rig.clips.strikes[variant],t,i),weight) end
		joint.Transform=pose
	end
end
return Motion
