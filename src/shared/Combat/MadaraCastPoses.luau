--!strict
-- Resolve visual precedence from replicated cast/strike clocks. These keys have
-- no effect on the combat state, the cost of an ability, or its duration.
local Spells = require("../Abilities/MadaraDefinitions").Spells
local SharedCasts = require("./SasukeCastPoses")
local Casts = {}
type Pose = {[string]: {number}}

-- The last cast can remain on the model after its visual has finished. A
-- later strike must suppress that gesture even after the strike has ended.
function Casts.resolve(id: string?, now: number, at: number, busy: number, guard: number, gesture: number, strike: number, swinging: boolean): (string?, number, number)
	local spell = if id then Spells[id] else nil
	if spell and at >= strike and at <= now then
		local key = "MadaraEye"
		local finish: number = at + 1.3
		if spell.line == "MadaraFan" then
			key = "GunbaiGuard"
			finish = guard
		elseif spell.line == "MadaraFire" then
			key = spell.id
			-- The ash persists on the ground after its brief sweeping gesture.
			finish = if id == "AshConceal" then at + 1.05 else busy
		elseif spell.line == "MadaraWood" then
			key = "ShadowClones"
			finish = math.max(busy, at + 1.5)
		elseif id == "SusanooBones" or id == "MadaraSusanoo" or id == "PerfectSusanoo" then
			key = "MadaraSusanoo"
			finish = math.max(busy, at + 1.3)
		elseif id == "TengaiShinsei" then
			key = "Chibaku"
			finish = math.max(busy, at + 1.3)
		elseif id == "KyuinCancel" then
			finish = at
		elseif gesture > at and (id == "KyuinShield" or id == "KyuinDrain" or id == "ReceiverStance"
			or id == "ReceiverThrow" or id == "RinneStatue") then
			key = "NagatoGesture"
			finish = gesture
		end
		if now < finish then return key, at, finish-at end
	end
	-- After an intervening short gesture, resume the still-active barrier.
	if guard > now and at <= now and not swinging then return "GunbaiGuard", at, guard-at end
	return nil, 0, 0
end

function Casts.apply(key: string, phase: number, pose: Pose): Pose
	if (Spells[key] and Spells[key].line == "MadaraFire")
		or key == "MadaraEye" or key == "MadaraSusanoo" or key == "Chibaku" then
		return SharedCasts.sample(key, phase, pose)
	elseif key == "GunbaiGuard" then
		-- Right hand ahead of the breastplate, blade upright, off hand braced.
		-- The controller blends the transition in and out of this held pose.
		pose.Waist = {-.12,.22,0}
		pose.Neck = {.1,-.18,0}
		pose.RightShoulder = {1.05,.1,-.27}
		pose.RightElbow = {.64,0,0}
		pose.RightWrist = {0,0,.26}
		pose.LeftShoulder = {.77,-.22,.38}
		pose.LeftElbow = {1.21,0,0}
	end
	return pose
end
return Casts
