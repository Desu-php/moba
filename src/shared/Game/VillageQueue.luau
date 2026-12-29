--!strict
-- A fresh, authoritative occupancy sample is taken even on the deadline.
-- An uninterrupted quorum owns one clock, independent of the other seals.
local Queue = {}
export type State = { endsAt: number?, previous: {[number]: boolean} }

function Queue.new(): State
	return { endsAt = nil, previous = {} }
end

function Queue.inside(dx: number, y: number, dz: number, radius: number): boolean
	return y >= 0 and y <= 7 and dx*dx + dz*dz <= radius*radius
end

function Queue.step(state: State, ids: {number}, now: number, minimum: number, duration: number): boolean
	local current = {}
	local continuing = 0
	for _, id in ids do
		current[id] = true
		if state.previous[id] then continuing += 1 end
	end
	state.previous = current
	if #ids < minimum then
		state.endsAt = nil
	elseif not state.endsAt or continuing < minimum then
		state.endsAt = now + duration
	elseif now >= state.endsAt then
		state.endsAt = nil
		return true
	end
	return false
end

return table.freeze(Queue)
