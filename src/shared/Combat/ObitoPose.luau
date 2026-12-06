--!strict
local techniques = script.Parent:WaitForChild("Obito3obtCastClips")
local legacy = script.Parent:WaitForChild("ObitoWarClips")
local movement = script.Parent:WaitForChild("Obito3obtClips")
local encoding = game:GetService("EncodingService")
local Pose = {
	bones = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,33,34,35},
	joints = (movement:WaitForChild("JointOrder") :: StringValue).Value:split(","),
}
export type Clip = {frames: number, length: number, native: boolean, tracks: number, contact: number?, sustain: number?, bytes: buffer}
local cache: {[string]: Clip} = {}

function Pose.clip(name: string): Clip
	local cached = cache[name]
	if cached then return cached end
	local technique = string.sub(name, 1, 4) == "Cast"
	local native = technique or name == "Idle" or name == "Run" or string.sub(name, 1, 6) == "Strike"
	local folder = (if technique then techniques elseif native then movement else legacy):WaitForChild(name)
	local timing = (folder:WaitForChild("Timing") :: StringValue).Value:split(",")
	local frames = assert(tonumber(timing[2]))
	local tracks = if native then #Pose.joints else #Pose.bones
	local blocks = {}
	for i = 0, math.ceil(frames * tracks * 32 / 8000) - 1 do
		table.insert(blocks, (folder:WaitForChild(string.format("%03d", i)) :: StringValue).Value)
	end
	local contact = folder:FindFirstChild("ContactFrame") :: StringValue?
	local sustain = folder:FindFirstChild("SustainFrame") :: StringValue?
	local clip: Clip = {frames = frames, length = assert(tonumber(timing[1])), native = native, tracks = tracks,
		contact = if contact then tonumber(contact.Value) else nil,
		sustain = if sustain then tonumber(sustain.Value) else nil,
		bytes = encoding:Base64Decode(buffer.fromstring(table.concat(blocks)))}
	cache[name] = clip
	return clip
end

function Pose.frame(clip: Clip, frame: number, index: number): CFrame
	local p = (frame * clip.tracks + index - 1) * 24
	local function v(offset: number): number return buffer.readi16(clip.bytes, p + offset) end
	return CFrame.new(v(0)/1000,v(2)/1000,v(4)/1000,v(6)/10000,v(8)/10000,v(10)/10000,
		v(12)/10000,v(14)/10000,v(16)/10000,v(18)/10000,v(20)/10000,v(22)/10000):Orthonormalize()
end
return Pose
