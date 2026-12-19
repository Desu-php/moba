--!strict
local Movement = require("../src/shared/Combat/HeroMovement")
local attributes: {[string]: number} = {}
local h: any = {
	JumpHeight = Movement.JumpHeight,
	GetAttribute = function(_, key) return attributes[key] end,
	SetAttribute = function(_, key, value) attributes[key] = value end,
}
assert(h.JumpHeight > 0 and h.JumpHeight <= 1.5 and Movement.canJump(h))
-- A stun ends first. Two cages can then disappear in either order.
h.JumpHeight = 0
assert(not Movement.canJump(h))
local first = Movement.lockJump(h)
local second = Movement.lockJump(h)
h.JumpHeight = Movement.JumpHeight
assert(not Movement.canJump(h))
first()
first()
assert(not Movement.canJump(h), "destroying the first tree and then its grove must release only one lock")
second()
assert(Movement.canJump(h) and not next(attributes))
-- A later stun outlives the cage. A broken ring cannot lift that stun.
local release = Movement.lockJump(h)
h.JumpHeight = 0
release()
assert(not Movement.canJump(h))
h.JumpHeight = Movement.JumpHeight
assert(Movement.canJump(h) and not next(attributes))
print("PASS hero jump, overlapping groves, repeated release and stun recovery")
