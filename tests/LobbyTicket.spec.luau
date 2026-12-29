--!strict
local read = require("../src/shared/Game/LobbyTicket")

local mode, count, practice = read({mode = "SingleLane", users = {123}, training = 2}, 123, 10)
assert(mode == "SingleLane" and count == 1 and practice == 2)
local arena, size, bots = read({mode = "Arena", users = {7}, training = 4}, 7, 10)
assert(arena == "Arena" and size == 1 and bots == 4)
local match, total, training = read({mode = "Arena", users = {1,2,3,4,5,6,7,8}}, 7, 10)
assert(match == "Arena" and total == 8 and training == nil)
local five, ten = read({mode = "SingleLane", users = {1,2,3,4,5,6,7,8,9,10}}, 10, 10)
assert(five == "SingleLane" and ten == 10)
local original = {32,4,18,3}
local _, _, _, seats = read({mode = "SingleLane", users = original}, 18, 10)
original[2] = 18
assert(seats and table.concat(seats,",") == "32,4,18,3", "The queue's seat order must survive loading")
for _, invalid: any in {
	false, {}, {mode = "Arena"}, {mode = "Classic", users = {1,2}},
	{mode = "Arena", users = {1}}, {mode = "Arena", users = {2,3}},
	{mode = "SingleLane", users = {1,1}}, {mode = "SingleLane", users = {1}},
	{mode = "Arena", users = {1,0}}, {mode = "Arena", users = {1,2.5}},
	{mode = "Arena", users = {1,"2"}}, {mode = "Arena", users = {1,2,3,4,5,6,7,8,9,10}},
	{mode = "Arena", users = {1,2,3}}, {mode = "Arena", users = {1}, training = 2},
	{mode = "SingleLane", users = {1}, training = 4}, {mode = "SingleLane", users = {1,2}, training = 2},
} do
	local invalidMode, _, _, users = read(invalid, 1, 10)
	assert(invalidMode == nil and users == nil)
end
print("PASS LobbyTicket")
