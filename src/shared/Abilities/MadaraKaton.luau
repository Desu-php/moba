--!strict
-- Warcraft III FIX20.3, Katon5 / KatonAct5. Zone dimensions are in WC units.
local K = {Tick = .04, ChannelTicks = 100, VolleyTicks = 50, ShotSteps = 50, ShotStep = 30}
function K.ashRadius(tick: number): number
	return 300 + 15 * math.clamp(tick - 1, 0, 20)
end

-- Forward offset, lateral offset and radius. The front originates 20 units ahead of Madara.
function K.zone(front: boolean, tick: number, index: number): (number, number, number)
	if front then
		local growth = math.clamp(tick - 1, 0, 25)
		if index == 1 then return 110, 0, 100 end
		if index == 2 then return 220 + 9 * growth, 0, 140 + 15 * growth end
		return 320 + 24 * growth, (if index == 3 then 1 else -1) * (50 + 2 * growth), 100 + 19 * growth
	end
	if index == 1 then return 620, 0, math.min(805, 400 + 15 * tick) end
	if index == 2 then return 100, 0, 100 end
	return 300, 0, 300
end

function K.coverage(front: boolean, tick: number, forward: number, side: number): number
	local hits = 0
	for index = 1, if front then 4 else 3 do
		local x, y, r = K.zone(front, tick, index)
		if (forward-x)^2 + (side-y)^2 <= r*r then
			hits += 1
			-- The two inlet groups of Messhitsu explicitly exclude the main group.
			if not front and index == 1 then return 1 end
		end
	end
	return hits
end
function K.pulse(front: boolean, rank: number, agility: number): number
	return math.floor(((if front then 16 else 20) * rank + math.floor(agility)) / 25)
end
function K.shotDamage(rank: number, distance: number): number
	-- The executable trigger converts 0.40 to integer before multiplying by AGI.
	return (50 + 20 * rank) * (if distance < 300 then .4 else 1)
end
return table.freeze(K)
