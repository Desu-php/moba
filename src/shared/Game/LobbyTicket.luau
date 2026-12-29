--!strict
local Battlefields = require("../Config/Battlefields")
local Sizes = require("../Config/MatchSizes")

-- Only human players travel. Training tickets carry exactly one human
-- plus the configured total size, including bots.
return function(data: any, userId: number, capacity: number): (string?, number?, number?, {number}?)
	if typeof(data) ~= "table" or typeof(data.users) ~= "table" then return nil, nil, nil, nil end
	for _, card in Battlefields.Cards do
		if card.Id ~= data.mode then continue end
		local count = #data.users
		if count > capacity then break end
		if data.training ~= nil then
			if count ~= 1 or Sizes.Training[card.Id] ~= data.training or data.training > capacity then break end
		elseif not Sizes.valid(card.Id, count) then
			break
		end
		local seen: {[number]: boolean} = {}
		local users: {number} = {}
		for i = 1, count do
			local id = data.users[i]
			if typeof(id) ~= "number" or id <= 0 or id % 1 ~= 0 or seen[id] then return nil, nil, nil, nil end
			seen[id] = true
			users[i] = id
		end
		if seen[userId] then return card.Id, count, data.training, users end
		break
	end
	return nil, nil, nil, nil
end
