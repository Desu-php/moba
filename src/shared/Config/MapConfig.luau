--!strict
local Plan = require(script.Parent.Parent.Game.MapSceneryPlan)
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
local function fortress(template: string, title: string, side: number)
	local frame = CFrame.new(356 * side, 1.8, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
	local scale = 0.64
	local function point(x: number, y: number, z: number): Vector3
		return frame:PointToWorldSpace(Vector3.new(x, y, z) * scale)
	end
	return {
		Template = template, Title = title, Frame = frame, Scale = scale,
		Base = point(0, 4.7, 17.5), Hero = point(-37, 12.9, -46),
		Shop = point(20, 15, -39), Spring = point(-25, 12.6, -50),
		Reverse = side > 0,
	}
end
return table.freeze({
	Generated=true,Version=4,Origin=Vector3.new(0,32,0),
	GroundSize=Vector3.new(Plan.Width,2,Plan.Depth),LaneWidth=Plan.LaneWidth,
	Teams={
		Blue = fortress("AllianceFortress", "Штаб Альянса", -1),
		Red = fortress("AkatsukiFortress", "Штаб Акацуки", 1),
	},
	LaneOrder={"Top","Mid","Bottom"},Routes=vectors(Plan.Routes),Paths=vectors(Plan.Paths),
	Obstacles={} :: {Vector3},
})
