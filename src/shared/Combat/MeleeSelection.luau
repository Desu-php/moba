--!strict
-- Touch attack buttons. Compare (group, metric, distance) lexicographically:
-- the button decides which kinds come first, then the nearest one is struck.
-- HP and distances can have any scale, so a creep never outranks a hero.
local Selection = { ReticleRadius = 40, DefaultPriority = "Closest" }

function Selection.group(mode: string, kind: string?, focused: boolean, heroesOnly: boolean): number?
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
	return if focused then 3 else 4
end

-- Heroes follow the player's choice in the attack menu. Creeps, monsters
-- and buildings are always taken nearest first.
function Selection.metric(priority: string, hero: boolean, hp: number, maximum: number, distance: number): number
	if hero and priority == "Percent" then return hp / math.max(1, maximum) end
	if hero and priority == "Health" then return hp end
	return distance
end

function Selection.better(group: number, metric: number, distance: number,
	bestGroup: number, bestMetric: number, bestDistance: number): boolean
	if group ~= bestGroup then return group < bestGroup end
	if metric ~= bestMetric then return metric < bestMetric end
	return distance < bestDistance
end

return table.freeze(Selection)
