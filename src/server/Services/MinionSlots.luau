--!strict
local Slots = {}
-- Keep the original angular order for ties. A clear approach costs one box query.
function Slots.nearest<T>(points: {T}, distance: (T) -> number, free: (T) -> boolean, distances: {number}): T?
	local best, score = 0, math.huge
	for i, offset in points do
		local d = distance(offset)
		distances[i] = d
		if d < score then best, score = i, d end
	end
	while best ~= 0 do
		if free(points[best]) then return points[best] end
		distances[best] = math.huge
		best, score = 0, math.huge
		for i = 1, #points do
			local d = distances[i]
			if d < score then best, score = i, d end
		end
	end
	return nil
end
return Slots
