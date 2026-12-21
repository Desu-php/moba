--!strict
local Plan = require(script.Parent.Parent.Game.MapSceneryPlan)
local Valley = require(script.Parent.Parent.Game.ValleyPlan)
local function vectors(source: { [string]: { {number} } }): { [string]: {Vector3} }
	local result: { [string]: {Vector3} }={}
	for name, points in source do
		local route={}
		for _,p in points do table.insert(route,Vector3.new(p[1],4,p[2])) end
		result[name]=route
	end
	return result
end
-- Both courtyards use the same local measurements, rotated half a turn.
local function fortress(template: string, title: string, side: number, distance: number)
	local frame = CFrame.new(distance * side, 1.8, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
	local scale = 0.64
	local function point(x: number, y: number, z: number): Vector3
		return (frame:PointToWorldSpace(Vector3.new(x, y, z) * scale))
	end
	return {
		Template = template, Title = title, Frame = frame, Scale = scale, CourtyardRadius = 80 * scale,
		Base = point(0, 4.7, 17.5), Hero = point(-37, 0.9, -46),
		Spring = point(-25, 0.6, -50),
		Reverse = side > 0,
	}
end
local function courtyards(distance: number)
	return {
		Blue = fortress("AllianceFortress", "Штаб Альянса", -1, distance),
		Red = fortress("AkatsukiFortress", "Гедо Мазо", 1, distance),
	}
end
local classic, valley = courtyards(356), courtyards(Valley.FortressX)
return table.freeze({
	Generated=true,Version=4,Origin=Vector3.new(0,32,0),
	GroundSize=Vector3.new(Plan.Width,2,Plan.Depth),LaneWidth=Plan.LaneWidth,
	Teams=classic,
	teamsFor=function(mode: unknown)
		return if mode=="SingleLane" then valley else classic
	end,
	LaneOrder={"Top","Mid","Bottom"},Routes=vectors(Plan.Routes),Paths=vectors(Plan.Paths),
	Obstacles={} :: {Vector3},
})
