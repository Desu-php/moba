--!strict
type Pose = {[string]: CFrame}
local D = require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local CastMotion = require(script.Parent.CastMotion)
local clip = require(script.Parent.PoseClipBank)(require(script.Parent.NejiClips))
local attacks = {"A", "B", "C"}
local contacts: {[Model]: number} = setmetatable({}, {__mode = "k"}) :: any

local function strike(index: number, t: number, hit: number): Pose
	local peak = if index == 2 then .47 else .6
	local phase = if t < hit then peak*t/hit else peak+(1-peak)*(t-hit)/(1-hit)
	return clip(attacks[index], phase)
end

local function take(id: string, phase: number): Pose
	return assert(CastMotion.sample("Neji", id, phase))
end

-- The server already reports successful field hits. Don't predict a victim
-- or swing at empty ground when the field sends the caster back to centre.
local function fieldHit(m: Model, at: number)
	contacts[m] = math.max(contacts[m] or 0, at)
end

local function sample(m: Model, now: number, _key: string, t: number, serial: number?, contact: number?, attackAt: number): Pose?
	local cast = m:GetAttribute("NejiCast")
	local start = (m:GetAttribute("NejiCastAt") or now) :: number
	local elapsed = math.max(0, now-start)
	if cast == "NejiSpin" then
		local turns = D.spinTurns(elapsed)
		-- The first five frames plant the foot. Only the shoulder sweep loops.
		local frame = if elapsed < .16 then 5*elapsed/.16 else 5+10*((turns-D.spinTurns(.16))%1)
		local pose = take("NejiSpin", frame/15)
		pose.Root = CFrame.Angles(0, turns*math.pi*2, 0) * pose.Root
		return pose
	elseif cast == "Neji64" then
		local pulse = math.min(elapsed/D.Palms.interval, D.Palms.pulses-1)
		return take("Neji64", (pulse%4)/4)
	elseif cast == "Neji128" then
		local at = contacts[m]
		local gap = D.Field.interval
		if at and at >= start+gap*.5 and now >= at and now-at < gap*2/3 then
			local side = (math.round((at-start)/gap)-1)%2
			return take("Neji128", (side+(now-at)/gap)/2)
		end
		local frame = if elapsed < .2 then elapsed*30 else 6+((elapsed-.2)*30)%18
		return take("NejiGuard", frame/24)
	elseif cast == "NejiPalm" or cast == "NejiTwin" then
		-- 0.45 s rounds to 14 frames. Keep the 12th frame at exactly 0.40 s.
		local frame = if elapsed <= .4 then elapsed*30 else 12+2*(elapsed-.4)/(D.Spells[cast].duration-.4)
		return take(cast, frame/14)
	elseif cast == "NejiBurst" then
		return take("NejiBurst", elapsed/D.Spells.NejiBurst.duration)
	end
	local eyeAt = m:GetAttribute("NejiEyeAt")
	if typeof(eyeAt) == "number" and eyeAt >= attackAt and now-eyeAt < .48 then
		return take("NejiEye", (now-eyeAt)/.48)
	end
	if contact and serial then return strike(1+(serial-1)%3, t, contact) end
	return nil
end

return {sample=sample, fieldHit=fieldHit}
