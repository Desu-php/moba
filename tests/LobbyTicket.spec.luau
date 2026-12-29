--!strict
local read = require("../src/shared/Game/LobbyTicket")

local mode, count = read({mode = "SingleLane", users = {123}}, 123, 10)
assert(mode == "SingleLane" and count == 1)
local arena, size = read({mode = "Arena", users = {1,2,3,4,5,6,7,8,9,10}}, 7, 10)
assert(arena == "Arena" and size == 10)
for _, invalid: any in {
	false, {}, {mode = "Arena"}, {mode = "Classic", users = {1,2}},
	{mode = "Arena", users = {1}}, {mode = "Arena", users = {2,3}},
	{mode = "SingleLane", users = {1,1}},
	{mode = "Arena", users = {1,0}}, {mode = "Arena", users = {1,2.5}},
	{mode = "Arena", users = {1,"2"}}, {mode = "Arena", users = {1,2,3,4,5,6,7,8,9,10,11}},
} do
	local id, total = read(invalid, 1, 10)
	assert(id == nil and total == nil)
end
print("PASS LobbyTicket")
