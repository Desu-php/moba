--!strict
-- Forward / lateral coordinates in studs. Aim and cast share the same exterior
-- arcs, including the notch between the two wings of Great Fire Front.
local Fire = require("./SasukeFireRules")
local Madara = require("./MadaraKaton")
local Obito = require("./ObitoDefinitions")
local Shapes = require("./AimShapes")
local studs = require("./WorldUnits").toStuds
local Footprint = {}
type Circle = {x: number, y: number, r: number}
type Arc = {circle: Circle, angle: number, half: number}
export type Frame = {arcs: {Arc}, reach: number, lane: {start: number, finish: number, radius: number}?}
local tau = 2*math.pi
local function circle(x: number, y: number, r: number): Circle
	return {x=studs(x), y=studs(y), r=studs(r)}
end

-- The intersection angles split a circumference into intervals that are
-- either wholly inside another pulse or wholly outside every other pulse.
local function exterior(c: Circle, zones: {Circle}, arcs: {Arc})
	local cuts: {number} = {}
	for _,other in zones do
		if other == c then continue end
		local dx,dy = other.x-c.x,other.y-c.y
		local d = math.sqrt(dx*dx + dy*dy)
		if d+c.r <= other.r then return end
		if d >= c.r+other.r or d+other.r <= c.r then continue end
		local angle = math.atan2(dy,dx)
		local half = math.acos(math.clamp((c.r*c.r + d*d - other.r*other.r)/(2*c.r*d),-1,1))
		table.insert(cuts,(angle-half)%tau)
		table.insert(cuts,(angle+half)%tau)
	end
	if #cuts==0 then
		table.insert(arcs,{circle=c, angle=0, half=math.pi})
		return
	end
	table.sort(cuts)
	for i,a in cuts do
		local b = cuts[i+1] or cuts[1]+tau
		if b-a < 1e-6 then continue end
		local mid = (a+b)*.5
		local x,y = c.x+c.r*math.cos(mid),c.y+c.r*math.sin(mid)
		local exposed = true
		for _,other in zones do
			if other~=c and (x-other.x)^2+(y-other.y)^2 < other.r^2 then
				exposed=false
				break
			end
		end
		if exposed then table.insert(arcs,{circle=c,angle=mid,half=(b-a)*.5}) end
	end
end

local ranbu = assert(Shapes.lane("ObitoRanbu"))
local function build(id: string, tick: number): Frame
	local zones: {Circle} = {}
	if id=="ObitoRanbu" then
		if tick<3 then return {arcs={},reach=0} end
		local finish = math.min(ranbu.finish,studs(23*tick))
		return {arcs={},reach=finish+ranbu.radius,lane={start=ranbu.start,finish=finish,radius=ranbu.radius}}
	elseif id=="ObitoBarrier" then
		zones[1] = circle(0,0,Obito.Spells.ObitoBarrier.radius)
	elseif id=="Ash" then
		zones[1] = circle(0,0,Madara.ashRadius(tick))
	elseif id=="FireLine" or id=="FireFront" then
		local front = id=="FireFront"
		for i=1,if front then 4 else 3 do zones[i]=circle(Madara.zone(front,tick,i)) end
	elseif tick*Fire.Tick <= Fire.Warmup then
		local age = tick*Fire.Tick
		zones[1] = circle(Fire.front(age),0,Fire.radius(age))
	else
		for i,z in Fire.BreathCircles do zones[i]=circle(z[1],0,z[2]) end
	end
	local frame: Frame = {arcs={},reach=0}
	for _,c in zones do
		frame.reach = math.max(frame.reach,c.x+c.r)
		exterior(c,zones,frame.arcs)
	end
	return frame
end

-- Only cache distinct server steps, never timestamps or instance keys.
local cache: {[string]: {[number]: Frame}} = {}
function Footprint.at(id: string, age: number): Frame
	local tick: number
	if id=="ObitoBarrier" then
		tick=1
	elseif id=="ObitoRanbu" then
		-- ObitoAbilityService lays a node at 3, 8, ... 73.
		local due = math.clamp(math.floor((age+1e-6)/.04),0,75)
		tick=if due<3 then 0 else 3+5*math.floor((due-3)/5)
	elseif id=="FireBreath" then
		tick=math.clamp(math.floor((age+1e-6)/Fire.Tick),1,math.floor(Fire.Warmup/Fire.Tick)+1)
	else
		-- First tick at which each MadaraKaton envelope stops growing.
		local last = if id=="Ash" then 21 elseif id=="FireLine" then 27 else 26
		tick=math.clamp(math.floor((age+1e-6)/Madara.Tick),1,last)
	end
	local frames = cache[id]
	if not frames then frames={}; cache[id]=frames end
	if not frames[tick] then frames[tick]=build(id,tick) end
	return frames[tick]
end

return table.freeze(Footprint)
