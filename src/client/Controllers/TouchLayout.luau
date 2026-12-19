--!strict
-- Centres measured inward from the lower-right corner of the device-safe area.
local Layout = {
	Width=262, Height=100, AttackX=128, AttackY=128, AttackSize=82,
	Radius=92, Size=56, DiscSize=46,
}

-- Only visible heroes take a row. Keep the local bar closest to its owner,
-- then lift overlapping bars by the minimum number of screen pixels.
export type Row = {x: number, y: number, half: number}
function Layout.heroRow(rows: {Row}, x: number, bottom: number, width: number): number
	local half = width / 2
	local y = bottom
	for _ = 1, #rows do
		local last = y
		for _, row in rows do
			if math.abs(x - row.x) < half + row.half + 2 and math.abs(y - row.y) < 16 then
				y = row.y - 16
			end
		end
		if y == last then break end
	end
	table.insert(rows, {x=x, y=y, half=half})
	return bottom - y
end

function Layout.metrics(w: number,h: number): (number,number)
	local scale = math.min(1.28, math.max(.76,h/444), w/656)
	local left = w*.23
	local right = w-242*scale
	return scale, (left+right)/2
end

-- Number clockwise from the lower left with slot 3 at the top. Reserve
-- locked slots so learning a technique never moves one under the thumb.
function Layout.slot(index: number, count: number): (number,number)
	local angle = math.pi/2 + (index-3)*2*math.pi/count
	return Layout.AttackX + Layout.Radius*math.cos(angle), Layout.AttackY + Layout.Radius*math.sin(angle)
end

-- Move by detents relative to the last change. A small reversal must not
-- undo a deliberate choice. At the top edge a held stick keeps scrolling.
function Layout.select(index: number, count: number, travel: number, step: number): (number,number)
	local steps = math.modf(travel/step)
	local nextIndex = 1 + (index-1+steps)%count
	return nextIndex, steps*step
end

return table.freeze(Layout)
