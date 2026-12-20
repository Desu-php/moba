--!strict
-- Compare (group, metric, distance) lexicographically. HP and distances can
-- have any scale, so a wounded creep can never outrank a reachable hero.
local Selection = { ReticleRadius = 40 }

function Selection.group(mode: string, kind: string?, focused: boolean, heroesOnly: boolean, packSlot: number?): number?
	local hero = kind == "Hero"
	local siege = kind == "Tower" or kind == "Base"
	local boss = kind == "Boss" or kind == "JungleBoss"
	local farm = kind == "Minion" or kind == "Monster" or kind == "Jungle" or boss
	if not (hero or siege or farm or kind == "Summon" or kind == "WatchBell") then return nil end
	if mode == "Exact" then return if focused then 0 else nil end
	if mode == "Manual" then return if heroesOnly and not hero then nil else 0 end
	if mode == "Farm" then
		if not farm then return nil end
	elseif mode == "Siege" then
		if not siege then return nil end
	elseif mode ~= "Main" then
		return nil
	end
	if hero then return if focused then 1 else 2 end
	if focused then return 3 end
	-- A camp's first slot is the adult. Young monsters have a higher slot.
	if boss or (farm and packSlot == 1) then return 4 end
	return 5
end

function Selection.metric(priority: string, hero: boolean, hp: number, maximum: number, distance: number): number
	if hero then
		if priority == "Closest" then return distance end
		if priority == "Health" then return hp end
	end
	return hp / math.max(1, maximum)
end

function Selection.better(group: number, metric: number, distance: number,
	bestGroup: number, bestMetric: number, bestDistance: number): boolean
	if group ~= bestGroup then return group < bestGroup end
	if metric ~= bestMetric then return metric < bestMetric end
	return distance < bestDistance
end

return table.freeze(Selection)
