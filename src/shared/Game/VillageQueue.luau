--!strict
local Sizes = require("../Config/MatchSizes")
local Queue = {}

-- Size zero is a filter over the real formats. Quick parties must fit on
-- one side in the Valley. Explicit circles also support friendly duels.
function Queue.validSearch(mode: string, size: number, partySize: number): boolean
	if partySize < 1 or partySize % 1 ~= 0 then return false end
	if size ~= 0 then return Sizes.valid(mode, size) and partySize <= size end
	for name, options in Sizes.Options do
		if mode ~= "Any" and name ~= mode then continue end
		local capacity = options[#options]
		if partySize <= (if name == "Arena" then capacity else capacity / 2) then return true end
	end
	return false
end

-- Only the server's actual root position can claim a numbered circle.
function Queue.inside(dx: number, y: number, dz: number, radius: number): boolean
	return y >= 0 and y <= 9 and dx*dx + dz*dz <= radius*radius
end

function Queue.canLeave(status: unknown): boolean
	return status == "Searching" or status == "Retry"
end
return table.freeze(Queue)
