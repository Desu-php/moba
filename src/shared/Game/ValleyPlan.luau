--!strict
-- Local X/Z, in studs relative to the shared fortress origin. The lane,
-- collision boundary, minimap and terrain all sample these same polylines.
type Point = {number}
-- Shorten the open stretches only. Both villages, their posts and the
-- paths around each tower keep the same offsets from the tower.
local towerX = 142
local villageX = towerX + 28
local courtX = villageX + 58
local endX = courtX + 92
local Plan = {
	Width = 2 * endX,
	FortressX = towerX + 124,
	VillageStartX = villageX,
	CourtyardX = courtX,
	Depth = 184,
	LaneWidth = 32,
	RiverHalfWidth = 19,
	CoverHeight = 5, -- team sight is cast one stud above a standing unit's root
}

-- Keep the village street straight through the end of the pass. Each
-- wave skirts its tower on the same side relative to its march.
Plan.Route = {
	{-(towerX+107),0}, {-(towerX+50),0}, {-towerX,11}, {-(towerX-56),0}, {-44,0},
	{0,0},
	{44,0}, {towerX-56,0}, {towerX,-11}, {towerX+50,0}, {towerX+107,0},
} :: {Point}
Plan.Towers = {Blue = {-towerX,4,0}, Red = {towerX,4,0}} :: {[string]: Point}
-- Distances from the mouth of the pass become absolute X/Z coordinates
-- before reflection into the four neighbourhoods.
Plan.Streets = {
	{width=9, route={{4,3},{32,17},{45,31},{50,43},{70,54},{120,55},{133,56}}},
	{width=7, route={{45,7},{39,25}}},
	{width=9, route={{83,32},{81,54}}},
	{width=8, route={{115,34},{116,56}}},
	{width=7, route={{135,3},{129,19},{124,34}}},
} :: {{width:number, route:{Point}}}
for _,street in Plan.Streets do
	for _,p in street.route do p[1] += villageX end
end
Plan.Edge = {
	{-endX,82}, {-courtX,82}, {-villageX,38}, {-130,38}, {-110,57}, {-91,80}, {-75,92},
	{0,92},
	{75,92}, {91,80}, {110,57}, {130,38}, {villageX,38}, {courtX,82}, {endX,82},
} :: {Point}

-- Crossings are for heroes and summons. The lane wave keeps the same route.
-- Camp slots 1–4 belong to the two banks, slot 5 to the team encounter.
Plan.Camps = {{-66,-68},{66,-68},{-66,68},{66,68},{0,70}} :: {Point}
Plan.Brush = {} :: {Point}
Plan.Trees = {} :: {Point}
Plan.Trails = {} :: {{Point}}
Plan.TrailWidth = 12
Plan.RiverReach = Plan.Depth/2
for _,bank in {-1,1} do
	for _,side in {-1,1} do
		local trail = {} :: {Point}
		for _,p in {{98,14},{104,30},{95,44},{74,53},{46,51},{29,55},{0,55}} do
			table.insert(trail,{side*p[1],bank*p[2]})
		end
		table.insert(Plan.Trails,trail)
		table.insert(Plan.Brush,{side*87,bank*41})
		table.insert(Plan.Brush,{side*31,bank*39})
		table.insert(Plan.Trees,{side*67,bank*25})
		table.insert(Plan.Trees,{side*80,bank*74})
		table.insert(Plan.Trees,{side*29,bank*71})
	end
end
-- The paired formations break sight between the lane and each clearing.
Plan.Covers = {} :: {Point}
for _, p in {{89,23},{45,29},{67,39},{45,69}} do
	for _, side in {-1,1} do
		for _,bank in {-1,1} do
			table.insert(Plan.Covers,{side*p[1],bank*p[2],5})
		end
	end
end

-- Most units never leave the centre strip. Derive its extents once so
-- the server can skip searching the polylines and rocks in that case.
local innerEdge, innerRock = math.huge,math.huge
for _,p in Plan.Edge do innerEdge = math.min(innerEdge,p[2]) end
for _,p in Plan.Covers do innerRock = math.min(innerRock,math.abs(p[2])-p[3]) end

local function sample(line: {Point}, x: number): number
	if x <= line[1][1] then return line[1][2] end
	for i = 2, #line do
		local b = line[i]
		if x <= b[1] then
			local a = line[i-1]
			return a[2] + (b[2]-a[2]) * ((x-a[1]) / (b[1]-a[1]))
		end
	end
	return line[#line][2]
end

function Plan.centerZ(x: number): number
	return sample(Plan.Route, x)
end

function Plan.halfWidth(x: number): number
	return sample(Plan.Edge, x)
end

function Plan.riverCenter(z: number): number
	return math.sin(z*.092)*3
end

function Plan.riverHalfWidth(z: number): number
	return Plan.RiverHalfWidth + math.cos(z*.12)*2.5
end

-- A square footprint on a slope must fit at both ends, including when
-- its centre is still above the wide courtyard. Include knots in between.
local function limit(x: number, margin: number): number
	if margin == 0 then return Plan.halfWidth(x) end
	local left, right = x-margin, x+margin
	local width = math.min(Plan.halfWidth(left), Plan.halfWidth(right))
	for _, p in Plan.Edge do
		if p[1] > left and p[1] < right then width = math.min(width, p[2]) end
	end
	return width-margin
end

function Plan.contains(x: number, z: number, margin: number?): boolean
	local pad = margin or 0
	local az = math.abs(z)
	return math.abs(x) <= Plan.Width/2-pad and (az <= innerEdge-pad or az <= limit(x,pad))
end

function Plan.inCover(x: number, z: number, margin: number): boolean
	if math.abs(z) < innerRock-margin then return false end
	for _, p in Plan.Covers do
		if (x-p[1])^2 + (z-p[2])^2 < (p[3]+margin)^2 then return true end
	end
	return false
end

function Plan.clamp(x: number, z: number, margin: number): (number, number)
	local extent = Plan.Width/2-margin
	x = math.clamp(x, -extent, extent)
	local width = limit(x, margin)
	return x, math.clamp(z, -width, width)
end

return table.freeze(Plan)
