--!strict
local frames=script.Parent:WaitForChild("MadaraStormMotion")
local encoding=game:GetService("EncodingService")
local Pose={}
Pose.order=string.split((frames:WaitForChild("Order") :: StringValue).Value,",")
local clips:{[string]:{bytes:buffer,length:number,count:number}}={}
function Pose.clip(name:string)
	local cached=clips[name]
	if cached then return cached end
	local item=frames:FindFirstChild(name) :: StringValue
	local duration,encoded=string.match(item.Value,"^([^|]+)|(.+)$")
	local bytes=encoding:Base64Decode(buffer.fromstring(assert(encoded)))
	local clip={bytes=bytes,length=assert(tonumber(duration)),count=buffer.len(bytes)/(24*#Pose.order)}
	clips[name]=clip
	return clip
end
-- The same immutable clip samples drive the hero and all clones.
local poses: {[buffer]: {[number]: CFrame}} = {}
function Pose.frame(bytes:buffer,frame:number,joint:number):CFrame
	local offset=(frame*#Pose.order+joint-1)*24
	local samples = poses[bytes]
	if not samples then
		samples = {}
		poses[bytes] = samples
	end
	local cached = samples[offset]
	if cached then return cached end
	local function n(i:number):number return buffer.readi16(bytes,offset+2*i)/(if i<3 then 1000 else 10000) end
	local pose = CFrame.new(n(0),n(1),n(2),n(3),n(4),n(5),n(6),n(7),n(8),n(9),n(10),n(11)):Orthonormalize()
	samples[offset] = pose
	return pose
end
return Pose
