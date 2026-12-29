--!strict
-- All coordinates are relative to the centre of the walkable floor.
local Sizes = require("./MatchSizes")
local v = Vector3.new
export type Pad = {
	Mode: string, Size: number, Training: boolean,
	Offset: Vector3, Radius: number, Color: Color3,
}
local pads: {[string]: Pad} = {}
local gardens: {Vector3} = {}

-- Put both training seals in the first row, leaving a clear north-south
-- approach between columns. Centre an unpaired format in the last row.
for mode, sizes in Sizes.Options do
	local side = if mode == "SingleLane" then -1 else 1
	local color = if side == -1 then Color3.fromRGB(85,235,214) else Color3.fromRGB(255,164,72)
	local function pad(x: number, z: number, count: number, training: boolean)
		local key = mode .. (if training then "Training" else tostring(count))
		pads[key] = {
			Mode = mode, Size = count, Training = training,
			Offset = v(side*x,0,z), Radius = 5, Color = color,
		}
		table.freeze(pads[key])
	end
	pad(36,12,Sizes.Training[mode],true)
	for i,count in sizes do
		local slot = if i == 1 then 0 else i
		local single = i == #sizes and slot%2 == 0
		pad(if single then 26 else 16+20*(slot%2),12-20*math.floor(slot/2),count,false)
	end
	table.insert(gardens,v(side*49,0,-18))
	table.insert(gardens,v(side*49,0,19))
	table.insert(gardens,v(side*25,0,30))
end

return table.freeze({
	Origin = v(1800,120,0),
	MinX = -56, MaxX = 56, MinZ = -43, MaxZ = 43,
	Spawn = v(0,0,28),
	Gardens = table.freeze(gardens),
	GardenRadius = 3.6,
	Pads = table.freeze(pads),
	WalkSpeed = 18,
	PollInterval = .1,
})
