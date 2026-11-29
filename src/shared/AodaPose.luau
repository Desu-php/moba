--!strict
type Frame = {[string]: CFrame}
type Clip = {duration: number, frames: {Frame}}
local Clips: {[string]: Clip} = require(script.Parent.AodaClips) :: any
local Pose = {}

function Pose.sample(model: Model, now: number, scale: number): (Frame, Frame, number, number)
	local stun = (model:GetAttribute("CombatStunUntil") or 0) :: number
	local sleep = (model:GetAttribute("SleepUntil") or 0) :: number
	local controlled = math.max(stun, sleep) > now
	local strike = now - ((model:GetAttribute("AodaStrikeAt") or -100) :: number)
	local clip = if not controlled and model:GetAttribute("SummonMoving") then Clips.Slither else Clips.Idle
	local age = now % clip.duration
	local reach = 1
	if not controlled and ((model:GetAttribute("AodaConstrictUntil") or 0) :: number) > now then
		clip = Clips.Coil
		age = now % clip.duration
	elseif not controlled and strike >= 0 and strike < Clips.Bite.duration then
		clip = Clips.Bite
		age = strike
		local distance = (model:GetAttribute("AodaStrikeDistance") or 11.4 * scale) :: number
		reach = math.clamp((distance / scale - 3.4) / 8, .12, 2.1)
	end
	local frame = age / clip.duration * (#clip.frames - 1)
	local index = math.floor(frame) + 1
	return clip.frames[index], clip.frames[math.min(index + 1, #clip.frames)], frame % 1, reach
end

function Pose.transform(name: string, a: CFrame, b: CFrame, alpha: number, reach: number, scale: number): CFrame
	local pose = a:Lerp(b, alpha)
	local position = pose.Position * scale
	if reach ~= 1 and (name == "Head" or string.sub(name, 1, 5) == "Spine") then
		position *= Vector3.new(1, reach, 1)
	end
	return CFrame.new(position) * pose.Rotation
end

return Pose
