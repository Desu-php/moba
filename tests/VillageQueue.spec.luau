--!strict
local Queue = require("../src/shared/Game/VillageQueue")
local valley, arena = Queue.new(), Queue.new()
assert(Queue.inside(7.5, 3, 0, 7.5) and Queue.inside(0, 7, -7.5, 7.5))
assert(not Queue.inside(7.5, 3, .1, 7.5) and not Queue.inside(0, 8, 0, 7.5))
assert(not Queue.inside(0, -1, 0, 7.5) and not Queue.inside(0/0, 3, 0, 7.5))
assert(not Queue.step(arena, {1}, 0, 2, 8) and not arena.endsAt)
assert(not Queue.step(valley, {2,3}, 1, 2, 8) and valley.endsAt == 9)
assert(not Queue.step(arena, {1,4}, 2, 2, 8) and arena.endsAt == 10)
assert(not Queue.step(valley, {2,3,5}, 5, 2, 8) and valley.endsAt == 9)
assert(not Queue.step(valley, {5}, 9, 2, 8) and not valley.endsAt)
assert(Queue.step(arena, {4,1}, 10, 2, 8) and not arena.endsAt)
assert(not Queue.step(arena, {4,1}, 10.1, 2, 8))
assert(not Queue.step(arena, {4,6}, 19, 2, 8) and arena.endsAt == 27)
assert(not Queue.step(arena, {}, 20, 2, 8) and not arena.endsAt)
local players = {1,2,3,4,5,6,7,8,9,10}
for i=0,79 do assert(not Queue.step(valley, players, 30+i/10, 2, 8)) end
assert(Queue.step(valley, players, 38, 2, 8))
print("PASS VillageQueue: boundaries, independent clocks, cancellation, turnover, ten players")
