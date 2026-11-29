--!strict
local Rules = {}
-- The core is exposed when ANY complete lane is cleared, not all nine towers.
function Rules.baseBlockers(lanes: { number }): number
	local minimum = math.huge
	for _, remaining in lanes do minimum = math.min(minimum, remaining) end
	return minimum
end
function Rules.isStructure(kind: any): boolean return kind == "Base" or kind == "Tower" end
function Rules.canReceive(kind: any, remainingTowers: number, earlierLaneTowers: number?): boolean
	if kind == "Tower" then return (earlierLaneTowers or 0) <= 0 end
	return kind ~= "Base" or remainingTowers <= 0
end
return Rules
