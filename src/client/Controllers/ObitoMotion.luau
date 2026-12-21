--!strict
-- Pre-retargeted attacks and techniques. The shared controller owns the body,
-- stride, prediction, hit reactions and blending, including the Kamui copy.
local data = require(script.Parent.ObitoClips)
local clip = require(script.Parent.PoseClipBank)(data)
local Wood = require(script.Parent.ObitoWoodVisual)
local Motion = {}
local warmed = false
local contacts = {7 / 44, 10 / 38, 6 / 32}

function Motion.sample(key: string, progress: number, duration: number, serial: number?, contact: number?)
	if not warmed then warmed = true; task.defer(Wood.preload) end
	if serial and contact then
		local index = (serial - 1) % #contacts + 1
		local hit = math.clamp(contact, .01, .99)
		local peak = contacts[index]
		local phase = if progress < hit then peak * progress / hit
			else peak + (1 - peak) * (progress - hit) / (1 - hit)
		-- Third strike is a high kick. Its support leg must stay planted.
		return clip("Strike" .. index, phase), index == 3
	end
	if key:sub(1, 4) ~= "Cast" or not (data :: any)[key] then return nil, false end
	if key == "CastHold" then
		local windup = math.min(.5, (16 / 45) / math.max(.001, duration))
		local sustain = 16 / 27
		progress = if progress < windup then sustain * progress / windup
			else sustain + (1 - sustain) * (progress - windup) / (1 - windup)
	end
	return clip(key, progress), false
end

return Motion
