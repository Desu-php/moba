--!strict
-- The street runs north (-Z). Both clients and the server use the same
-- individual footprints. Odd/even seat IDs mirror across the centre line.
local Sizes = require("./MatchSizes")
local v = Vector3.new
export type Pad = {
	Mode: string, Size: number, Training: boolean, Side: string?,
	Offset: Vector3, Radius: number, Color: Color3, Wing: string,
}
export type Row = {Z: number, Count: number, Mode: string, Size: number, Training: boolean}
local rows: {Row} = {}
local pads: {[string]: Pad} = {}
local gardens: {Vector3} = {}
local stalls: {Vector3} = {}
local blue, red = Color3.fromHex("57CAFF"), Color3.fromHex("FF625E")
local gold, mint = Color3.fromHex("FFBC4C"), Color3.fromHex("78E8BB")

local function row(mode: string, size: number, training: boolean)
	local z = 80 - 18 * #rows
	local count = if training then 1 else size / 2
	table.insert(rows, {Z = z, Count = count, Mode = mode, Size = size, Training = training})
	table.freeze(rows[#rows])
	for i = 1, count * 2 do
		local left = i % 2 == 1
		local kind = if training and not left then "Arena" else mode
		local side = if training or kind == "Arena" then nil elseif left then "Blue" else "Red"
		local prefix = kind .. (if training then "Training" else tostring(size))
		local id = if training then prefix else prefix .. "_" .. i
		local x = 13 + 8.4 * math.floor((i - 1) / 2)
		local pad: Pad = {
			Mode = kind, Size = if training then Sizes.Training[kind] else size,
			Training = training, Side = side,
			Offset = v(if left then -x else x, 0, z), Radius = if training then 3.6 else 3.1,
			Color = if kind == "Arena" then gold elseif training then mint elseif left then blue else red,
			Wing = if training then prefix else prefix .. (if left then "_1" else "_2"),
		}
		pads[id] = pad
		table.freeze(pad)
	end
end

-- The two practice pads share a row. Thereafter the two modes alternate
-- in increasing sizes. Every row has an approach from either cross street.
row("SingleLane", Sizes.Training.SingleLane, true)
for i, size in Sizes.Options.SingleLane do
	row("SingleLane", size, false)
	local arena = Sizes.Options.Arena[i]
	if arena then row("Arena", arena, false) end
end
for _, s in {-1, 1} do
	for i = 0, 5 do table.insert(gardens, v(s*50.5, 0, 89-36*i)) end
	table.insert(gardens, v(s*24, 0, 93))
	table.insert(gardens, v(s*24, 0, 71))
	table.insert(gardens, v(s*29.8, 0, 35))
	table.insert(gardens, v(s*38.2, 0, -1))
	table.insert(stalls, v(s*32, 0, 82))
	table.insert(stalls, v(s*36, 0, 51))
end

return table.freeze({
	Origin = v(1800,120,0),
	MinX = -56, MaxX = 56, MinZ = -110, MaxZ = 110,
	Spawn = v(0,0,96),
	Gardens = table.freeze(gardens), Stalls = table.freeze(stalls),
	GardenRadius = 3.6,
	Pads = table.freeze(pads), Rows = table.freeze(rows),
	WalkSpeed = 18,
	PollInterval = .1,
})
