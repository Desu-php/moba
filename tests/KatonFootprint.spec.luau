--!strict
local Outline = require("../src/shared/Abilities/KatonFootprint")
local F = require("../src/shared/Abilities/SasukeFireRules")
local K = require("../src/shared/Abilities/MadaraKaton")
local U = require("../src/shared/Abilities/WorldUnits")
local Shapes = require("../src/shared/Abilities/AimShapes")
local n=0
local function check(ok: boolean, label: string)
	assert(ok,label)
	n+=1
end
local function near(a: number, b: number): boolean return math.abs(a-b)<1e-5 end
for tick=1,25 do
	local t=tick*F.Tick
	local frame=Outline.at("FireBreath",t)
	check(#frame.arcs==1 and frame.reach==U.toStuds(F.front(t)+F.radius(t)),"moving front")
end
for _,id in {"FireBreath","FireLine","FireFront","Ash","ObitoBarrier"} do
	local start=if id=="FireBreath" then 26 else 1
	for tick=start,32 do
		local t=tick*K.Tick
		local frame=Outline.at(id,t)
		check(frame==Outline.at(id,t+.02),"same tick")
		check(#frame.arcs>0 and frame.reach>0,id)
		local function inside(x: number,y: number): boolean
			local a,b=x/U.StudsPerWarcraftUnit,y/U.StudsPerWarcraftUnit
			if id=="FireBreath" then return F.inBreath(a,b) end
			if id=="Ash" then return a*a+b*b<=K.ashRadius(tick)^2 end
			if id=="ObitoBarrier" then return a*a+b*b<=220^2 end
			return K.coverage(id=="FireFront",tick,a,b)>0
		end
		for _,arc in frame.arcs do
			local c=arc.circle
			for i=-4,4 do
				local angle=arc.angle+i*arc.half/5
				local x,y=math.cos(angle),math.sin(angle)
				check(inside(c.x+x*(c.r-.0001), c.y+y*(c.r-.0001)),id.." missing pulse")
				check(not inside(c.x+x*(c.r+.0001), c.y+y*(c.r+.0001)),id.." interior overlap")
			end
			-- Every open arc must meet another exposed arc at its end.
			local a=arc.angle+arc.half
			local x,y=c.x+c.r*math.cos(a), c.y+c.r*math.sin(a)
			local joined=false
			for _,other in frame.arcs do
				local b=other.angle-other.half
				local d=other.circle
				if near(x,d.x+d.r*math.cos(b)) and near(y,d.y+d.r*math.sin(b)) then joined=true end
			end
			check(joined,id.." gap")
		end
	end
	check(Outline.at(id,1.1)==Outline.at(id,4),"stationary perimeter")
end
local lane=assert(Shapes.lane("ObitoRanbu"))
for tick=0,75 do
	local frame=Outline.at("ObitoRanbu",tick*.04)
	if tick<3 then check(frame.lane==nil and frame.reach==0,"early vortex") else
		local active=assert(frame.lane)
		local node=3+5*math.floor((tick-3)/5)
		check(active.start==lane.start and active.finish==U.toStuds(node*23) and active.radius==lane.radius,"vortex step")
	end
end
check(Outline.at("ObitoRanbu",3).reach==lane.finish+lane.radius,"last vortex node")
print("KatonFootprint PASS",n)
