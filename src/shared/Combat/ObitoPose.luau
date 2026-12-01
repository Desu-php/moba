--!strict
local clips=script.Parent:WaitForChild("ObitoWarClips")
local encoding=game:GetService("EncodingService")
local Pose={bones={0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,33,34,35}}
export type Clip={frames:number,length:number}
local cache:{[string]:{clip:Clip, bytes:buffer}}={}
function Pose.clip(name:string):(Clip,buffer)
	local saved=cache[name]
	if saved then return saved.clip,saved.bytes end
	local folder=clips:WaitForChild(name)
	local timing=(folder:WaitForChild("Timing") :: StringValue).Value:split(",")
	local clip={length=assert(tonumber(timing[1])),frames=assert(tonumber(timing[2]))}
	local chunks={}
	local encodedLength=clip.frames*#Pose.bones*32
	for i=0,math.ceil(encodedLength/8000)-1 do
		local value=folder:WaitForChild(string.format("%03d",i)) :: StringValue
		table.insert(chunks,value.Value)
	end
	local bytes=encoding:Base64Decode(buffer.fromstring(table.concat(chunks)))
	cache[name]={clip=clip,bytes=bytes}
	return clip,bytes
end
function Pose.frame(bytes:buffer, frame:number, index:number):CFrame
	local p=((frame*#Pose.bones)+index-1)*24
	local function v(offset:number):number return buffer.readi16(bytes,p+offset) end
	return CFrame.new(v(0)/1000,v(2)/1000,v(4)/1000,v(6)/10000,v(8)/10000,v(10)/10000,
		v(12)/10000,v(14)/10000,v(16)/10000,v(18)/10000,v(20)/10000,v(22)/10000):Orthonormalize()
end
return Pose
