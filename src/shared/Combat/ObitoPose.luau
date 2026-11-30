--!strict
local data=require("./ObitoWarClips")
local encoding=game:GetService("EncodingService")
local decoded:{[string]:buffer}={}
local Pose={bones=data.bones}
export type Clip={frames:number,length:number,data:string}
local clips=data.clips :: {[string]:Clip}
function Pose.clip(name:string):(Clip,buffer)
	local clip=clips[name]
	if not decoded[name] then decoded[name]=encoding:Base64Decode(buffer.fromstring(clip.data)) end
	return clip,decoded[name]
end
function Pose.frame(bytes:buffer, frame:number, index:number):CFrame
	local p=((frame*#data.bones)+index-1)*24
	local function v(offset:number):number return buffer.readi16(bytes,p+offset) end
	return CFrame.new(v(0)/1000,v(2)/1000,v(4)/1000,v(6)/10000,v(8)/10000,v(10)/10000,
		v(12)/10000,v(14)/10000,v(16)/10000,v(18)/10000,v(20)/10000,v(22)/10000):Orthonormalize()
end
return Pose
