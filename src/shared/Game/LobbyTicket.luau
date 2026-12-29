--!strict
local Battlefields = require("../Config/Battlefields")

-- The player list is the expected roster. Never take an independent count,
-- team assignment, hero, or progression value from teleport data.
return function(data: any, userId: number, capacity: number): (string?, number?)
	if typeof(data) ~= "table" or typeof(data.users) ~= "table" then return nil, nil end
	for _, card in Battlefields.Cards do
		if card.Id ~= data.mode then continue end
		local count = #data.users
		if count > capacity or count < (if card.Id == "Arena" then 2 else 1) then return nil, nil end
		local seen: {[number]: boolean} = {}
		for i = 1, count do
			local id = data.users[i]
			if typeof(id) ~= "number" or id <= 0 or id % 1 ~= 0 or seen[id] then return nil, nil end
			seen[id] = true
		end
		if seen[userId] then return card.Id, count end
		break
	end
	return nil, nil
end
