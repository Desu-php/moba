--!strict
-- Local X/Z, in studs relative to the shared fortress origin. The lane,
-- collision boundary, minimap and terrain all sample these same polylines.
type Point = {number}
local Plan = {
	Width = 820,
	Depth = 164,
	LaneWidth = 32,
	RiverHalfWidth = 19,
	CoverHeight = 5, -- team sight is cast one stud above a standing unit's root
}

-- Keep the village street straight through the end of the pass. Each
-- wave skirts its tower on the same side relative to its march.
local towerX = 232
Plan.Route = {
	{-339,0}, {-282,0}, {-towerX,11}, {-176,0}, {-85,0},
	{0,0},
	{85,0}, {176,0}, {towerX,-11}, {282,0}, {339,0},
} :: {Point}
Plan.Towers = {Blue = {-towerX,4,0}, Red = {towerX,4,0}} :: {[string]: Point}
-- Absolute X/Z, reflected into both halves of each village. These points
-- also drive the server-side clearance test for all four neighbourhoods.
Plan.Streets = {
	{width=9, route={{264,3},{292,17},{305,31},{310,43},{330,54},{380,55},{393,56}}},
	{width=7, route={{305,7},{299,25}}},
	{width=9, route={{343,32},{341,54}}},
	{width=8, route={{375,34},{376,56}}},
	{width=7, route={{395,3},{389,19},{384,34}}},
} :: {{width:number, route:{Point}}}
Plan.Edge = {
	{-410,82}, {-318,82}, {-260,38}, {-125,38}, {-85,49}, {-50,54},
	{0,54},
	{50,54}, {85,49}, {125,38}, {260,38}, {318,82}, {410,82},
} :: {Point}

-- Each shoulder has a short passage behind a rock. No secondary route
-- and no hidden brush. Blue and Red have equal clearance to each flank.
Plan.Covers = {} :: {Point}
for _, x in {-161, -65, 65, 161} do
	local z = if math.abs(x) == 65 then 29 else 23
	for _, side in {-1, 1} do
		table.insert(Plan.Covers, {x, side*z, 5})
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
