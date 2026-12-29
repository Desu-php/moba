--!strict
local Queue = require("../src/shared/Game/VillageQueue")
local sizes = require("../src/shared/Config/MatchSizes")
assert(Queue.inside(5, 3, 0, 5) and Queue.inside(0, 9, -5, 5))
assert(not Queue.inside(5, 3, .1, 5) and not Queue.inside(0, 10, 0, 5))
assert(not Queue.inside(0/0, 3, 0, 5) and not Queue.inside(0, -1, 0, 5))
assert(Queue.canLeave("Searching") and Queue.canLeave("Retry"))
assert(not Queue.canLeave("Departing") and not Queue.canLeave("Gathering") and not Queue.canLeave(nil))
for n=1,12 do
	assert(sizes.valid("SingleLane",n) == (n<=10 and n%2==0))
	assert(sizes.valid("Arena",n) == (n<=8 and n%2==0))
	assert(not sizes.valid("Classic",n))
end
assert(sizes.Training.SingleLane == 2 and sizes.Training.Arena == 4)
print("PASS VillageQueue: ring boundaries, cancellation, 9 PvP and 2 bot formats")
