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
		local key = spell.id
		local finish: number = at + 1.3
		if spell.line == "MadaraFan" then
			key = "GunbaiGuard"
			finish = guard
		elseif spell.line == "MadaraFire" then
			key = spell.id
			-- The ash persists on the ground after its brief sweeping gesture.
			finish = if id == "AshConceal" then at + 1.05 else busy
		elseif spell.line == "MadaraWood" then
			finish = math.max(busy, at + 1.5)
		elseif id == "SusanooBones" or id == "MadaraSusanoo" or id == "PerfectSusanoo" or id == "TengaiShinsei" then
			finish = math.max(busy, at + 1.3)
		elseif id == "KyuinCancel" then
			finish = at
		elseif gesture > at and (id == "KyuinShield" or id == "KyuinDrain" or id == "ReceiverStance"
			or id == "ReceiverThrow" or id == "RinneStatue") then
			key = "NagatoGesture"
			finish = if id == "ReceiverThrow" then at+.72 else gesture
		end
		if now < finish then return key, at, finish-at end
	end
	-- After an intervening short gesture, resume the still-active barrier.
	if guard > now and at <= now and not swinging then return "GunbaiGuard", at, guard-at end
	return nil, 0, 0
end

function Casts.apply(key: string, phase: number, pose: Pose): Pose
	if Spells[key] and Spells[key].line == "MadaraFire" then
		return SharedCasts.sample(key, phase, pose)
	end
	return pose
end
return Casts
