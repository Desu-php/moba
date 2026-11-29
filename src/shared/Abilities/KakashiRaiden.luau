--!strict
-- A03K uses 49 advances of 28 Warcraft units, followed by one termination tick.
local R = {windup=.5, interval=.05, ticks=49, duration=3}
local forward = (28/16)*math.cos(math.rad(10))
local side = (28/16)*math.sin(math.rad(10))
function R.travel(elapsed: number): number
	return math.clamp((elapsed-R.windup)/R.interval,0,R.ticks)
end
function R.separation(steps: number): number
	return 151/16+2*side*steps
end
function R.forward(steps: number): number
	return forward*steps
end
return R
