--!strict
-- Sizes are total participants, including both teams in the valley.
local Options: {[string]: {number}} = {
	SingleLane = table.freeze({2,4,6,8,10}),
	Arena = table.freeze({2,4,6,8}),
}
local Training: {[string]: number} = {SingleLane = 2, Arena = 4}

local function valid(mode: string, size: number): boolean
	local sizes = Options[mode]
	return sizes ~= nil and table.find(sizes, size) ~= nil
end

local Search = table.freeze({
	Alternatives = 15, Choices = 30, InputCooldown = .4, PartyGrace = 45, Refresh = .2,
})
return table.freeze({Search = Search, Options = table.freeze(Options), Training = table.freeze(Training), valid = valid})
