--!strict
local Slots = require("../src/server/Services/MinionSlots")
local scratch = {}
local checks, original, current = 0, 0, 0
-- Same scratch array for all four ring sizes, in both orders. Equal scores
-- must always resolve to the first original slot, including after rejections.
for _, n in {12,18,24,30,24,18,12} do
	local points: {number} = {}
	for i = 1, n do points[i] = i end
	for k = 0, n do
		for occupied = 0, n do
			local function distance(i: number): number
				return math.abs(i-k)
			end
			local function available(i: number): boolean
				return (i * 7 + k) % n >= occupied
			end
			local best: number? = nil
			local score = math.huge
			for _, i in points do
				original += 1
				if available(i) and distance(i) < score then
					score, best = distance(i), i
				end
			end
			local seen: {[number]: boolean} = {}
			local calls = 0
			local result = Slots.nearest(points, distance, function(i: number)
				calls += 1
				assert(not seen[i], "duplicate probe")
				seen[i] = true
				return available(i)
			end, scratch)
			assert(result == best, "slot priority changed")
			if occupied == 0 then assert(calls == 1) end
			if occupied == n then assert(calls == n and result == nil) end
			current += calls
			checks += 1
		end
	end
end
print("PASS MinionSlots", checks, "layouts; occupancy tests", original, "->", current)
