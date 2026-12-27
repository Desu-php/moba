--!strict
local CreatureView = require(script.Parent.NagatoCreatureView)
local CastMotion = require(script.Parent.CastMotion)
local Motion = {start = CreatureView.start}

-- These attacks release later than the generic pose window. Only extend the
-- visual recovery. A new attack or cast still supersedes it immediately.
local clocks: {[string]: {number}} = {
	StrongShinra = {1.5, 1.1, 33/45},
	ShuraCannon = {2.1, 1.5, 7/24},
	ReceiverThrow = {.72, .5, 6/20},
}

function Motion.gesture(model: Model, now: number, attack: number): (string?, number, number)
	local id = model:GetAttribute("NagatoGesture")
	local at = model:GetAttribute("NagatoGestureAt")
	local finish = model:GetAttribute("NagatoGestureUntil")
	if typeof(id) ~= "string" or typeof(at) ~= "number" or typeof(finish) ~= "number"
		or at < attack or at > now or finish <= at or not CastMotion.has("Nagato", id) then
		return nil, 0, 0
	end
	if (id == "KyuinShield" or id == "KyuinDrain") and model:GetAttribute("KyuinUntil") == 0 then
		return nil, 0, 0
	end
	local clock = clocks[id]
	local duration = if clock then clock[1] else finish-at
	if now >= at+duration then return nil, 0, 0 end
	return id, at, duration
end

function Motion.phase(id: string, t: number): number
	local clock = clocks[id]
	if not clock then return t end
	local release, frame = clock[2]/clock[1], clock[3]
	return if t < release then t*frame/release else frame+(t-release)*(1-frame)/(1-release)
end

return Motion
