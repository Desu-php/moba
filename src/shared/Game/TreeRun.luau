--!strict
-- The runner lives solely on the local client. Coordinates are in logical pixels.
local TreeRun = {}
export type State = {
	time: number, distance: number, y: number, speedY: number, ground: boolean,
	lastGround: number, request: number, score: number, failed: boolean, started: boolean,
}
local stride = 180
local x = 108
local height = {0, -7, 0, 6, -2, -6}
local function platform(i: number): (number,number,number,number?)
	local left = i*stride - 12
	local length = if i == 0 then 157 else 146+i%3*3
	local y = 159 + height[i%#height + 1]
	return left, length, y, if i%3 ~= 0 then left+74 else nil
end
TreeRun.platform = platform
TreeRun.x = x
TreeRun.stride = stride
function TreeRun.new(): State
	return {time=0,distance=0,y=159,speedY=0,ground=true,lastGround=0,request=-1,score=0,failed=false,started=false}
end

function TreeRun.jump(s: State)
	if s.failed then
		local initial = TreeRun.new() :: {[string]: number | boolean}
		for k,v in initial do (s :: any)[k] = v end
	end
	s.started = true
	s.request = s.time
end

local function tickRun(s: State, dt: number)
	s.time += dt
	local speed = 101+math.min(17,s.time*.6)
	local before = s.y
	s.distance += speed*dt
	if s.time-s.request <= .12 and s.time-s.lastGround <= .075 then
		s.request, s.lastGround = -1,-1
		s.ground = false
		s.speedY = -296
	end
	s.speedY += 815*dt
	s.y += s.speedY*dt
	local feet = x+s.distance
	local index = math.floor((feet+12+4)/stride)
	local left, length, y, trap = platform(index)
	s.ground = false
	if feet <= left+length+4 and before <= y+.01 and s.y >= y and s.speedY >= 0 then
		s.y, s.speedY, s.ground, s.lastGround = y,0,true,s.time
		s.score = math.max(s.score,index)
	end
	if (trap and math.abs(feet-trap) < 10 and s.y > y-14 and s.y < y+24) or s.y > 225 then s.failed=true end
end

function TreeRun.step(s: State, dt: number)
	if s.failed or not s.started then return end
	local remaining = math.min(dt,.12)
	while remaining > 0 and not s.failed do
		local t = math.min(remaining,1/120)
		tickRun(s,t)
		remaining -= t
	end
end
return table.freeze(TreeRun)
