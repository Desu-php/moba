--!strict
local Encoding = game:GetService("EncodingService")
local clips = script.Parent:WaitForChild("MadaraDragonClips")
local Motion = {}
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
local function sample(frames:{{CFrame}}, phase:number, index:number):CFrame
	local cursor = math.clamp(phase,0,1)*(#frames-1)
	local left = math.floor(cursor)+1
	return frames[left][index]:Lerp(frames[math.min(left+1,#frames)][index],cursor%1)
end

function Motion.joints(model: Model): {Motor6D}?
	local joints = {}
	for i = 0, #slither[1]-1 do
		local part = model:FindFirstChild("Dragon"..i)
		local joint = if part then part:FindFirstChild("DragonJoint") else nil
		if not joint or not joint:IsA("Motor6D") or not joint.Part1 then return nil end
		table.insert(joints, joint)
	end
	return joints
end

-- Anchor the cycle at each speed change so the client skin and server hurtboxes stay in phase.
function Motion.phase(model: Model, now: number): number
	local start = model:GetAttribute("DragonStrideAt") or now
	local phase = model:GetAttribute("DragonStridePhase") or 0
	return (phase + (now - start) * (if model:GetAttribute("SummonMoving") then .83 else .19)) % 1
end

function Motion.animate(model: Model, joints: {Motor6D}, now: number)
	local phase = Motion.phase(model, now)
	local at = model:GetAttribute("DragonBiteAt")
	local attack = if typeof(at)=="number" then math.clamp((now-at)/.65,0,1) else 1
	local weight = math.sin(attack*math.pi)
	for i,joint in joints do
		local pose = sample(slither,phase,i)
		if attack<1 then
			-- Advance the head into the bite and let the impulse taper along the spine.
			local reach = math.exp(-math.max(0,joint.C0.Z)*.19)*weight
			pose = CFrame.new(0,.32*reach,-1.25*reach)*pose*CFrame.identity:Lerp(sample(bite,attack,i),weight)
		end
		joint.Transform = pose
	end
end
return Motion
