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
-- Layout coordinates in the fortress study are measured from the centre of the courtyard.
local fortFrame = CFrame.new(-356, 1.8, 0) * CFrame.Angles(0, math.pi / 2, 0)
local fortScale = 0.64
local function fortPoint(x: number, y: number, z: number): Vector3
	return fortFrame:PointToWorldSpace(Vector3.new(x, y, z) * fortScale)
end
return table.freeze({
	Fortress = {
		Frame = fortFrame, Scale = fortScale,
		Shop = fortPoint(20, 15, -39), Spring = fortPoint(-25, 12.6, -50),
	},
	Generated=true,Version=2,Origin=Vector3.new(0,32,0),
	GroundSize=Vector3.new(Plan.Width,2,Plan.Depth),LaneWidth=Plan.LaneWidth,
	Teams={
		Blue={Base=fortPoint(0, 4.7, 17.5),Hero=fortPoint(-37, 12.9, -46),Reverse=false},
		Red={Base=Vector3.new(360,4,0),Hero=Vector3.new(377,1.5,-14),Reverse=true},
	},
	LaneOrder={"Top","Mid","Bottom"},Routes=vectors(Plan.Routes),Paths=vectors(Plan.Paths),
	Obstacles={} :: {Vector3},
})
